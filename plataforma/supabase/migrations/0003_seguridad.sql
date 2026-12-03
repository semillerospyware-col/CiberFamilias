-- =============================================================================
-- 0003_seguridad.sql
-- RLS en todas las tablas, políticas y privilegios para PostgREST.
-- Nota: la imagen de Supabase define privilegios por defecto que conceden ALL a
-- anon/authenticated sobre objetos nuevos de public; aquí se revocan y se
-- conceden solo los necesarios.
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- Activar RLS en todas las tablas
-- -----------------------------------------------------------------------------
alter table public.profiles          enable row level security;
alter table public.classrooms        enable row level security;
alter table public.classroom_members enable row level security;
alter table public.courses           enable row level security;
alter table public.modules           enable row level security;
alter table public.lessons           enable row level security;
alter table public.activities        enable row level security;
alter table public.questions         enable row level security;
alter table public.question_options  enable row level security;
alter table public.enrollments       enable row level security;
alter table public.lesson_progress   enable row level security;
alter table public.activity_attempts enable row level security;
alter table public.attempt_answers   enable row level security;

-- -----------------------------------------------------------------------------
-- Contenido: lectura pública si el curso está publicado; escritura solo staff.
-- (la política "for all" de staff también le permite leer lo no publicado)
-- -----------------------------------------------------------------------------
create policy courses_read_published on public.courses
  for select to anon, authenticated
  using (is_published);
create policy courses_staff_all on public.courses
  for all to authenticated
  using (public.is_staff()) with check (public.is_staff());

create policy modules_read_published on public.modules
  for select to anon, authenticated
  using (exists (
    select 1 from public.courses c
    where c.id = modules.course_id and c.is_published
  ));
create policy modules_staff_all on public.modules
  for all to authenticated
  using (public.is_staff()) with check (public.is_staff());

create policy lessons_read_published on public.lessons
  for select to anon, authenticated
  using (exists (
    select 1 from public.modules m
    join public.courses c on c.id = m.course_id
    where m.id = lessons.module_id and c.is_published
  ));
create policy lessons_staff_all on public.lessons
  for all to authenticated
  using (public.is_staff()) with check (public.is_staff());

create policy activities_read_published on public.activities
  for select to anon, authenticated
  using (exists (
    select 1 from public.lessons l
    join public.modules m on m.id = l.module_id
    join public.courses c on c.id = m.course_id
    where l.id = activities.lesson_id and c.is_published
  ));
create policy activities_staff_all on public.activities
  for all to authenticated
  using (public.is_staff()) with check (public.is_staff());

create policy questions_read_published on public.questions
  for select to anon, authenticated
  using (exists (
    select 1 from public.activities a
    join public.lessons l on l.id = a.lesson_id
    join public.modules m on m.id = l.module_id
    join public.courses c on c.id = m.course_id
    where a.id = questions.activity_id and c.is_published
  ));
create policy questions_staff_all on public.questions
  for all to authenticated
  using (public.is_staff()) with check (public.is_staff());

create policy question_options_read_published on public.question_options
  for select to anon, authenticated
  using (exists (
    select 1 from public.questions q
    join public.activities a on a.id = q.activity_id
    join public.lessons l on l.id = a.lesson_id
    join public.modules m on m.id = l.module_id
    join public.courses c on c.id = m.course_id
    where q.id = question_options.question_id and c.is_published
  ));
create policy question_options_staff_all on public.question_options
  for all to authenticated
  using (public.is_staff()) with check (public.is_staff());

-- -----------------------------------------------------------------------------
-- Perfiles: cada quien lee y actualiza el suyo (sin role); staff lee todos.
-- No hay INSERT/DELETE para usuarios: el perfil lo crea handle_new_user.
-- -----------------------------------------------------------------------------
create policy profiles_select_own_or_staff on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or public.is_staff());
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- -----------------------------------------------------------------------------
-- Inscripciones y progreso de lecciones: cada quien lee e inserta lo suyo.
-- -----------------------------------------------------------------------------
create policy enrollments_select_own_or_staff on public.enrollments
  for select to authenticated
  using (user_id = (select auth.uid()) or public.is_staff());
create policy enrollments_insert_own on public.enrollments
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (select 1 from public.courses c where c.id = course_id and c.is_published)
  );

create policy lesson_progress_select_own_or_staff on public.lesson_progress
  for select to authenticated
  using (user_id = (select auth.uid()) or public.is_staff());
create policy lesson_progress_insert_own on public.lesson_progress
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.lessons l
      join public.modules m on m.id = l.module_id
      join public.courses c on c.id = m.course_id
      where l.id = lesson_id and c.is_published
    )
  );

-- -----------------------------------------------------------------------------
-- Intentos y respuestas: cada quien lee lo suyo; staff lee todo.
-- La inserción se hace SOLO mediante submit_activity_attempt (security definer)
-- para que nadie pueda fabricar puntajes; la calificación, con rate_attempt.
-- -----------------------------------------------------------------------------
create policy activity_attempts_select_own_or_staff on public.activity_attempts
  for select to authenticated
  using (user_id = (select auth.uid()) or public.is_staff());

create policy attempt_answers_select_own_or_staff on public.attempt_answers
  for select to authenticated
  using (
    public.is_staff()
    or exists (
      select 1 from public.activity_attempts a
      where a.id = attempt_answers.attempt_id and a.user_id = (select auth.uid())
    )
  );

-- -----------------------------------------------------------------------------
-- Aulas: el docente gestiona las suyas; el miembro ve las suyas.
-- -----------------------------------------------------------------------------
create policy classrooms_select on public.classrooms
  for select to authenticated
  using (
    teacher_id = (select auth.uid())
    or public.is_staff()
    or public.is_classroom_member(id)
  );
create policy classrooms_teacher_insert on public.classrooms
  for insert to authenticated
  with check (teacher_id = (select auth.uid()) and public.is_staff());
create policy classrooms_teacher_update on public.classrooms
  for update to authenticated
  using (teacher_id = (select auth.uid()) and public.is_staff())
  with check (teacher_id = (select auth.uid()) and public.is_staff());
create policy classrooms_teacher_delete on public.classrooms
  for delete to authenticated
  using (teacher_id = (select auth.uid()) and public.is_staff());

create policy classroom_members_select on public.classroom_members
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or public.is_classroom_teacher(classroom_id)
    or public.is_staff()
  );
create policy classroom_members_teacher_insert on public.classroom_members
  for insert to authenticated
  with check (public.is_classroom_teacher(classroom_id));
create policy classroom_members_teacher_delete on public.classroom_members
  for delete to authenticated
  using (public.is_classroom_teacher(classroom_id));

-- =============================================================================
-- Privilegios
-- =============================================================================
grant usage on schema public to anon, authenticated, service_role;

-- Partir de cero para anon/authenticated (anula los privilegios por defecto).
revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;

-- service_role: acceso completo (scripts administrativos; tiene BYPASSRLS).
grant all on all tables in schema public to service_role;
grant all on all sequences in schema public to service_role;

-- Contenido: lectura para anon y authenticated; escritura (filtrada por RLS a staff).
grant select on public.courses, public.modules, public.lessons, public.activities, public.questions
  to anon, authenticated;
grant insert, update, delete on public.courses, public.modules, public.lessons, public.activities,
  public.questions, public.question_options
  to authenticated;

-- question_options: privilegio por columna; is_correct NO es legible.
-- (consecuencia: "select=*" sobre question_options falla; hay que listar columnas)
grant select (id, question_id, position, label) on public.question_options to anon, authenticated;

-- Perfiles: leer; actualizar solo nombre y grado (nunca role ni id).
grant select on public.profiles to authenticated;
grant update (full_name, grade) on public.profiles to authenticated;

-- Inscripciones y progreso: leer e insertar (completed_at de enrollments lo fija el trigger).
grant select on public.enrollments, public.lesson_progress to authenticated;
grant insert (user_id, course_id) on public.enrollments to authenticated;
grant insert (user_id, lesson_id, completed_at) on public.lesson_progress to authenticated;

-- Intentos: solo lectura directa (se escriben por RPC).
grant select on public.activity_attempts, public.attempt_answers to authenticated;

-- Aulas
grant select, insert, update, delete on public.classrooms to authenticated;
grant select, insert, delete on public.classroom_members to authenticated;

-- Vista de progreso
grant select on public.my_course_progress to authenticated;

-- -----------------------------------------------------------------------------
-- Funciones: nada ejecutable por defecto; luego se concede lo necesario.
-- -----------------------------------------------------------------------------
revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on all functions in schema public to service_role;

-- usadas dentro de políticas RLS (las evalúa el rol que consulta)
grant execute on function public.is_staff() to anon, authenticated;
grant execute on function public.is_classroom_teacher(uuid) to authenticated;
grant execute on function public.is_classroom_member(uuid) to authenticated;

-- RPC del contrato
grant execute on function public.submit_activity_attempt(uuid, jsonb, int) to authenticated;
grant execute on function public.rate_attempt(uuid, int) to authenticated;
grant execute on function public.dashboard_overview() to authenticated;
grant execute on function public.dashboard_activity_stats() to authenticated;
grant execute on function public.dashboard_concept_stats() to authenticated;
grant execute on function public.dashboard_student_progress() to authenticated;

-- generate_classroom_code se usa como DEFAULT al insertar aulas
grant execute on function public.generate_classroom_code() to authenticated;


commit;
