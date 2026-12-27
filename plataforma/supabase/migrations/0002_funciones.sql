-- =============================================================================
-- 0002_funciones.sql
-- Funciones, triggers de negocio, vista de progreso y RPC (contrato ARQUITECTURA.md §6).
-- Todas las funciones security definer fijan search_path = public, pg_temp.
-- Los privilegios EXECUTE se ajustan en 0003_seguridad.sql.
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- Esquema privado: ayudantes de RLS que no deben quedar expuestos como RPC.
-- PostgREST solo publica el esquema public (PGRST_DB_SCHEMAS), así que lo que vive
-- aquí no se puede llamar por /rest/v1/rpc. Privilegios en 0003_seguridad.sql.
-- -----------------------------------------------------------------------------
create schema if not exists privado;

-- -----------------------------------------------------------------------------
-- es_docente_o_administrador(): true si el usuario actual es docente o administrador.
-- security definer para leer perfiles sin pasar por RLS (evita recursión en
-- las políticas de perfiles que la usan).
-- -----------------------------------------------------------------------------
create or replace function privado.es_docente_o_administrador()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.perfiles p
    where p.id = (select auth.uid())
      and p.rol in ('docente', 'administrador')
  );
$$;

-- -----------------------------------------------------------------------------
-- Ayudantes para las políticas de aulas (security definer para que la política
-- de aulas no consulte miembros_aula con RLS y viceversa: sin recursión).
-- -----------------------------------------------------------------------------
create or replace function privado.es_docente_del_aula(p_aula_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.aulas a
    where a.id = p_aula_id and a.docente_id = (select auth.uid())
  );
$$;

create or replace function privado.es_miembro_del_aula(p_aula_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.miembros_aula ma
    where ma.aula_id = p_aula_id and ma.usuario_id = (select auth.uid())
  );
$$;

-- -----------------------------------------------------------------------------
-- crear_perfil_nuevo_usuario: crea el perfil al registrarse un usuario en auth.users.
-- Solo acepta rol estudiante|acudiente desde los metadatos (cualquier otro → estudiante).
-- El grado solo se guarda para estudiantes y solo si es 10 u 11.
-- -----------------------------------------------------------------------------
create or replace function public.crear_perfil_nuevo_usuario()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_metadatos       jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_rol             public.rol_usuario;
  v_grado           smallint;
  v_nombre_completo text;
begin
  v_rol := case
             when v_metadatos ->> 'rol' in ('estudiante', 'acudiente') then (v_metadatos ->> 'rol')::public.rol_usuario
             else 'estudiante'::public.rol_usuario
           end;

  v_grado := case
               when v_rol = 'estudiante' and btrim(v_metadatos ->> 'grado') in ('10', '11')
                 then btrim(v_metadatos ->> 'grado')::smallint
               else null
             end;

  v_nombre_completo := left(coalesce(
                         nullif(btrim(v_metadatos ->> 'nombre_completo'), ''),
                         nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
                         'Usuario'
                       ), 120);

  insert into public.perfiles (id, nombre_completo, rol, grado)
  values (new.id, v_nombre_completo, v_rol, v_grado)
  on conflict (id) do nothing;

  return new;
end;
$$;

create trigger trg_auth_usuario_creado
  after insert on auth.users
  for each row execute function public.crear_perfil_nuevo_usuario();

-- -----------------------------------------------------------------------------
-- Protección del rol: un usuario autenticado no puede cambiar rol (ni el suyo
-- ni el de otros). Defensa en profundidad: además authenticated no tiene
-- privilegio UPDATE sobre la columna rol (ver 0003).
-- -----------------------------------------------------------------------------
create or replace function public.impedir_cambio_rol()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if new.rol is distinct from old.rol
     and current_user in ('authenticated', 'anon') then
    raise exception 'No puedes cambiar el rol de un perfil' using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger trg_perfiles_impedir_cambio_rol
  before update of rol on public.perfiles
  for each row execute function public.impedir_cambio_rol();

-- -----------------------------------------------------------------------------
-- Al completar una lección: inscribe al usuario en el curso si aún no lo estaba
-- y marca inscripciones.completado_en cuando ya completó todas las lecciones.
-- -----------------------------------------------------------------------------
create or replace function public.procesar_leccion_completada()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_curso_id    uuid;
  v_total       int;
  v_completadas int;
begin
  select m.curso_id into v_curso_id
  from public.lecciones l
  join public.modulos m on m.id = l.modulo_id
  where l.id = new.leccion_id;

  if v_curso_id is null then
    return new;
  end if;

  insert into public.inscripciones (usuario_id, curso_id)
  values (new.usuario_id, v_curso_id)
  on conflict (usuario_id, curso_id) do nothing;

  select count(*)::int, count(pl.leccion_id)::int
    into v_total, v_completadas
  from public.modulos m
  join public.lecciones l on l.modulo_id = m.id
  left join public.progreso_lecciones pl on pl.leccion_id = l.id and pl.usuario_id = new.usuario_id
  where m.curso_id = v_curso_id;

  if v_total > 0 and v_completadas >= v_total then
    update public.inscripciones
       set completado_en = now()
     where usuario_id = new.usuario_id
       and curso_id = v_curso_id
       and completado_en is null;
  end if;

  return new;
end;
$$;

create trigger trg_progreso_lecciones_completada
  after insert on public.progreso_lecciones
  for each row execute function public.procesar_leccion_completada();

-- -----------------------------------------------------------------------------
-- Vista mi_progreso_cursos: progreso del usuario actual en sus cursos inscritos.
-- security_invoker: respeta RLS y privilegios de quien consulta.
-- porcentaje en 0..100 (entero).
-- -----------------------------------------------------------------------------
create or replace view public.mi_progreso_cursos
with (security_invoker = true)
as
select
  i.curso_id,
  x.lecciones_completadas,
  x.total_lecciones,
  case when x.total_lecciones = 0 then 0::numeric
       else round(100.0 * x.lecciones_completadas / x.total_lecciones)
  end as porcentaje,
  c.slug   as curso_slug,
  c.titulo as curso_titulo
from public.inscripciones i
join public.cursos c on c.id = i.curso_id
cross join lateral (
  select count(l.id)::int          as total_lecciones,
         count(pl.leccion_id)::int as lecciones_completadas
  from public.modulos m
  join public.lecciones l on l.modulo_id = m.id
  left join public.progreso_lecciones pl on pl.leccion_id = l.id and pl.usuario_id = i.usuario_id
  where m.curso_id = i.curso_id
) x
where i.usuario_id = (select auth.uid());

comment on view public.mi_progreso_cursos is
  'Progreso del usuario actual por curso inscrito (porcentaje 0..100).';

-- -----------------------------------------------------------------------------
-- normalizar_palabra: normaliza palabras de la sopa de letras (sin espacios, guiones
-- ni tildes; en mayúsculas). Independiente del locale de la BD.
-- -----------------------------------------------------------------------------
create or replace function public.normalizar_palabra(p_palabra text)
returns text
language sql
immutable
parallel safe
set search_path = public, pg_temp
as $$
  select upper(translate(
    regexp_replace(coalesce(p_palabra, ''), '[[:space:]_-]+', '', 'g'),
    'áéíóúüñàèìòùäëïöÁÉÍÓÚÜÑÀÈÌÒÙÄËÏÖ',
    'aeiouunaeiouaeioAEIOUUNAEIOUAEIO'
  ));
$$;

-- -----------------------------------------------------------------------------
-- enviar_intento_actividad: califica en la BD, guarda el intento y sus respuestas.
-- p_respuestas = {"respuestas":[{"pregunta_id":"…","opcion_id":"…"}], "palabras_encontradas":["…"]}
-- Devuelve {"intento_id","puntaje","correctas","total","aprobado",
--           "retroalimentacion":[{"pregunta_id","correcta","opcion_correcta_id","explicacion"}]}
-- Errores: 42501 sin sesión · P0002 actividad inexistente/no publicada · 22023 datos inválidos.
-- -----------------------------------------------------------------------------
create or replace function public.enviar_intento_actividad(
  p_actividad_id      uuid,
  p_respuestas        jsonb,
  p_duracion_segundos int
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
declare
  v_usuario_id           uuid := auth.uid();
  v_tipo                 public.tipo_actividad;
  v_configuracion        jsonb;
  v_puntaje_aprobacion   int;
  v_respuestas           jsonb;
  v_encontradas          jsonb;
  v_intento_id           uuid;
  v_total                int := 0;
  v_correctas            int := 0;
  v_puntaje              int := 0;
  v_retroalimentacion    jsonb := '[]'::jsonb;
  v_palabras             text[];
  v_palabras_encontradas text[];
  v_pregunta             record;
  v_opcion_id            uuid;
  v_opcion_correcta      boolean;
  v_opcion_correcta_id   uuid;
begin
  -- 1. Autenticación
  if v_usuario_id is null then
    raise exception 'Debes iniciar sesión para enviar un intento' using errcode = '42501';
  end if;
  if not exists (select 1 from public.perfiles where id = v_usuario_id) then
    raise exception 'No existe un perfil para el usuario actual' using errcode = '42501';
  end if;

  -- 2. Validación de entrada
  if p_actividad_id is null then
    raise exception 'Falta el identificador de la actividad' using errcode = '22023';
  end if;
  if p_duracion_segundos is null or p_duracion_segundos < 0 or p_duracion_segundos > 14400 then
    raise exception 'La duración debe estar entre 0 y 14400 segundos' using errcode = '22023';
  end if;
  if p_respuestas is not null and jsonb_typeof(p_respuestas) <> 'object' then
    raise exception 'p_respuestas debe ser un objeto JSON' using errcode = '22023';
  end if;

  v_respuestas  := coalesce(p_respuestas -> 'respuestas', '[]'::jsonb);
  v_encontradas := coalesce(p_respuestas -> 'palabras_encontradas', '[]'::jsonb);
  if jsonb_typeof(v_respuestas) <> 'array' then
    raise exception '"respuestas" debe ser un arreglo' using errcode = '22023';
  end if;
  if jsonb_typeof(v_encontradas) <> 'array' then
    raise exception '"palabras_encontradas" debe ser un arreglo' using errcode = '22023';
  end if;

  -- 3. La actividad debe existir y pertenecer a un curso publicado
  select a.tipo, a.configuracion, a.puntaje_aprobacion
    into v_tipo, v_configuracion, v_puntaje_aprobacion
  from public.actividades a
  join public.lecciones l on l.id = a.leccion_id
  join public.modulos m on m.id = l.modulo_id
  join public.cursos c on c.id = m.curso_id
  where a.id = p_actividad_id
    and c.publicado;

  if not found then
    raise exception 'La actividad no existe o no está publicada' using errcode = 'P0002';
  end if;

  -- 4. Se crea el intento (los conteos se actualizan al final)
  insert into public.intentos_actividad (usuario_id, actividad_id, puntaje, correctas, total, duracion_segundos)
  values (v_usuario_id, p_actividad_id, 0, 0, 0, p_duracion_segundos)
  returning id into v_intento_id;

  if v_tipo in ('cuestionario', 'verdadero_falso') then
    -- 5a. Calificación pregunta por pregunta (sin respuesta = incorrecta)
    for v_pregunta in
      select pr.id, pr.explicacion
      from public.preguntas pr
      where pr.actividad_id = p_actividad_id
      order by pr.posicion
    loop
      v_total := v_total + 1;

      -- primera respuesta enviada para esta pregunta cuya opción le pertenezca
      select o.id, o.es_correcta
        into v_opcion_id, v_opcion_correcta
      from jsonb_array_elements(v_respuestas) with ordinality as r(elemento, orden)
      join public.opciones_pregunta o
        on o.pregunta_id = v_pregunta.id
       and o.id::text = lower(btrim(r.elemento ->> 'opcion_id'))
      where lower(btrim(r.elemento ->> 'pregunta_id')) = v_pregunta.id::text
      order by r.orden
      limit 1;

      if not found then
        v_opcion_id := null;
        v_opcion_correcta := false;
      end if;

      select o.id into v_opcion_correcta_id
      from public.opciones_pregunta o
      where o.pregunta_id = v_pregunta.id and o.es_correcta
      order by o.posicion
      limit 1;

      insert into public.respuestas_intento (intento_id, pregunta_id, opcion_id, es_correcta)
      values (v_intento_id, v_pregunta.id, v_opcion_id, coalesce(v_opcion_correcta, false));

      if coalesce(v_opcion_correcta, false) then
        v_correctas := v_correctas + 1;
      end if;

      v_retroalimentacion := v_retroalimentacion || jsonb_build_array(jsonb_build_object(
        'pregunta_id',        v_pregunta.id,
        'correcta',           coalesce(v_opcion_correcta, false),
        'opcion_correcta_id', v_opcion_correcta_id,
        'explicacion',        v_pregunta.explicacion
      ));
    end loop;

  elsif v_tipo = 'sopa_letras' then
    -- 5b. Sopa de letras: palabras válidas encontradas ÷ total de configuracion.palabras
    select coalesce(array_agg(distinct palabra), '{}')
      into v_palabras
    from (
      select public.normalizar_palabra(t) as palabra
      from jsonb_array_elements_text(
        case when jsonb_typeof(v_configuracion -> 'palabras') = 'array' then v_configuracion -> 'palabras' else '[]'::jsonb end
      ) as t
    ) s
    where palabra <> '';

    select coalesce(array_agg(distinct palabra), '{}')
      into v_palabras_encontradas
    from (
      select public.normalizar_palabra(e #>> '{}') as palabra
      from jsonb_array_elements(v_encontradas) as e
      where jsonb_typeof(e) = 'string'
    ) s
    where palabra <> '';

    v_total     := cardinality(v_palabras);
    v_correctas := (select count(*)::int from unnest(v_palabras) palabra where palabra = any (v_palabras_encontradas));
  end if;

  v_puntaje := case when v_total = 0 then 0 else round(100.0 * v_correctas / v_total)::int end;

  update public.intentos_actividad
     set puntaje = v_puntaje, correctas = v_correctas, total = v_total
   where id = v_intento_id;

  return jsonb_build_object(
    'intento_id',        v_intento_id,
    'puntaje',           v_puntaje,
    'correctas',         v_correctas,
    'total',             v_total,
    'aprobado',          v_puntaje >= v_puntaje_aprobacion,
    'retroalimentacion', v_retroalimentacion
  );
end;
$$;

-- -----------------------------------------------------------------------------
-- calificar_intento: el dueño califica su intento de 1 a 5 estrellas.
-- -----------------------------------------------------------------------------
create or replace function public.calificar_intento(p_intento_id uuid, p_calificacion int)
returns void
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
declare
  v_usuario_id uuid := auth.uid();
begin
  if v_usuario_id is null then
    raise exception 'Debes iniciar sesión para calificar' using errcode = '42501';
  end if;
  if p_calificacion is null or p_calificacion < 1 or p_calificacion > 5 then
    raise exception 'La calificación debe estar entre 1 y 5' using errcode = '22023';
  end if;

  update public.intentos_actividad
     set calificacion = p_calificacion::smallint
   where id = p_intento_id
     and usuario_id = v_usuario_id;

  if not found then
    raise exception 'Intento no encontrado' using errcode = 'P0002';
  end if;
end;
$$;

-- -----------------------------------------------------------------------------
-- Tablero docente (solo docentes o administradores; si no, error 42501).
-- Las métricas consideran solo a estudiantes y acudientes.
-- -----------------------------------------------------------------------------
create or replace function public.tablero_resumen()
returns table (
  estudiantes        int,
  acudientes         int,
  activos_ultimos_7d int,
  progreso_promedio  numeric,
  puntaje_promedio   numeric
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
  with aprendices as (
    select p.id, p.rol from public.perfiles p where p.rol in ('estudiante', 'acudiente')
  ),
  totales_curso as (
    select m.curso_id, count(l.id)::int as total
    from public.modulos m join public.lecciones l on l.modulo_id = m.id
    group by m.curso_id
  ),
  progreso_inscripciones as (
    select i.usuario_id,
           coalesce(tc.total, 0) as total,
           (select count(*)::int
              from public.progreso_lecciones pl
              join public.lecciones l on l.id = pl.leccion_id
              join public.modulos m on m.id = l.modulo_id
             where pl.usuario_id = i.usuario_id and m.curso_id = i.curso_id) as completadas
    from public.inscripciones i
    join aprendices ap on ap.id = i.usuario_id
    left join totales_curso tc on tc.curso_id = i.curso_id
  ),
  activos as (
    select ia.usuario_id from public.intentos_actividad ia where ia.creado_en >= now() - interval '7 days'
    union
    select pl.usuario_id from public.progreso_lecciones pl where pl.completado_en >= now() - interval '7 days'
  )
  select
    (select count(*)::int from aprendices where rol = 'estudiante'),
    (select count(*)::int from aprendices where rol = 'acudiente'),
    (select count(*)::int from activos ac join aprendices ap on ap.id = ac.usuario_id),
    coalesce((select round(avg(case when pi.total > 0 then 100.0 * pi.completadas / pi.total else 0 end), 1)
                from progreso_inscripciones pi), 0),
    coalesce((select round(avg(ia.puntaje), 1)
                from public.intentos_actividad ia join aprendices ap on ap.id = ia.usuario_id), 0);
end;
$$;

create or replace function public.tablero_estadisticas_actividades()
returns table (
  actividad_id          uuid,
  titulo                text,
  curso_titulo          text,
  tipo                  public.tipo_actividad,
  intentos              int,
  puntaje_promedio      numeric,
  calificacion_promedio numeric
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
  select
    a.id,
    a.titulo,
    c.titulo,
    a.tipo,
    count(ia.id)::int,
    coalesce(round(avg(ia.puntaje), 1), 0),
    round(avg(ia.calificacion), 1)
  from public.actividades a
  join public.lecciones l on l.id = a.leccion_id
  join public.modulos m on m.id = l.modulo_id
  join public.cursos c on c.id = m.curso_id
  left join (
    select x.* from public.intentos_actividad x
    join public.perfiles p on p.id = x.usuario_id and p.rol in ('estudiante', 'acudiente')
  ) ia on ia.actividad_id = a.id
  group by a.id, a.titulo, c.titulo, a.tipo, c.posicion, c.slug, m.posicion, l.posicion, a.posicion
  order by c.posicion, c.slug, m.posicion, l.posicion, a.posicion;
end;
$$;

create or replace function public.tablero_estadisticas_conceptos()
returns table (
  concepto   text,
  respuestas int,
  tasa_error numeric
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
  select
    pr.concepto,
    count(*)::int,
    round(1 - avg(case when ri.es_correcta then 1.0 else 0.0 end), 3)
  from public.respuestas_intento ri
  join public.intentos_actividad ia on ia.id = ri.intento_id
  join public.perfiles p on p.id = ia.usuario_id and p.rol in ('estudiante', 'acudiente')
  join public.preguntas pr on pr.id = ri.pregunta_id
  where pr.concepto is not null and pr.concepto <> ''
  group by pr.concepto
  order by 3 desc, 2 desc, 1;
end;
$$;

create or replace function public.tablero_progreso_estudiantes()
returns table (
  usuario_id            uuid,
  nombre_completo       text,
  rol                   public.rol_usuario,
  grado                 smallint,
  lecciones_completadas int,
  total_lecciones       int,
  porcentaje            numeric,
  ultima_actividad_en   timestamptz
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
    )
  from public.perfiles p
  left join por_usuario pu on pu.usuario_id = p.id
  where p.rol in ('estudiante', 'acudiente')
  order by p.nombre_completo, p.id;
end;
$$;

commit;
