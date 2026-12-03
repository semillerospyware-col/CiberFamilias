-- =============================================================================
-- 0001_esquema.sql
-- Esquema relacional de CiberFamilias (MVP de cursos). Contrato: ARQUITECTURA.md §6.
-- Crea tipos enumerados, tablas, restricciones, índices y triggers genéricos
-- (updated_at y unicidad del slug de lección por curso).
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- Tipos enumerados
-- -----------------------------------------------------------------------------
create type public.user_role as enum ('student', 'guardian', 'teacher', 'admin');
create type public.course_audience as enum ('students', 'guardians');
create type public.activity_type as enum ('quiz', 'true_false', 'word_search');

-- -----------------------------------------------------------------------------
-- Perfiles (1 a 1 con auth.users)
-- -----------------------------------------------------------------------------
create table public.profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  full_name   text not null check (char_length(btrim(full_name)) between 1 and 120),
  role        public.user_role not null default 'student',
  grade       smallint null check (grade in (10, 11)),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
comment on table public.profiles is 'Perfil de cada usuario de auth.users. El rol solo lo cambia service_role.';

create index profiles_role_idx on public.profiles (role);

-- -----------------------------------------------------------------------------
-- Aulas (clases del docente)
-- -----------------------------------------------------------------------------
-- Genera un código de clase de 7 caracteres (sin 0/O/1/I para evitar confusiones).
create or replace function public.generate_classroom_code()
returns char(7)
language sql
volatile
set search_path = public, pg_temp
as $$
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + floor(random() * 32)::int, 1), '')::char(7)
  from generate_series(1, 7);
$$;

create table public.classrooms (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (char_length(btrim(name)) between 1 and 120),
  code        char(7) not null unique default public.generate_classroom_code()
              check (code ~ '^[A-Z0-9]{7}$'),
  teacher_id  uuid not null references public.profiles (id) on delete cascade,
  created_at  timestamptz not null default now()
);
create index classrooms_teacher_id_idx on public.classrooms (teacher_id);

create table public.classroom_members (
  classroom_id  uuid not null references public.classrooms (id) on delete cascade,
  user_id       uuid not null references public.profiles (id) on delete cascade,
  joined_at     timestamptz not null default now(),
  primary key (classroom_id, user_id)
);
-- classroom_id ya está cubierto por la PK (columna líder).
create index classroom_members_user_id_idx on public.classroom_members (user_id);

-- -----------------------------------------------------------------------------
-- Contenido: cursos → módulos → lecciones → actividades → preguntas → opciones
-- -----------------------------------------------------------------------------
create table public.courses (
  id            uuid primary key default gen_random_uuid(),
  slug          text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  title         text not null check (char_length(btrim(title)) > 0),
  summary       text not null default '',
  description   text not null default '',
  audience      public.course_audience not null,
  position      int not null default 1 check (position >= 1),
  is_published  boolean not null default true,
  created_by    uuid null references public.profiles (id) on delete set null,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index courses_created_by_idx on public.courses (created_by);
create index courses_audience_position_idx on public.courses (audience, position);

create table public.modules (
  id          uuid primary key default gen_random_uuid(),
  course_id   uuid not null references public.courses (id) on delete cascade,
  position    int not null check (position >= 1),
  title       text not null check (char_length(btrim(title)) > 0),
  summary     text not null default '',
  created_at  timestamptz not null default now(),
  unique (course_id, position)  -- también sirve de índice para la FK course_id
);

create table public.lessons (
  id                 uuid primary key default gen_random_uuid(),
  module_id          uuid not null references public.modules (id) on delete cascade,
  position           int not null check (position >= 1),
  slug               text not null check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  title              text not null check (char_length(btrim(title)) > 0),
  content_md         text not null default '',
  video_url          text null check (video_url is null or video_url ~* '^https?://'),
  estimated_minutes  int not null default 5 check (estimated_minutes between 1 and 600),
  created_at         timestamptz not null default now(),
  unique (module_id, position)  -- también sirve de índice para la FK module_id
);
create index lessons_slug_idx on public.lessons (slug);

create table public.activities (
  id             uuid primary key default gen_random_uuid(),
  lesson_id      uuid not null references public.lessons (id) on delete cascade,
  type           public.activity_type not null,
  title          text not null check (char_length(btrim(title)) > 0),
  instructions   text not null default '',
  config         jsonb not null default '{}'::jsonb check (jsonb_typeof(config) = 'object'),
  passing_score  int not null default 60 check (passing_score between 0 and 100),
  position       int not null default 1 check (position >= 1),
  created_at     timestamptz not null default now(),
  unique (lesson_id, position),  -- también sirve de índice para la FK lesson_id
  -- una sopa de letras debe traer su lista de palabras
  constraint activities_word_search_config_chk
    check (type <> 'word_search' or jsonb_typeof(config -> 'words') = 'array')
);

create table public.questions (
  id           uuid primary key default gen_random_uuid(),
  activity_id  uuid not null references public.activities (id) on delete cascade,
  position     int not null check (position >= 1),
  prompt       text not null check (char_length(btrim(prompt)) > 0),
  explanation  text null,
  concept      text null,  -- etiqueta para detectar falencias por concepto
  created_at   timestamptz not null default now(),
  unique (activity_id, position)  -- también sirve de índice para la FK activity_id
);
create index questions_concept_idx on public.questions (concept);

create table public.question_options (
  id           uuid primary key default gen_random_uuid(),
  question_id  uuid not null references public.questions (id) on delete cascade,
  position     int not null check (position >= 1),
  label        text not null check (char_length(btrim(label)) > 0),
  is_correct   boolean not null default false,  -- NO legible por anon/authenticated (ver 0003)
  unique (question_id, position)  -- también sirve de índice para la FK question_id
);

-- -----------------------------------------------------------------------------
-- Progreso del usuario
-- -----------------------------------------------------------------------------
create table public.enrollments (
  user_id       uuid not null references public.profiles (id) on delete cascade,
  course_id     uuid not null references public.courses (id) on delete cascade,
  enrolled_at   timestamptz not null default now(),
  completed_at  timestamptz null,
  primary key (user_id, course_id)
);
create index enrollments_course_id_idx on public.enrollments (course_id);

create table public.lesson_progress (
  user_id       uuid not null references public.profiles (id) on delete cascade,
  lesson_id     uuid not null references public.lessons (id) on delete cascade,
  completed_at  timestamptz not null default now(),
  primary key (user_id, lesson_id)
);
create index lesson_progress_lesson_id_idx on public.lesson_progress (lesson_id);

create table public.activity_attempts (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references public.profiles (id) on delete cascade,
  activity_id       uuid not null references public.activities (id) on delete cascade,
  score             int not null check (score between 0 and 100),
  correct_count     int not null default 0 check (correct_count >= 0),
  total_count       int not null default 0 check (total_count >= 0),
  duration_seconds  int not null default 0 check (duration_seconds between 0 and 14400),  -- máx. 4 h
  rating            smallint null check (rating between 1 and 5),
  created_at        timestamptz not null default now(),
  constraint activity_attempts_counts_chk check (correct_count <= total_count)
);
create index activity_attempts_activity_id_idx on public.activity_attempts (activity_id);
create index activity_attempts_user_created_idx on public.activity_attempts (user_id, created_at desc);

create table public.attempt_answers (
  attempt_id   uuid not null references public.activity_attempts (id) on delete cascade,
  question_id  uuid not null references public.questions (id) on delete cascade,
  option_id    uuid null references public.question_options (id) on delete set null,
  is_correct   boolean not null default false,
  primary key (attempt_id, question_id)
);
create index attempt_answers_question_id_idx on public.attempt_answers (question_id);
create index attempt_answers_option_id_idx on public.attempt_answers (option_id);

-- -----------------------------------------------------------------------------
-- Trigger genérico updated_at
-- -----------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

create trigger courses_set_updated_at
  before update on public.courses
  for each row execute function public.set_updated_at();

-- -----------------------------------------------------------------------------
-- Slug de lección único por curso
-- (la lección no guarda course_id, así que se valida con un trigger y un
--  candado consultivo por curso para evitar carreras entre transacciones)
-- -----------------------------------------------------------------------------
create or replace function public.ensure_lesson_slug_unique()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_course_id uuid;
begin
  select m.course_id into v_course_id from public.modules m where m.id = new.module_id;

  perform pg_advisory_xact_lock(hashtextextended('lesson_slug:' || v_course_id::text, 0));

  if exists (
    select 1
    from public.lessons l
    join public.modules m on m.id = l.module_id
    where m.course_id = v_course_id
      and l.slug = new.slug
      and l.id <> new.id
  ) then
    raise exception 'Ya existe una lección con el slug "%" en este curso', new.slug
      using errcode = '23505';
  end if;

  return new;
end;
$$;

create trigger lessons_slug_unique_per_course
  before insert or update of slug, module_id on public.lessons
  for each row execute function public.ensure_lesson_slug_unique();

-- Si un módulo cambia de curso, sus lecciones no pueden chocar con las del destino.
create or replace function public.ensure_module_move_keeps_slugs()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  perform pg_advisory_xact_lock(hashtextextended('lesson_slug:' || new.course_id::text, 0));

  if exists (
    select 1
    from public.lessons moved
    join public.lessons other on other.slug = moved.slug and other.module_id <> moved.module_id
    join public.modules om on om.id = other.module_id
    where moved.module_id = new.id
      and om.course_id = new.course_id
  ) then
    raise exception 'Mover el módulo duplicaría slugs de lecciones en el curso destino'
      using errcode = '23505';
  end if;

  return new;
end;
$$;

create trigger modules_move_keeps_lesson_slugs
  before update of course_id on public.modules
  for each row
  when (old.course_id is distinct from new.course_id)
  execute function public.ensure_module_move_keeps_slugs();

commit;
