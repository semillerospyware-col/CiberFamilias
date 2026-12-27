-- =============================================================================
-- 0004_datos_perfil.sql — Datos editables del perfil según el rol.
--   docente / administrador: cargo y especialidad.
--   estudiante:              meta_futura (qué quiere ser en el futuro).
-- Es aditiva y se puede repetir: también sirve para actualizar una base ya creada sin borrarla
--   docker compose exec -T db psql -U postgres -d postgres -v ON_ERROR_STOP=1 < supabase/migrations/0004_datos_perfil.sql
-- =============================================================================
begin;

alter table public.perfiles
  add column if not exists cargo        text null,
  add column if not exists especialidad text null,
  add column if not exists meta_futura  text null;

alter table public.perfiles
  drop constraint if exists ck_perfiles_cargo,
  drop constraint if exists ck_perfiles_especialidad,
  drop constraint if exists ck_perfiles_meta_futura,
  add constraint ck_perfiles_cargo        check (char_length(btrim(cargo)) between 1 and 80),
  add constraint ck_perfiles_especialidad check (char_length(btrim(especialidad)) between 1 and 80),
  add constraint ck_perfiles_meta_futura  check (char_length(btrim(meta_futura)) between 1 and 120);

comment on column public.perfiles.cargo        is 'Cargo en la institución (docentes y administradores).';
comment on column public.perfiles.especialidad is 'Área o especialidad que enseña (docentes y administradores).';
comment on column public.perfiles.meta_futura  is 'Qué quiere ser en el futuro (estudiantes). Lo ve el personal docente.';

-- Privilegios por columna: rol e id siguen sin poder editarse. Qué campos aplican a cada rol
-- lo decide el servicio de perfil; la fila la limita la política perfiles_actualizar_propio.
grant update (cargo, especialidad, meta_futura) on public.perfiles to authenticated;

-- -----------------------------------------------------------------------------
-- tablero_progreso_estudiantes: añade meta_futura. Cambiar las columnas que devuelve
-- obliga a borrar y crear la función, y por tanto a repetir sus permisos.
-- -----------------------------------------------------------------------------
drop function if exists public.tablero_progreso_estudiantes();

create function public.tablero_progreso_estudiantes()
returns table (
  usuario_id            uuid,
  nombre_completo       text,
  rol                   public.rol_usuario,
  grado                 smallint,
  lecciones_completadas int,
  total_lecciones       int,
  porcentaje            numeric,
  ultima_actividad_en   timestamptz,
  meta_futura           text
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
#variable_conflict use_column
begin
  if not privado.es_docente_o_administrador() then
    raise exception 'Solo docentes o administradores pueden ver el tablero' using errcode = '42501';
  end if;

  return query
  with totales_curso as (
    select m.curso_id, count(l.id)::int as total
    from public.modulos m join public.lecciones l on l.modulo_id = m.id
    group by m.curso_id
  ),
  por_usuario as (
    select i.usuario_id,
           sum(coalesce(tc.total, 0))::int as total,
           sum((select count(*)
                  from public.progreso_lecciones pl
                  join public.lecciones l on l.id = pl.leccion_id
                  join public.modulos m on m.id = l.modulo_id
                 where pl.usuario_id = i.usuario_id and m.curso_id = i.curso_id))::int as completadas
    from public.inscripciones i
    left join totales_curso tc on tc.curso_id = i.curso_id
    group by i.usuario_id
  )
  select
    p.id,
    p.nombre_completo,
    p.rol,
    p.grado,
    coalesce(pu.completadas, 0),
    coalesce(pu.total, 0),
    case when coalesce(pu.total, 0) = 0 then 0::numeric else round(100.0 * pu.completadas / pu.total) end,
    greatest(
      (select max(ia.creado_en) from public.intentos_actividad ia where ia.usuario_id = p.id),
      (select max(pl.completado_en) from public.progreso_lecciones pl where pl.usuario_id = p.id)
    ),
    p.meta_futura
  from public.perfiles p
  left join por_usuario pu on pu.usuario_id = p.id
  where p.rol in ('estudiante', 'acudiente')
  order by p.nombre_completo, p.id;
end;
$$;

revoke execute on function public.tablero_progreso_estudiantes() from public, anon, authenticated;
grant execute on function public.tablero_progreso_estudiantes() to authenticated, service_role;

commit;

-- PostgREST guarda el esquema en memoria: pedirle que lo recargue.
notify pgrst, 'reload schema';
