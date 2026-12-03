-- =============================================================================
-- 0002_funciones.sql
-- Funciones, triggers de negocio, vista de progreso y RPC (contrato ARQUITECTURA.md §6).
-- Todas las funciones security definer fijan search_path = public, pg_temp.
-- Los privilegios EXECUTE se ajustan en 0003_seguridad.sql.
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- is_staff(): true si el usuario actual es docente o administrador.
-- security definer para leer profiles sin pasar por RLS (evita recursión en
-- las políticas de profiles que la usan).
-- -----------------------------------------------------------------------------
create or replace function public.is_staff()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('teacher', 'admin')
  );
$$;

-- -----------------------------------------------------------------------------
-- Ayudantes para las políticas de aulas (security definer para que la política
-- de classrooms no consulte classroom_members con RLS y viceversa: sin recursión).
-- -----------------------------------------------------------------------------
create or replace function public.is_classroom_teacher(p_classroom_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.classrooms c
    where c.id = p_classroom_id and c.teacher_id = (select auth.uid())
  );
$$;

create or replace function public.is_classroom_member(p_classroom_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.classroom_members cm
    where cm.classroom_id = p_classroom_id and cm.user_id = (select auth.uid())
  );
$$;

-- -----------------------------------------------------------------------------
-- handle_new_user: crea el perfil al registrarse un usuario en auth.users.
-- Solo acepta role student|guardian desde los metadatos (cualquier otro → student).
-- El grado solo se guarda para estudiantes y solo si es 10 u 11.
-- -----------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_meta      jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_role      public.user_role;
  v_grade     smallint;
  v_full_name text;
begin
  v_role := case
              when v_meta ->> 'role' in ('student', 'guardian') then (v_meta ->> 'role')::public.user_role
              else 'student'::public.user_role
            end;

  v_grade := case
               when v_role = 'student' and btrim(v_meta ->> 'grade') in ('10', '11')
                 then btrim(v_meta ->> 'grade')::smallint
               else null
             end;

  v_full_name := left(coalesce(
                   nullif(btrim(v_meta ->> 'full_name'), ''),
                   nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
                   'Usuario'
                 ), 120);

  insert into public.profiles (id, full_name, role, grade)
  values (new.id, v_full_name, v_role, v_grade)
  on conflict (id) do nothing;

  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- -----------------------------------------------------------------------------
-- Protección del rol: un usuario autenticado no puede cambiar role (ni el suyo
-- ni el de otros). Defensa en profundidad: además authenticated no tiene
-- privilegio UPDATE sobre la columna role (ver 0003).
-- -----------------------------------------------------------------------------
create or replace function public.prevent_role_change()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if new.role is distinct from old.role
     and current_user in ('authenticated', 'anon') then
    raise exception 'No puedes cambiar el rol de un perfil' using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger profiles_prevent_role_change
  before update of role on public.profiles
  for each row execute function public.prevent_role_change();

-- -----------------------------------------------------------------------------
-- Al completar una lección: inscribe al usuario en el curso si aún no lo estaba
-- y marca enrollments.completed_at cuando ya completó todas las lecciones.
-- -----------------------------------------------------------------------------
create or replace function public.handle_lesson_completed()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_course_id uuid;
  v_total     int;
  v_done      int;
begin
  select m.course_id into v_course_id
  from public.lessons l
  join public.modules m on m.id = l.module_id
  where l.id = new.lesson_id;

  if v_course_id is null then
    return new;
  end if;

  insert into public.enrollments (user_id, course_id)
  values (new.user_id, v_course_id)
  on conflict (user_id, course_id) do nothing;

  select count(*)::int, count(lp.lesson_id)::int
    into v_total, v_done
  from public.modules m
  join public.lessons l on l.module_id = m.id
  left join public.lesson_progress lp on lp.lesson_id = l.id and lp.user_id = new.user_id
  where m.course_id = v_course_id;

  if v_total > 0 and v_done >= v_total then
    update public.enrollments
       set completed_at = now()
     where user_id = new.user_id
       and course_id = v_course_id
       and completed_at is null;
  end if;

  return new;
end;
$$;

create trigger lesson_progress_after_insert
  after insert on public.lesson_progress
  for each row execute function public.handle_lesson_completed();

-- -----------------------------------------------------------------------------
-- Vista my_course_progress: progreso del usuario actual en sus cursos inscritos.
-- security_invoker: respeta RLS y privilegios de quien consulta.
-- percent en 0..100 (entero).
-- -----------------------------------------------------------------------------
create or replace view public.my_course_progress
with (security_invoker = true)
as
select
  e.course_id,
  x.completed_lessons,
  x.total_lessons,
  case when x.total_lessons = 0 then 0::numeric
       else round(100.0 * x.completed_lessons / x.total_lessons)
  end as percent,
  c.slug  as course_slug,
  c.title as course_title
from public.enrollments e
join public.courses c on c.id = e.course_id
cross join lateral (
  select count(l.id)::int          as total_lessons,
         count(lp.lesson_id)::int  as completed_lessons
  from public.modules m
  join public.lessons l on l.module_id = m.id
  left join public.lesson_progress lp on lp.lesson_id = l.id and lp.user_id = e.user_id
  where m.course_id = e.course_id
) x
where e.user_id = (select auth.uid());

comment on view public.my_course_progress is
  'Progreso del usuario actual por curso inscrito (percent 0..100).';

-- -----------------------------------------------------------------------------
-- normalize_word: normaliza palabras de la sopa de letras (sin espacios, guiones
-- ni tildes; en mayúsculas). Independiente del locale de la BD.
-- -----------------------------------------------------------------------------
create or replace function public.normalize_word(p_word text)
returns text
language sql
immutable
parallel safe
set search_path = public, pg_temp
as $$
  select upper(translate(
    regexp_replace(coalesce(p_word, ''), '[[:space:]_-]+', '', 'g'),
    'áéíóúüñàèìòùäëïöÁÉÍÓÚÜÑÀÈÌÒÙÄËÏÖ',
    'aeiouunaeiouaeioAEIOUUNAEIOUAEIO'
  ));
$$;

-- -----------------------------------------------------------------------------
-- submit_activity_attempt: califica en la BD, guarda el intento y sus respuestas.
-- p_answers = {"answers":[{"question_id":"…","option_id":"…"}], "found_words":["…"]}
-- Devuelve {"attempt_id","score","correct_count","total_count","passed",
--           "feedback":[{"question_id","correct","correct_option_id","explanation"}]}
-- Errores: 42501 sin sesión · P0002 actividad inexistente/no publicada · 22023 datos inválidos.
-- -----------------------------------------------------------------------------
create or replace function public.submit_activity_attempt(
  p_activity_id      uuid,
  p_answers          jsonb,
  p_duration_seconds int
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid          uuid := auth.uid();
  v_type         public.activity_type;
  v_config       jsonb;
  v_passing      int;
  v_answers      jsonb;
  v_found        jsonb;
  v_attempt_id   uuid;
  v_total        int := 0;
  v_correct      int := 0;
  v_score        int := 0;
  v_feedback     jsonb := '[]'::jsonb;
  v_words        text[];
  v_found_words  text[];
  q              record;
  v_opt_id       uuid;
  v_opt_ok       boolean;
  v_correct_opt  uuid;
begin
  -- 1. Autenticación
  if v_uid is null then
    raise exception 'Debes iniciar sesión para enviar un intento' using errcode = '42501';
  end if;
  if not exists (select 1 from public.profiles where id = v_uid) then
    raise exception 'No existe un perfil para el usuario actual' using errcode = '42501';
  end if;

  -- 2. Validación de entrada
  if p_activity_id is null then
    raise exception 'Falta el identificador de la actividad' using errcode = '22023';
  end if;
  if p_duration_seconds is null or p_duration_seconds < 0 or p_duration_seconds > 14400 then
    raise exception 'La duración debe estar entre 0 y 14400 segundos' using errcode = '22023';
  end if;
  if p_answers is not null and jsonb_typeof(p_answers) <> 'object' then
    raise exception 'p_answers debe ser un objeto JSON' using errcode = '22023';
  end if;

  v_answers := coalesce(p_answers -> 'answers', '[]'::jsonb);
  v_found   := coalesce(p_answers -> 'found_words', '[]'::jsonb);
  if jsonb_typeof(v_answers) <> 'array' then
    raise exception '"answers" debe ser un arreglo' using errcode = '22023';
  end if;
  if jsonb_typeof(v_found) <> 'array' then
    raise exception '"found_words" debe ser un arreglo' using errcode = '22023';
  end if;

  -- 3. La actividad debe existir y pertenecer a un curso publicado
  select a.type, a.config, a.passing_score
    into v_type, v_config, v_passing
  from public.activities a
  join public.lessons l on l.id = a.lesson_id
  join public.modules m on m.id = l.module_id
  join public.courses c on c.id = m.course_id
  where a.id = p_activity_id
    and c.is_published;

  if not found then
    raise exception 'La actividad no existe o no está publicada' using errcode = 'P0002';
  end if;

  -- 4. Se crea el intento (los conteos se actualizan al final)
  insert into public.activity_attempts (user_id, activity_id, score, correct_count, total_count, duration_seconds)
  values (v_uid, p_activity_id, 0, 0, 0, p_duration_seconds)
  returning id into v_attempt_id;

  if v_type in ('quiz', 'true_false') then
    -- 5a. Calificación pregunta por pregunta (sin respuesta = incorrecta)
    for q in
      select qq.id, qq.explanation
      from public.questions qq
      where qq.activity_id = p_activity_id
      order by qq.position
    loop
      v_total := v_total + 1;

      -- primera respuesta enviada para esta pregunta cuya opción le pertenezca
      select o.id, o.is_correct
        into v_opt_id, v_opt_ok
      from jsonb_array_elements(v_answers) with ordinality as e(item, ord)
      join public.question_options o
        on o.question_id = q.id
       and o.id::text = lower(btrim(e.item ->> 'option_id'))
      where lower(btrim(e.item ->> 'question_id')) = q.id::text
      order by e.ord
      limit 1;

      if not found then
        v_opt_id := null;
        v_opt_ok := false;
      end if;

      select o.id into v_correct_opt
      from public.question_options o
      where o.question_id = q.id and o.is_correct
      order by o.position
      limit 1;

      insert into public.attempt_answers (attempt_id, question_id, option_id, is_correct)
      values (v_attempt_id, q.id, v_opt_id, coalesce(v_opt_ok, false));

      if coalesce(v_opt_ok, false) then
        v_correct := v_correct + 1;
      end if;

      v_feedback := v_feedback || jsonb_build_array(jsonb_build_object(
        'question_id',       q.id,
        'correct',           coalesce(v_opt_ok, false),
        'correct_option_id', v_correct_opt,
        'explanation',       q.explanation
      ));
    end loop;

  elsif v_type = 'word_search' then
    -- 5b. Sopa de letras: palabras válidas encontradas ÷ total de config.words
    select coalesce(array_agg(distinct w), '{}')
      into v_words
    from (
      select public.normalize_word(t) as w
      from jsonb_array_elements_text(
        case when jsonb_typeof(v_config -> 'words') = 'array' then v_config -> 'words' else '[]'::jsonb end
      ) as t
    ) s
    where w <> '';

    select coalesce(array_agg(distinct w), '{}')
      into v_found_words
    from (
      select public.normalize_word(e #>> '{}') as w
      from jsonb_array_elements(v_found) as e
      where jsonb_typeof(e) = 'string'
    ) s
    where w <> '';

    v_total   := cardinality(v_words);
    v_correct := (select count(*)::int from unnest(v_words) w where w = any (v_found_words));
  end if;

  v_score := case when v_total = 0 then 0 else round(100.0 * v_correct / v_total)::int end;

  update public.activity_attempts
     set score = v_score, correct_count = v_correct, total_count = v_total
   where id = v_attempt_id;

  return jsonb_build_object(
    'attempt_id',    v_attempt_id,
    'score',         v_score,
    'correct_count', v_correct,
    'total_count',   v_total,
    'passed',        v_score >= v_passing,
    'feedback',      v_feedback
  );
end;
$$;

-- -----------------------------------------------------------------------------
-- rate_attempt: el dueño califica su intento de 1 a 5 estrellas.
-- -----------------------------------------------------------------------------
create or replace function public.rate_attempt(p_attempt_id uuid, p_rating int)
returns void
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Debes iniciar sesión para calificar' using errcode = '42501';
  end if;
  if p_rating is null or p_rating < 1 or p_rating > 5 then
    raise exception 'La calificación debe estar entre 1 y 5' using errcode = '22023';
  end if;

  update public.activity_attempts
     set rating = p_rating::smallint
   where id = p_attempt_id
     and user_id = v_uid;

  if not found then
    raise exception 'Intento no encontrado' using errcode = 'P0002';
  end if;
end;
$$;

-- -----------------------------------------------------------------------------
-- Dashboard docente (solo staff; si no, error 42501).
-- Las métricas consideran solo a estudiantes y padres/cuidadores.
-- -----------------------------------------------------------------------------
create or replace function public.dashboard_overview()
returns table (
  students        int,
  guardians       int,
  active_last_7d  int,
  avg_progress    numeric,
  avg_score       numeric
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
#variable_conflict use_column
begin
  if not public.is_staff() then
    raise exception 'Solo docentes o administradores pueden ver el tablero' using errcode = '42501';
  end if;

  return query
  with learners as (
    select p.id, p.role from public.profiles p where p.role in ('student', 'guardian')
  ),
  course_totals as (
    select m.course_id, count(l.id)::int as total
    from public.modules m join public.lessons l on l.module_id = m.id
    group by m.course_id
  ),
  enrollment_progress as (
    select e.user_id,
           coalesce(ct.total, 0) as total,
           (select count(*)::int
              from public.lesson_progress lp
              join public.lessons l on l.id = lp.lesson_id
              join public.modules m on m.id = l.module_id
             where lp.user_id = e.user_id and m.course_id = e.course_id) as done
    from public.enrollments e
    join learners lr on lr.id = e.user_id
    left join course_totals ct on ct.course_id = e.course_id
  ),
  active as (
    select a.user_id from public.activity_attempts a where a.created_at >= now() - interval '7 days'
    union
    select lp.user_id from public.lesson_progress lp where lp.completed_at >= now() - interval '7 days'
  )
  select
    (select count(*)::int from learners where role = 'student'),
    (select count(*)::int from learners where role = 'guardian'),
    (select count(*)::int from active ac join learners lr on lr.id = ac.user_id),
    coalesce((select round(avg(case when ep.total > 0 then 100.0 * ep.done / ep.total else 0 end), 1)
                from enrollment_progress ep), 0),
    coalesce((select round(avg(a.score), 1)
                from public.activity_attempts a join learners lr on lr.id = a.user_id), 0);
end;
$$;

create or replace function public.dashboard_activity_stats()
returns table (
  activity_id  uuid,
  title        text,
  course_title text,
  type         public.activity_type,
  attempts     int,
  avg_score    numeric,
  avg_rating   numeric
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
#variable_conflict use_column
begin
  if not public.is_staff() then
    raise exception 'Solo docentes o administradores pueden ver el tablero' using errcode = '42501';
  end if;

  return query
  select
    a.id,
    a.title,
    c.title,
    a.type,
    count(att.id)::int,
    coalesce(round(avg(att.score), 1), 0),
    round(avg(att.rating), 1)
  from public.activities a
  join public.lessons l on l.id = a.lesson_id
  join public.modules m on m.id = l.module_id
  join public.courses c on c.id = m.course_id
  left join (
    select x.* from public.activity_attempts x
    join public.profiles p on p.id = x.user_id and p.role in ('student', 'guardian')
  ) att on att.activity_id = a.id
  group by a.id, a.title, c.title, a.type, c.position, c.slug, m.position, l.position, a.position
  order by c.position, c.slug, m.position, l.position, a.position;
end;
$$;

create or replace function public.dashboard_concept_stats()
returns table (
  concept    text,
  answers    int,
  error_rate numeric
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
#variable_conflict use_column
begin
  if not public.is_staff() then
    raise exception 'Solo docentes o administradores pueden ver el tablero' using errcode = '42501';
  end if;

  return query
  select
    q.concept,
    count(*)::int,
    round(1 - avg(case when aa.is_correct then 1.0 else 0.0 end), 3)
  from public.attempt_answers aa
  join public.activity_attempts att on att.id = aa.attempt_id
  join public.profiles p on p.id = att.user_id and p.role in ('student', 'guardian')
  join public.questions q on q.id = aa.question_id
  where q.concept is not null and q.concept <> ''
  group by q.concept
  order by 3 desc, 2 desc, 1;
end;
$$;

create or replace function public.dashboard_student_progress()
returns table (
  user_id           uuid,
  full_name         text,
  role              public.user_role,
  grade             smallint,
  completed_lessons int,
  total_lessons     int,
  percent           numeric,
  last_activity_at  timestamptz
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
#variable_conflict use_column
begin
  if not public.is_staff() then
    raise exception 'Solo docentes o administradores pueden ver el tablero' using errcode = '42501';
  end if;

  return query
  with course_totals as (
    select m.course_id, count(l.id)::int as total
    from public.modules m join public.lessons l on l.module_id = m.id
    group by m.course_id
  ),
  per_user as (
    select e.user_id,
           sum(coalesce(ct.total, 0))::int as total,
           sum((select count(*)
                  from public.lesson_progress lp
                  join public.lessons l on l.id = lp.lesson_id
                  join public.modules m on m.id = l.module_id
                 where lp.user_id = e.user_id and m.course_id = e.course_id))::int as done
    from public.enrollments e
    left join course_totals ct on ct.course_id = e.course_id
    group by e.user_id
  )
  select
    p.id,
    p.full_name,
    p.role,
    p.grade,
    coalesce(pu.done, 0),
    coalesce(pu.total, 0),
    case when coalesce(pu.total, 0) = 0 then 0::numeric else round(100.0 * pu.done / pu.total) end,
    greatest(
      (select max(a.created_at) from public.activity_attempts a where a.user_id = p.id),
      (select max(lp.completed_at) from public.lesson_progress lp where lp.user_id = p.id)
    )
  from public.profiles p
  left join per_user pu on pu.user_id = p.id
  where p.role in ('student', 'guardian')
  order by p.full_name, p.id;
end;
$$;

commit;
