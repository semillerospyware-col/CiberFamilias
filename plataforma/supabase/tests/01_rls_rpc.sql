-- =============================================================================
-- 01_rls_rpc.sql — Pruebas de trigger, RLS, privilegios por columna y RPC.
-- Ejecutar con psql sobre una BD migrada y con seed (como postgres):
--   docker exec -i <contenedor> psql -U postgres -d postgres -v ON_ERROR_STOP=1 < supabase/tests/01_rls_rpc.sql
-- Todo corre en una transacción que termina en ROLLBACK: no deja datos.
-- Cada prueba imprime "OK: ..." o aborta con "FALLO: ...".
-- =============================================================================
\set QUIET on
\pset tuples_only on
\pset format unaligned

begin;

-- Línea base: la BD puede traer ya usuarios (p. ej. los demo de seed-users).
select set_config('test.base_students', (select count(*) from public.profiles where role = 'student')::text, false),
       set_config('test.base_guardians', (select count(*) from public.profiles where role = 'guardian')::text, false),
       set_config('test.base_profiles', (select count(*) from public.profiles)::text, false);

-- Usuarios de prueba (ids fijos)
\set est1 '11111111-1111-1111-1111-111111111111'
\set est2 '22222222-2222-2222-2222-222222222222'
\set doc  '33333333-3333-3333-3333-333333333333'
\set pad  '44444444-4444-4444-4444-444444444444'
\set rar  '55555555-5555-5555-5555-555555555555'

select set_config('test.est1', :'est1', false), set_config('test.est2', :'est2', false),
       set_config('test.doc', :'doc', false), set_config('test.pad', :'pad', false),
       set_config('test.rar', :'rar', false);

-- -----------------------------------------------------------------------------
-- 1. Trigger handle_new_user
-- -----------------------------------------------------------------------------
insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at) values
  (:'est1', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'est1@prueba.local',
   '{"full_name":"Ana Estudiante","role":"student","grade":"11"}', now(), now()),
  (:'est2', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'est2@prueba.local',
   '{"full_name":"Beto Estudiante","role":"student","grade":10}', now(), now()),
  (:'doc',  '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'docente@prueba.local',
   '{"full_name":"Carla Docente","role":"teacher"}', now(), now()),
  (:'pad',  '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'padre@prueba.local',
   '{"full_name":"Diego Padre","role":"guardian","grade":"11"}', now(), now()),
  (:'rar',  '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'sin.nombre@prueba.local',
   '{"role":"admin","grade":"9"}', now(), now());

do $$
declare r record;
begin
  select * into r from public.profiles where id = current_setting('test.est1')::uuid;
  if r is null or r.full_name <> 'Ana Estudiante' or r.role <> 'student' or r.grade <> 11 then
    raise exception 'FALLO: perfil de est1 incorrecto: %', r;
  end if;
  select * into r from public.profiles where id = current_setting('test.est2')::uuid;
  if r.grade <> 10 then raise exception 'FALLO: grado numérico en metadatos no se guardó: %', r; end if;
  select * into r from public.profiles where id = current_setting('test.doc')::uuid;
  if r.role <> 'student' then raise exception 'FALLO: role teacher desde metadatos debió quedar student: %', r; end if;
  select * into r from public.profiles where id = current_setting('test.pad')::uuid;
  if r.role <> 'guardian' or r.grade is not null then raise exception 'FALLO: perfil de padre incorrecto: %', r; end if;
  select * into r from public.profiles where id = current_setting('test.rar')::uuid;
  if r.role <> 'student' or r.grade is not null or r.full_name <> 'sin.nombre' then
    raise exception 'FALLO: perfil con metadatos raros incorrecto: %', r;
  end if;
  raise notice 'OK: handle_new_user crea perfiles (role solo student|guardian, grado validado, nombre por defecto)';
end $$;

-- El script de infra promueve al docente con service_role
set local role service_role;
update public.profiles set role = 'teacher' where id = :'doc';
reset role;
do $$ begin
  if (select role from public.profiles where id = current_setting('test.doc')::uuid) <> 'teacher' then
    raise exception 'FALLO: service_role no pudo cambiar el rol';
  end if;
  raise notice 'OK: service_role puede asignar el rol teacher';
end $$;

-- Datos de referencia (como postgres): actividades e ids de opciones correctas/incorrectas
select a.id as quiz_id from activities a where a.title = 'Cazador de phishing' \gset
select a.id as ws_id from activities a where a.title = 'Sopa de letras: huella digital' \gset
select a.id as tf_id from activities a where a.title = 'Verdadero o falso: biometría' \gset
select q.id as q1, (select o.id from question_options o where o.question_id = q.id and o.is_correct) as q1_ok
  from questions q where q.activity_id = :'quiz_id' and q.position = 1 \gset
select q.id as q2, (select o.id from question_options o where o.question_id = q.id and not o.is_correct limit 1) as q2_bad
  from questions q where q.activity_id = :'quiz_id' and q.position = 2 \gset
select q.id as q4, (select o.id from question_options o where o.question_id = q.id and o.is_correct) as q4_ok
  from questions q where q.activity_id = :'quiz_id' and q.position = 4 \gset
select q.id as q3_any_option from question_options q
  join questions qq on qq.id = q.question_id where qq.activity_id = :'quiz_id' and qq.position = 3 limit 1 \gset

select set_config('test.quiz_id', :'quiz_id', false), set_config('test.ws_id', :'ws_id', false),
       set_config('test.tf_id', :'tf_id', false);

-- -----------------------------------------------------------------------------
-- 2. anon: lee contenido publicado, pero no is_correct
-- -----------------------------------------------------------------------------
set local role anon;
select set_config('request.jwt.claims', '{"role":"anon"}', true);
do $$ begin
  if (select count(*) from public.courses) <> 2 then raise exception 'FALLO: anon no ve los 2 cursos'; end if;
  if (select count(*) from public.lessons) = 0 then raise exception 'FALLO: anon no ve lecciones'; end if;
  perform id, question_id, position, label from public.question_options limit 1;
  if not found then raise exception 'FALLO: anon no ve columnas permitidas de question_options'; end if;
  raise notice 'OK: anon lee contenido publicado';
end $$;
do $$ begin
  perform is_correct from public.question_options limit 1;
  raise exception 'FALLO: anon pudo leer is_correct';
exception when insufficient_privilege then raise notice 'OK: anon no puede leer question_options.is_correct';
end $$;
do $$ begin
  perform public.submit_activity_attempt(current_setting('test.quiz_id')::uuid, '{}'::jsonb, 10);
  raise exception 'FALLO: anon pudo enviar un intento';
exception when insufficient_privilege then raise notice 'OK: anon no puede ejecutar submit_activity_attempt';
end $$;
do $$ begin
  perform 1 from public.profiles limit 1;
  raise exception 'FALLO: anon pudo leer profiles';
exception when insufficient_privilege then raise notice 'OK: anon no puede leer profiles';
end $$;
reset role;

-- -----------------------------------------------------------------------------
-- 3. Estudiante 1 autenticado
-- -----------------------------------------------------------------------------
select set_config('request.jwt.claims', json_build_object('sub', :'est1', 'role', 'authenticated')::text, true);
set local role authenticated;

do $$ begin
  if (select count(*) from public.courses) <> 2 then raise exception 'FALLO: estudiante no ve cursos'; end if;
  raise notice 'OK: estudiante lee cursos';
end $$;
do $$ begin
  perform is_correct from public.question_options limit 1;
  raise exception 'FALLO: estudiante pudo leer is_correct';
exception when insufficient_privilege then raise notice 'OK: estudiante no puede leer is_correct';
end $$;
do $$ begin
  perform * from public.question_options limit 1;
  raise exception 'FALLO: select * sobre question_options no debería funcionar';
exception when insufficient_privilege then raise notice 'OK: select * sobre question_options es rechazado (hay que listar columnas)';
end $$;

-- 3a. Quiz: Q1 correcta, Q2 incorrecta, Q3 opción de otra pregunta (inválida), Q4 correcta (UUID en mayúsculas)
select public.submit_activity_attempt(
  :'quiz_id',
  json_build_object('answers', json_build_array(
    json_build_object('question_id', :'q1', 'option_id', :'q1_ok'),
    json_build_object('question_id', :'q2', 'option_id', :'q2_bad'),
    json_build_object('question_id', :'q2', 'option_id', :'q1_ok'),
    json_build_object('question_id', upper(:'q4'), 'option_id', upper(:'q4_ok')),
    'basura'
  ))::jsonb,
  95) as quiz_result \gset
select set_config('test.quiz_result', :'quiz_result', false);
do $$
declare r jsonb := current_setting('test.quiz_result')::jsonb;
begin
  if (r->>'score')::int <> 50 or (r->>'correct_count')::int <> 2 or (r->>'total_count')::int <> 4
     or (r->>'passed')::boolean is distinct from false
     or jsonb_array_length(r->'feedback') <> 4
     or r->>'attempt_id' is null then
    raise exception 'FALLO: resultado del quiz inesperado: %', r;
  end if;
  if exists (select 1 from jsonb_array_elements(r->'feedback') f
             where not (f ? 'question_id' and f ? 'correct' and f ? 'correct_option_id' and f ? 'explanation')
                or f->>'correct_option_id' is null or f->>'explanation' is null) then
    raise exception 'FALLO: feedback con formato incorrecto: %', r->'feedback';
  end if;
  if (r->'feedback'->0->>'correct')::boolean is not true or (r->'feedback'->2->>'correct')::boolean is not false then
    raise exception 'FALLO: corrección por pregunta incorrecta: %', r->'feedback';
  end if;
  if (select count(*) from public.attempt_answers where attempt_id = (r->>'attempt_id')::uuid) <> 4 then
    raise exception 'FALLO: no se guardaron las 4 respuestas';
  end if;
  raise notice 'OK: quiz calificado en BD (50 %%, 2/4, sin responder = incorrecta): %', r;
end $$;
select set_config('test.est1_attempt', (:'quiz_result'::jsonb)->>'attempt_id', false);

-- 3b. Sopa de letras: 3 válidas de 7 (normaliza mayúsculas/acentos/espacios, ignora repetidas e inexistentes)
do $$
declare r jsonb;
begin
  r := public.submit_activity_attempt(current_setting('test.ws_id')::uuid,
        '{"found_words":["huella"," Perfil ","ubicación","NOEXISTE","HUELLA", 7]}'::jsonb, 120);
  if (r->>'score')::int <> 43 or (r->>'correct_count')::int <> 3 or (r->>'total_count')::int <> 7
     or (r->>'passed')::boolean or r->'feedback' <> '[]'::jsonb then
    raise exception 'FALLO: sopa de letras parcial inesperada: %', r;
  end if;
  r := public.submit_activity_attempt(current_setting('test.ws_id')::uuid,
        '{"found_words":["HUELLA","PERFIL","COOKIES","PRIVACIDAD","ETIQUETA","UBICACION","HISTORIAL"]}'::jsonb, 60);
  if (r->>'score')::int <> 100 or not (r->>'passed')::boolean then
    raise exception 'FALLO: sopa de letras completa inesperada: %', r;
  end if;
  raise notice 'OK: word_search calificado (3/7 = 43, 7/7 = 100 aprobado)';
end $$;

-- 3c. Verdadero/falso sin respuestas: 0 %, todas incorrectas
do $$
declare r jsonb;
begin
  r := public.submit_activity_attempt(current_setting('test.tf_id')::uuid, '{"answers":[]}'::jsonb, 5);
  if (r->>'score')::int <> 0 or (r->>'total_count')::int <> 3 or jsonb_array_length(r->'feedback') <> 3 then
    raise exception 'FALLO: true_false vacío inesperado: %', r;
  end if;
  raise notice 'OK: true_false sin respuestas = 0 %%';
end $$;

-- 3d. Errores de validación
do $$ begin
  perform public.submit_activity_attempt(current_setting('test.quiz_id')::uuid, '{}'::jsonb, 99999);
  raise exception 'FALLO: duración fuera de rango aceptada';
exception when sqlstate '22023' then raise notice 'OK: duración fuera de 0..14400 → 22023';
end $$;
do $$ begin
  perform public.submit_activity_attempt(current_setting('test.quiz_id')::uuid, '{"answers":{}}'::jsonb, 10);
  raise exception 'FALLO: answers no-arreglo aceptado';
exception when sqlstate '22023' then raise notice 'OK: answers inválido → 22023';
end $$;
do $$ begin
  perform public.submit_activity_attempt(gen_random_uuid(), '{}'::jsonb, 10);
  raise exception 'FALLO: actividad inexistente aceptada';
exception when sqlstate 'P0002' then raise notice 'OK: actividad inexistente → P0002';
end $$;

-- 3e. No puede insertar intentos directamente (solo vía RPC)
do $$ begin
  insert into public.activity_attempts (user_id, activity_id, score)
  values (current_setting('test.est1')::uuid, current_setting('test.quiz_id')::uuid, 100);
  raise exception 'FALLO: insertó un intento directamente';
exception when insufficient_privilege then raise notice 'OK: no se pueden fabricar intentos sin la RPC';
end $$;

-- 3f. rate_attempt
do $$ begin
  perform public.rate_attempt(current_setting('test.est1_attempt')::uuid, 4);
  if (select rating from public.activity_attempts where id = current_setting('test.est1_attempt')::uuid) <> 4 then
    raise exception 'FALLO: rating no guardado';
  end if;
  raise notice 'OK: rate_attempt guarda la calificación del dueño';
end $$;
do $$ begin
  perform public.rate_attempt(current_setting('test.est1_attempt')::uuid, 6);
  raise exception 'FALLO: rating 6 aceptado';
exception when sqlstate '22023' then raise notice 'OK: rating fuera de 1..5 → 22023';
end $$;

-- 3g. Perfil: puede cambiar su nombre, no su rol ni el perfil de otros
do $$ begin
  update public.profiles set role = 'teacher' where id = current_setting('test.est1')::uuid;
  raise exception 'FALLO: el estudiante cambió su rol';
exception when insufficient_privilege then raise notice 'OK: el estudiante no puede cambiar su rol';
end $$;
do $$
declare n int;
begin
  update public.profiles set full_name = 'Ana E.' where id = current_setting('test.est1')::uuid;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'FALLO: no pudo actualizar su nombre'; end if;
  update public.profiles set full_name = 'Hackeado' where id = current_setting('test.est2')::uuid;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FALLO: actualizó el perfil de otro usuario'; end if;
  if (select count(*) from public.profiles) <> 1 then raise exception 'FALLO: el estudiante ve perfiles ajenos'; end if;
  raise notice 'OK: el estudiante solo ve y edita su propio perfil (nombre/grado)';
end $$;

-- 3h. Inscripción, progreso y finalización del curso
do $$
declare v_course uuid; n int;
begin
  select id into v_course from public.courses where slug = 'ruta-estudiantes';
  insert into public.enrollments (user_id, course_id) values (current_setting('test.est1')::uuid, v_course);
  begin
    insert into public.enrollments (user_id, course_id) values (current_setting('test.est2')::uuid, v_course);
    raise exception 'FALLO: inscribió a otro usuario';
  exception when insufficient_privilege then null;
  end;
  -- equivalente a upsert con ignoreDuplicates de supabase-js
  insert into public.enrollments (user_id, course_id) values (current_setting('test.est1')::uuid, v_course)
  on conflict do nothing;

  insert into public.lesson_progress (user_id, lesson_id)
  select current_setting('test.est1')::uuid, l.id
  from public.lessons l join public.modules m on m.id = l.module_id
  where m.course_id = v_course and l.slug <> 'cierre-de-la-ruta';

  if (select completed_at from public.enrollments where course_id = v_course) is not null then
    raise exception 'FALLO: curso marcado completo antes de tiempo';
  end if;
  if (select percent from public.my_course_progress where course_id = v_course) <> 90 then
    raise exception 'FALLO: percent esperado 90, obtenido %', (select percent from public.my_course_progress);
  end if;

  insert into public.lesson_progress (user_id, lesson_id)
  select current_setting('test.est1')::uuid, l.id from public.lessons l
  join public.modules m on m.id = l.module_id
  where m.course_id = v_course and l.slug = 'cierre-de-la-ruta';

  if (select completed_at from public.enrollments where course_id = v_course) is null then
    raise exception 'FALLO: el trigger no marcó completed_at';
  end if;
  select count(*) into n from public.my_course_progress where percent = 100 and completed_lessons = 10 and total_lessons = 10;
  if n <> 1 then raise exception 'FALLO: my_course_progress no refleja 100 %%'; end if;

  -- completar una lección de otro curso inscribe automáticamente
  insert into public.lesson_progress (user_id, lesson_id)
  select current_setting('test.est1')::uuid, l.id from public.lessons l where l.slug = 'bienvenida-ruta-padres';
  if (select count(*) from public.my_course_progress) <> 2 then
    raise exception 'FALLO: completar una lección no inscribió en el curso';
  end if;
  raise notice 'OK: inscripción propia, progreso, completed_at por trigger y my_course_progress (0..100)';
end $$;

-- 3i. dashboard prohibido para estudiantes
do $$ begin
  perform * from public.dashboard_overview();
  raise exception 'FALLO: el estudiante vio el dashboard';
exception when insufficient_privilege then raise notice 'OK: dashboard_overview() → 42501 para estudiante';
end $$;
do $$ begin
  perform * from public.dashboard_student_progress();
  raise exception 'FALLO: el estudiante vio dashboard_student_progress';
exception when insufficient_privilege then raise notice 'OK: dashboard_student_progress() → 42501 para estudiante';
end $$;
reset role;

-- -----------------------------------------------------------------------------
-- 4. Estudiante 2: no ve intentos ni respuestas de otros, no puede calificarlos
-- -----------------------------------------------------------------------------
select set_config('request.jwt.claims', json_build_object('sub', :'est2', 'role', 'authenticated')::text, true);
set local role authenticated;
do $$ begin
  if (select count(*) from public.activity_attempts) <> 0 then raise exception 'FALLO: est2 ve intentos ajenos'; end if;
  if (select count(*) from public.attempt_answers) <> 0 then raise exception 'FALLO: est2 ve respuestas ajenas'; end if;
  if (select count(*) from public.enrollments) <> 0 then raise exception 'FALLO: est2 ve inscripciones ajenas'; end if;
  if (select count(*) from public.my_course_progress) <> 0 then raise exception 'FALLO: est2 ve progreso ajeno'; end if;
  raise notice 'OK: un estudiante no puede leer intentos, respuestas ni progreso de otro';
end $$;
do $$ begin
  perform public.rate_attempt(current_setting('test.est1_attempt')::uuid, 1);
  raise exception 'FALLO: est2 calificó un intento ajeno';
exception when sqlstate 'P0002' then raise notice 'OK: rate_attempt sobre intento ajeno → P0002';
end $$;
reset role;

-- -----------------------------------------------------------------------------
-- 5. Docente: dashboard y lectura global
-- -----------------------------------------------------------------------------
-- curso no publicado (solo visible para staff)
insert into public.courses (slug, title, audience, position, is_published)
values ('borrador-docente', 'Borrador', 'students', 3, false);

select set_config('request.jwt.claims', json_build_object('sub', :'doc', 'role', 'authenticated')::text, true);
set local role authenticated;
do $$
declare o record; n int;
begin
  select * into o from public.dashboard_overview();
  -- est1, est2, rar = 3 estudiantes; pad = 1 padre (más los que ya hubiera en la BD)
  if o.students <> 3 + current_setting('test.base_students')::int
     or o.guardians <> 1 + current_setting('test.base_guardians')::int or o.active_last_7d <> 1 or o.avg_score is null or o.avg_progress is null then
    raise exception 'FALLO: dashboard_overview inesperado: %', o;
  end if;
  select count(*) into n from public.dashboard_overview();
  if n <> 1 then raise exception 'FALLO: dashboard_overview debe devolver una fila'; end if;
  select count(*) into n from public.dashboard_activity_stats();
  if n <> 18 then raise exception 'FALLO: dashboard_activity_stats devolvió % filas', n; end if;
  if (select attempts from public.dashboard_activity_stats() where title = 'Sopa de letras: huella digital') <> 2 then
    raise exception 'FALLO: conteo de intentos por actividad';
  end if;
  if (select avg_rating from public.dashboard_activity_stats() where title = 'Cazador de phishing') <> 4 then
    raise exception 'FALLO: avg_rating';
  end if;
  if not exists (select 1 from public.dashboard_concept_stats() where concept = 'phishing' and answers = 3 and error_rate between 0 and 1) then
    raise exception 'FALLO: dashboard_concept_stats: %', (select json_agg(t) from public.dashboard_concept_stats() t);
  end if;
  select count(*) into n from public.dashboard_student_progress();
  if n <> 4 + current_setting('test.base_students')::int + current_setting('test.base_guardians')::int then
    raise exception 'FALLO: dashboard_student_progress devolvió % filas', n; end if;
  if not exists (select 1 from public.dashboard_student_progress()
                 where user_id = current_setting('test.est1')::uuid and completed_lessons = 11
                   and total_lessons = 21 and last_activity_at is not null) then
    raise exception 'FALLO: progreso de est1 en dashboard: %', (select json_agg(t) from public.dashboard_student_progress() t);
  end if;
  if (select count(*) from public.activity_attempts) < 4 then raise exception 'FALLO: docente no ve todos los intentos'; end if;
  if (select count(*) from public.profiles) <> 5 + current_setting('test.base_profiles')::int then raise exception 'FALLO: docente no ve todos los perfiles'; end if;
  if (select count(*) from public.courses) <> 3 then raise exception 'FALLO: docente no ve el curso no publicado'; end if;
  raise notice 'OK: dashboards funcionan para el docente: %', o;
end $$;
reset role;

-- el estudiante no ve el curso no publicado
select set_config('request.jwt.claims', json_build_object('sub', :'est1', 'role', 'authenticated')::text, true);
set local role authenticated;
do $$ begin
  if exists (select 1 from public.courses where slug = 'borrador-docente') then
    raise exception 'FALLO: estudiante ve curso no publicado';
  end if;
  raise notice 'OK: el contenido no publicado es invisible para estudiantes';
end $$;
reset role;

-- -----------------------------------------------------------------------------
-- 6. Integridad: slug de lección único por curso
-- -----------------------------------------------------------------------------
do $$
declare v_mod uuid; v_mod_padres uuid;
begin
  select m.id into v_mod from public.modules m join public.courses c on c.id = m.course_id
   where c.slug = 'ruta-estudiantes' and m.position = 2;
  begin
    insert into public.lessons (module_id, position, slug, title) values (v_mod, 9, 'bienvenida', 'Duplicada');
    raise exception 'FALLO: slug duplicado en el mismo curso aceptado';
  exception when unique_violation then null;
  end;
  select m.id into v_mod_padres from public.modules m join public.courses c on c.id = m.course_id
   where c.slug = 'ruta-padres' and m.position = 2;
  insert into public.lessons (module_id, position, slug, title) values (v_mod_padres, 9, 'bienvenida', 'Mismo slug, otro curso');
  raise notice 'OK: slug de lección único por curso (repetible entre cursos)';
end $$;

\echo 'TODAS LAS PRUEBAS PASARON'
rollback;
