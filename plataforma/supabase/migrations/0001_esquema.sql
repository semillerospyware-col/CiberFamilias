-- =============================================================================
-- 0001_esquema.sql
-- Esquema relacional de CiberFamilias (MVP de cursos). Contrato: ARQUITECTURA.md §6.
-- Crea tipos enumerados, tablas, restricciones, índices y triggers genéricos
-- (actualizado_en y unicidad del slug de lección por curso).
-- Todos los identificadores están en español (snake_case, sin tildes ni ñ).
--
-- Todas las restricciones se declaran a nivel de tabla y con nombre explícito:
--   pk_<tabla>                 clave primaria
--   fk_<tabla>_<columna>       clave foránea
--   uq_<tabla>_<columnas>      unicidad
--   ck_<tabla>_<columna|regla> verificación (check)
-- Los índices se nombran idx_<tabla>_<columnas>.
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- Tipos enumerados
-- -----------------------------------------------------------------------------
create type public.rol_usuario as enum ('estudiante', 'acudiente', 'docente', 'administrador');
create type public.audiencia_curso as enum ('estudiantes', 'acudientes');
create type public.tipo_actividad as enum ('cuestionario', 'verdadero_falso', 'sopa_letras');

-- -----------------------------------------------------------------------------
-- Perfiles (1 a 1 con auth.users)
-- -----------------------------------------------------------------------------
create table public.perfiles (
  id               uuid not null,
  nombre_completo  text not null,
  rol              public.rol_usuario not null default 'estudiante',
  grado            smallint null,
  creado_en        timestamptz not null default now(),
  actualizado_en   timestamptz not null default now(),

  constraint pk_perfiles primary key (id),
  constraint fk_perfiles_id foreign key (id)
    references auth.users (id) on delete cascade,
  constraint ck_perfiles_nombre_completo check (char_length(btrim(nombre_completo)) between 1 and 120),
  constraint ck_perfiles_grado check (grado in (10, 11))
);
comment on table public.perfiles is 'Perfil de cada usuario de auth.users. El rol solo lo cambia service_role.';

create index idx_perfiles_rol on public.perfiles (rol);

-- -----------------------------------------------------------------------------
-- Aulas (clases del docente)
-- -----------------------------------------------------------------------------
-- Genera un código de aula de 7 caracteres (sin 0/O/1/I para evitar confusiones).
create or replace function public.generar_codigo_aula()
returns char(7)
language sql
volatile
set search_path = public, pg_temp
as $$
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + floor(random() * 32)::int, 1), '')::char(7)
  from generate_series(1, 7);
$$;

create table public.aulas (
  id          uuid not null default gen_random_uuid(),
  nombre      text not null,
  codigo      char(7) not null default public.generar_codigo_aula(),
  docente_id  uuid not null,
  creado_en   timestamptz not null default now(),

  constraint pk_aulas primary key (id),
  constraint uq_aulas_codigo unique (codigo),
  constraint fk_aulas_docente_id foreign key (docente_id)
    references public.perfiles (id) on delete cascade,
  constraint ck_aulas_nombre check (char_length(btrim(nombre)) between 1 and 120),
  constraint ck_aulas_codigo check (codigo ~ '^[A-Z0-9]{7}$')
);
create index idx_aulas_docente_id on public.aulas (docente_id);

create table public.miembros_aula (
  aula_id     uuid not null,
  usuario_id  uuid not null,
  unido_en    timestamptz not null default now(),

  constraint pk_miembros_aula primary key (aula_id, usuario_id),
  constraint fk_miembros_aula_aula_id foreign key (aula_id)
    references public.aulas (id) on delete cascade,
  constraint fk_miembros_aula_usuario_id foreign key (usuario_id)
    references public.perfiles (id) on delete cascade
);
-- aula_id ya está cubierto por la PK (columna líder).
create index idx_miembros_aula_usuario_id on public.miembros_aula (usuario_id);

-- -----------------------------------------------------------------------------
-- Contenido: cursos → módulos → lecciones → actividades → preguntas → opciones
-- -----------------------------------------------------------------------------
create table public.cursos (
  id              uuid not null default gen_random_uuid(),
  slug            text not null,
  titulo          text not null,
  resumen         text not null default '',
  descripcion     text not null default '',
  audiencia       public.audiencia_curso not null,
  posicion        int not null default 1,
  publicado       boolean not null default true,
  creado_por      uuid null,
  creado_en       timestamptz not null default now(),
  actualizado_en  timestamptz not null default now(),

  constraint pk_cursos primary key (id),
  constraint uq_cursos_slug unique (slug),
  constraint fk_cursos_creado_por foreign key (creado_por)
    references public.perfiles (id) on delete set null,
  constraint ck_cursos_slug check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  constraint ck_cursos_titulo check (char_length(btrim(titulo)) > 0),
  constraint ck_cursos_posicion check (posicion >= 1)
);
create index idx_cursos_creado_por on public.cursos (creado_por);
create index idx_cursos_audiencia_posicion on public.cursos (audiencia, posicion);

create table public.modulos (
  id         uuid not null default gen_random_uuid(),
  curso_id   uuid not null,
  posicion   int not null,
  titulo     text not null,
  resumen    text not null default '',
  creado_en  timestamptz not null default now(),

  constraint pk_modulos primary key (id),
  constraint fk_modulos_curso_id foreign key (curso_id)
    references public.cursos (id) on delete cascade,
  constraint uq_modulos_curso_id_posicion unique (curso_id, posicion),  -- también sirve de índice para la FK curso_id
  constraint ck_modulos_posicion check (posicion >= 1),
  constraint ck_modulos_titulo check (char_length(btrim(titulo)) > 0)
);

create table public.lecciones (
  id                 uuid not null default gen_random_uuid(),
  modulo_id          uuid not null,
  posicion           int not null,
  slug               text not null,
  titulo             text not null,
  contenido_md       text not null default '',
  url_video          text null,
  minutos_estimados  int not null default 5,
  creado_en          timestamptz not null default now(),

  constraint pk_lecciones primary key (id),
  constraint fk_lecciones_modulo_id foreign key (modulo_id)
    references public.modulos (id) on delete cascade,
  constraint uq_lecciones_modulo_id_posicion unique (modulo_id, posicion),  -- también sirve de índice para la FK modulo_id
  constraint ck_lecciones_posicion check (posicion >= 1),
  constraint ck_lecciones_slug check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  constraint ck_lecciones_titulo check (char_length(btrim(titulo)) > 0),
  constraint ck_lecciones_url_video check (url_video is null or url_video ~* '^https?://'),
  constraint ck_lecciones_minutos_estimados check (minutos_estimados between 1 and 600)
  -- el slug único por curso se valida con el trigger trg_lecciones_slug_unico_por_curso
);
create index idx_lecciones_slug on public.lecciones (slug);

create table public.actividades (
  id                  uuid not null default gen_random_uuid(),
  leccion_id          uuid not null,
  tipo                public.tipo_actividad not null,
  titulo              text not null,
  instrucciones       text not null default '',
  configuracion       jsonb not null default '{}'::jsonb,
  puntaje_aprobacion  int not null default 60,
  posicion            int not null default 1,
  creado_en           timestamptz not null default now(),

  constraint pk_actividades primary key (id),
  constraint fk_actividades_leccion_id foreign key (leccion_id)
    references public.lecciones (id) on delete cascade,
  constraint uq_actividades_leccion_id_posicion unique (leccion_id, posicion),  -- también sirve de índice para la FK leccion_id
  constraint ck_actividades_titulo check (char_length(btrim(titulo)) > 0),
  constraint ck_actividades_configuracion check (jsonb_typeof(configuracion) = 'object'),
  constraint ck_actividades_puntaje_aprobacion check (puntaje_aprobacion between 0 and 100),
  constraint ck_actividades_posicion check (posicion >= 1),
  -- una sopa de letras debe traer su lista de palabras
  constraint ck_actividades_configuracion_sopa_letras
    check (tipo <> 'sopa_letras' or jsonb_typeof(configuracion -> 'palabras') = 'array')
);

create table public.preguntas (
  id            uuid not null default gen_random_uuid(),
  actividad_id  uuid not null,
  posicion      int not null,
  enunciado     text not null,
  explicacion   text null,
  concepto      text null,  -- etiqueta para detectar falencias por concepto
  creado_en     timestamptz not null default now(),

  constraint pk_preguntas primary key (id),
  constraint fk_preguntas_actividad_id foreign key (actividad_id)
    references public.actividades (id) on delete cascade,
  constraint uq_preguntas_actividad_id_posicion unique (actividad_id, posicion),  -- también sirve de índice para la FK actividad_id
  constraint ck_preguntas_posicion check (posicion >= 1),
  constraint ck_preguntas_enunciado check (char_length(btrim(enunciado)) > 0)
);
create index idx_preguntas_concepto on public.preguntas (concepto);

create table public.opciones_pregunta (
  id           uuid not null default gen_random_uuid(),
  pregunta_id  uuid not null,
  posicion     int not null,
  texto        text not null,
  es_correcta  boolean not null default false,  -- NO legible por anon/authenticated (ver 0003)

  constraint pk_opciones_pregunta primary key (id),
  constraint fk_opciones_pregunta_pregunta_id foreign key (pregunta_id)
    references public.preguntas (id) on delete cascade,
  constraint uq_opciones_pregunta_pregunta_id_posicion unique (pregunta_id, posicion),  -- también sirve de índice para la FK pregunta_id
  constraint ck_opciones_pregunta_posicion check (posicion >= 1),
  constraint ck_opciones_pregunta_texto check (char_length(btrim(texto)) > 0)
);

-- -----------------------------------------------------------------------------
-- Progreso del usuario
-- -----------------------------------------------------------------------------
create table public.inscripciones (
  usuario_id     uuid not null,
  curso_id       uuid not null,
  inscrito_en    timestamptz not null default now(),
  completado_en  timestamptz null,

  constraint pk_inscripciones primary key (usuario_id, curso_id),
  constraint fk_inscripciones_usuario_id foreign key (usuario_id)
    references public.perfiles (id) on delete cascade,
  constraint fk_inscripciones_curso_id foreign key (curso_id)
    references public.cursos (id) on delete cascade
);
create index idx_inscripciones_curso_id on public.inscripciones (curso_id);

create table public.progreso_lecciones (
  usuario_id     uuid not null,
  leccion_id     uuid not null,
  completado_en  timestamptz not null default now(),

  constraint pk_progreso_lecciones primary key (usuario_id, leccion_id),
  constraint fk_progreso_lecciones_usuario_id foreign key (usuario_id)
    references public.perfiles (id) on delete cascade,
  constraint fk_progreso_lecciones_leccion_id foreign key (leccion_id)
    references public.lecciones (id) on delete cascade
);
create index idx_progreso_lecciones_leccion_id on public.progreso_lecciones (leccion_id);

create table public.intentos_actividad (
  id                 uuid not null default gen_random_uuid(),
  usuario_id         uuid not null,
  actividad_id       uuid not null,
  puntaje            int not null,
  correctas          int not null default 0,
  total              int not null default 0,
  duracion_segundos  int not null default 0,
  calificacion       smallint null,
  creado_en          timestamptz not null default now(),

  constraint pk_intentos_actividad primary key (id),
  constraint fk_intentos_actividad_usuario_id foreign key (usuario_id)
    references public.perfiles (id) on delete cascade,
  constraint fk_intentos_actividad_actividad_id foreign key (actividad_id)
    references public.actividades (id) on delete cascade,
  constraint ck_intentos_actividad_puntaje check (puntaje between 0 and 100),
  constraint ck_intentos_actividad_correctas check (correctas >= 0),
  constraint ck_intentos_actividad_total check (total >= 0),
  constraint ck_intentos_actividad_conteos check (correctas <= total),
  constraint ck_intentos_actividad_duracion_segundos check (duracion_segundos between 0 and 14400),  -- máx. 4 h
  constraint ck_intentos_actividad_calificacion check (calificacion between 1 and 5)
);
create index idx_intentos_actividad_actividad_id on public.intentos_actividad (actividad_id);
create index idx_intentos_actividad_usuario_id_creado_en on public.intentos_actividad (usuario_id, creado_en desc);

create table public.respuestas_intento (
  intento_id   uuid not null,
  pregunta_id  uuid not null,
  opcion_id    uuid null,
  es_correcta  boolean not null default false,

  constraint pk_respuestas_intento primary key (intento_id, pregunta_id),
  constraint fk_respuestas_intento_intento_id foreign key (intento_id)
    references public.intentos_actividad (id) on delete cascade,
  constraint fk_respuestas_intento_pregunta_id foreign key (pregunta_id)
    references public.preguntas (id) on delete cascade,
  constraint fk_respuestas_intento_opcion_id foreign key (opcion_id)
    references public.opciones_pregunta (id) on delete set null
);
create index idx_respuestas_intento_pregunta_id on public.respuestas_intento (pregunta_id);
create index idx_respuestas_intento_opcion_id on public.respuestas_intento (opcion_id);

-- -----------------------------------------------------------------------------
-- Trigger genérico actualizado_en
-- -----------------------------------------------------------------------------
create or replace function public.fijar_actualizado_en()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.actualizado_en := now();
  return new;
end;
$$;

create trigger trg_perfiles_actualizado_en
  before update on public.perfiles
  for each row execute function public.fijar_actualizado_en();

create trigger trg_cursos_actualizado_en
  before update on public.cursos
  for each row execute function public.fijar_actualizado_en();

-- -----------------------------------------------------------------------------
-- Slug de lección único por curso
-- (la lección no guarda curso_id, así que se valida con un trigger y un
--  candado consultivo por curso para evitar carreras entre transacciones)
-- -----------------------------------------------------------------------------
create or replace function public.validar_slug_leccion_unico()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_curso_id uuid;
begin
  select m.curso_id into v_curso_id from public.modulos m where m.id = new.modulo_id;

  perform pg_advisory_xact_lock(hashtextextended('slug_leccion:' || v_curso_id::text, 0));

  if exists (
    select 1
    from public.lecciones l
    join public.modulos m on m.id = l.modulo_id
    where m.curso_id = v_curso_id
      and l.slug = new.slug
      and l.id <> new.id
  ) then
    raise exception 'Ya existe una lección con el slug "%" en este curso', new.slug
      using errcode = '23505';
  end if;

  return new;
end;
$$;

create trigger trg_lecciones_slug_unico_por_curso
  before insert or update of slug, modulo_id on public.lecciones
  for each row execute function public.validar_slug_leccion_unico();

-- Si un módulo cambia de curso, sus lecciones no pueden chocar con las del destino.
create or replace function public.validar_slugs_al_mover_modulo()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  perform pg_advisory_xact_lock(hashtextextended('slug_leccion:' || new.curso_id::text, 0));

  if exists (
    select 1
    from public.lecciones movida
    join public.lecciones otra on otra.slug = movida.slug and otra.modulo_id <> movida.modulo_id
    join public.modulos mo on mo.id = otra.modulo_id
    where movida.modulo_id = new.id
      and mo.curso_id = new.curso_id
  ) then
    raise exception 'Mover el módulo duplicaría slugs de lecciones en el curso destino'
      using errcode = '23505';
  end if;

  return new;
end;
$$;

create trigger trg_modulos_mover_conserva_slugs
  before update of curso_id on public.modulos
  for each row
  when (old.curso_id is distinct from new.curso_id)
  execute function public.validar_slugs_al_mover_modulo();

commit;
