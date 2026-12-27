-- =============================================================================
-- 01_rls_rpc.sql — Pruebas de trigger, RLS, privilegios por columna y RPC.
-- Ejecutar con psql sobre una BD migrada y con seed, con los servicios db y auth arriba
-- (GoTrue reemplaza auth.uid() por la versión que lee request.jwt.claims):
--   docker compose exec -T db psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 < supabase/tests/01_rls_rpc.sql
-- También funciona con -U postgres (omite la prueba de registro como supabase_auth_admin).
-- Todo corre en una transacción que termina en ROLLBACK: no deja datos.
-- Cada prueba imprime "OK: ..." o aborta con "FALLO: ...".
-- =============================================================================
\set QUIET on
\pset tuples_only on
\pset format unaligned

begin;

-- Línea base: la BD puede traer ya usuarios (p. ej. los demo de seed-users).
select set_config('test.base_estudiantes', (select count(*) from public.perfiles where rol = 'estudiante')::text, false),
       set_config('test.base_acudientes', (select count(*) from public.perfiles where rol = 'acudiente')::text, false),
       set_config('test.base_perfiles', (select count(*) from public.perfiles)::text, false);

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
-- 1. Trigger crear_perfil_nuevo_usuario
-- -----------------------------------------------------------------------------
insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at) values
  (:'est1', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'est1@prueba.local',
   '{"nombre_completo":"Ana Estudiante","rol":"estudiante","grado":"11"}', now(), now()),
  (:'est2', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'est2@prueba.local',
   '{"nombre_completo":"Beto Estudiante","rol":"estudiante","grado":10}', now(), now()),
  (:'doc',  '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'docente@prueba.local',
   '{"nombre_completo":"Carla Docente","rol":"docente"}', now(), now()),
  (:'pad',  '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'padre@prueba.local',
   '{"nombre_completo":"Diego Padre","rol":"acudiente","grado":"11"}', now(), now()),
  (:'rar',  '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'sin.nombre@prueba.local',
   '{"rol":"administrador","grado":"9"}', now(), now());

do $$
declare r record;
begin
  select * into r from public.perfiles where id = current_setting('test.est1')::uuid;
  if r is null or r.nombre_completo <> 'Ana Estudiante' or r.rol <> 'estudiante' or r.grado <> 11 then
    raise exception 'FALLO: perfil de est1 incorrecto: %', r;
  end if;
  select * into r from public.perfiles where id = current_setting('test.est2')::uuid;
  if r.grado <> 10 then raise exception 'FALLO: grado numérico en metadatos no se guardó: %', r; end if;
  select * into r from public.perfiles where id = current_setting('test.doc')::uuid;
  if r.rol <> 'estudiante' then raise exception 'FALLO: rol docente desde metadatos debió quedar estudiante: %', r; end if;
  select * into r from public.perfiles where id = current_setting('test.pad')::uuid;
  if r.rol <> 'acudiente' or r.grado is not null then raise exception 'FALLO: perfil de padre incorrecto: %', r; end if;
  select * into r from public.perfiles where id = current_setting('test.rar')::uuid;
  if r.rol <> 'estudiante' or r.grado is not null or r.nombre_completo <> 'sin.nombre' then
    raise exception 'FALLO: perfil con metadatos raros incorrecto: %', r;
  end if;
  raise notice 'OK: crear_perfil_nuevo_usuario crea perfiles (rol solo estudiante|acudiente, grado validado, nombre por defecto)';
end $$;

-- El script de infra promueve al docente con service_role
set local role service_role;
update public.perfiles set rol = 'docente' where id = :'doc';
reset role;
do $$ begin
  if (select rol from public.perfiles where id = current_setting('test.doc')::uuid) <> 'docente' then
    raise exception 'FALLO: service_role no pudo cambiar el rol';
  end if;
  raise notice 'OK: service_role puede asignar el rol docente';
end $$;

-- Datos de referencia (como postgres): actividades e ids de opciones correctas/incorrectas
select a.id as cuestionario_id from public.actividades a where a.titulo = 'Cazador de phishing' \gset
select a.id as sopa_id from public.actividades a where a.titulo = 'Sopa de letras: huella digital' \gset
select a.id as vf_id from public.actividades a where a.titulo = 'Verdadero o falso: biometría' \gset
select p.id as p1, (select o.id from public.opciones_pregunta o where o.pregunta_id = p.id and o.es_correcta) as p1_ok
  from public.preguntas p where p.actividad_id = :'cuestionario_id' and p.posicion = 1 \gset
select p.id as p2, (select o.id from public.opciones_pregunta o where o.pregunta_id = p.id and not o.es_correcta limit 1) as p2_mal
  from public.preguntas p where p.actividad_id = :'cuestionario_id' and p.posicion = 2 \gset
select p.id as p4, (select o.id from public.opciones_pregunta o where o.pregunta_id = p.id and o.es_correcta) as p4_ok
  from public.preguntas p where p.actividad_id = :'cuestionario_id' and p.posicion = 4 \gset
select o.id as p3_cualquier_opcion from public.opciones_pregunta o
  join public.preguntas pp on pp.id = o.pregunta_id where pp.actividad_id = :'cuestionario_id' and pp.posicion = 3 limit 1 \gset

select set_config('test.cuestionario_id', :'cuestionario_id', false), set_config('test.sopa_id', :'sopa_id', false),
       set_config('test.vf_id', :'vf_id', false);

-- -----------------------------------------------------------------------------
-- 2. anon: lee contenido publicado, pero no es_correcta
-- -----------------------------------------------------------------------------
set local role anon;
select set_config('request.jwt.claims', '{"role":"anon"}', true);
do $$ begin
  if (select count(*) from public.cursos) <> 2 then raise exception 'FALLO: anon no ve los 2 cursos'; end if;
  if (select count(*) from public.lecciones) = 0 then raise exception 'FALLO: anon no ve lecciones'; end if;
  perform id, pregunta_id, posicion, texto from public.opciones_pregunta limit 1;
  if not found then raise exception 'FALLO: anon no ve columnas permitidas de opciones_pregunta'; end if;
  raise notice 'OK: anon lee contenido publicado';
end $$;
do $$ begin
  perform es_correcta from public.opciones_pregunta limit 1;
  raise exception 'FALLO: anon pudo leer es_correcta';
exception when insufficient_privilege then raise notice 'OK: anon no puede leer opciones_pregunta.es_correcta';
end $$;
do $$ begin
  perform public.enviar_intento_actividad(current_setting('test.cuestionario_id')::uuid, '{}'::jsonb, 10);
  raise exception 'FALLO: anon pudo enviar un intento';
exception when insufficient_privilege then raise notice 'OK: anon no puede ejecutar enviar_intento_actividad';
end $$;
do $$ begin
  perform 1 from public.perfiles limit 1;
  raise exception 'FALLO: anon pudo leer perfiles';
exception when insufficient_privilege then raise notice 'OK: anon no puede leer perfiles';
end $$;
do $$ begin
  perform privado.es_docente_o_administrador();
  raise exception 'FALLO: anon pudo ejecutar privado.es_docente_o_administrador()';
exception when insufficient_privilege then raise notice 'OK: anon no puede usar los ayudantes de privado';
end $$;
reset role;

-- -----------------------------------------------------------------------------
-- 3. Estudiante 1 autenticado
-- -----------------------------------------------------------------------------
select set_config('request.jwt.claims', json_build_object('sub', :'est1', 'role', 'authenticated')::text, true);
set local role authenticated;

do $$ begin
  if (select count(*) from public.cursos) <> 2 then raise exception 'FALLO: estudiante no ve cursos'; end if;
  raise notice 'OK: estudiante lee cursos';
end $$;
do $$ begin
  perform es_correcta from public.opciones_pregunta limit 1;
  raise exception 'FALLO: estudiante pudo leer es_correcta';
exception when insufficient_privilege then raise notice 'OK: estudiante no puede leer es_correcta';
end $$;
do $$ begin
  perform * from public.opciones_pregunta limit 1;
  raise exception 'FALLO: select * sobre opciones_pregunta no debería funcionar';
exception when insufficient_privilege then raise notice 'OK: select * sobre opciones_pregunta es rechazado (hay que listar columnas)';
end $$;

-- 3a. Cuestionario: P1 correcta, P2 incorrecta, P3 opción de otra pregunta (inválida), P4 correcta (UUID en mayúsculas)
select public.enviar_intento_actividad(
  :'cuestionario_id',
  json_build_object('respuestas', json_build_array(
    json_build_object('pregunta_id', :'p1', 'opcion_id', :'p1_ok'),
    json_build_object('pregunta_id', :'p2', 'opcion_id', :'p2_mal'),
    json_build_object('pregunta_id', :'p2', 'opcion_id', :'p1_ok'),
    json_build_object('pregunta_id', upper(:'p4'), 'opcion_id', upper(:'p4_ok')),
    'basura'
  ))::jsonb,
  95) as resultado_cuestionario \gset
select set_config('test.resultado_cuestionario', :'resultado_cuestionario', false);
do $$
declare r jsonb := current_setting('test.resultado_cuestionario')::jsonb;
begin
  if (r->>'puntaje')::int <> 50 or (r->>'correctas')::int <> 2 or (r->>'total')::int <> 4
     or (r->>'aprobado')::boolean is distinct from false
     or jsonb_array_length(r->'retroalimentacion') <> 4
     or r->>'intento_id' is null then
    raise exception 'FALLO: resultado del cuestionario inesperado: %', r;
  end if;
  if exists (select 1 from jsonb_array_elements(r->'retroalimentacion') f
             where not (f ? 'pregunta_id' and f ? 'correcta' and f ? 'opcion_correcta_id' and f ? 'explicacion')
                or f->>'opcion_correcta_id' is null or f->>'explicacion' is null) then
    raise exception 'FALLO: retroalimentacion con formato incorrecto: %', r->'retroalimentacion';
  end if;
  if (r->'retroalimentacion'->0->>'correcta')::boolean is not true or (r->'retroalimentacion'->2->>'correcta')::boolean is not false then
    raise exception 'FALLO: corrección por pregunta incorrecta: %', r->'retroalimentacion';
  end if;
  if (select count(*) from public.respuestas_intento where intento_id = (r->>'intento_id')::uuid) <> 4 then
    raise exception 'FALLO: no se guardaron las 4 respuestas';
  end if;
  raise notice 'OK: cuestionario calificado en BD (50 %%, 2/4, sin responder = incorrecta): %', r;
end $$;
select set_config('test.intento_est1', (:'resultado_cuestionario'::jsonb)->>'intento_id', false);

-- 3b. Sopa de letras: 3 válidas de 7 (normaliza mayúsculas/acentos/espacios, ignora repetidas e inexistentes)
do $$
declare r jsonb;
begin
  r := public.enviar_intento_actividad(current_setting('test.sopa_id')::uuid,
        '{"palabras_encontradas":["huella"," Perfil ","ubicación","NOEXISTE","HUELLA", 7]}'::jsonb, 120);
  if (r->>'puntaje')::int <> 43 or (r->>'correctas')::int <> 3 or (r->>'total')::int <> 7
     or (r->>'aprobado')::boolean or r->'retroalimentacion' <> '[]'::jsonb then
    raise exception 'FALLO: sopa de letras parcial inesperada: %', r;
  end if;
  r := public.enviar_intento_actividad(current_setting('test.sopa_id')::uuid,
        '{"palabras_encontradas":["HUELLA","PERFIL","COOKIES","PRIVACIDAD","ETIQUETA","UBICACION","HISTORIAL"]}'::jsonb, 60);
  if (r->>'puntaje')::int <> 100 or not (r->>'aprobado')::boolean then
    raise exception 'FALLO: sopa de letras completa inesperada: %', r;
  end if;
  raise notice 'OK: sopa_letras calificada (3/7 = 43, 7/7 = 100 aprobado)';
end $$;

-- 3c. Verdadero/falso sin respuestas: 0 %, todas incorrectas
do $$
declare r jsonb;
begin
  r := public.enviar_intento_actividad(current_setting('test.vf_id')::uuid, '{"respuestas":[]}'::jsonb, 5);
  if (r->>'puntaje')::int <> 0 or (r->>'total')::int <> 3 or jsonb_array_length(r->'retroalimentacion') <> 3 then
    raise exception 'FALLO: verdadero_falso vacío inesperado: %', r;
  end if;
  raise notice 'OK: verdadero_falso sin respuestas = 0 %%';
end $$;

-- 3d. Errores de validación
do $$ begin
  perform public.enviar_intento_actividad(current_setting('test.cuestionario_id')::uuid, '{}'::jsonb, 99999);
  raise exception 'FALLO: duración fuera de rango aceptada';
exception when sqlstate '22023' then raise notice 'OK: duración fuera de 0..14400 → 22023';
end $$;
do $$ begin
  perform public.enviar_intento_actividad(current_setting('test.cuestionario_id')::uuid, '{"respuestas":{}}'::jsonb, 10);
  raise exception 'FALLO: respuestas no-arreglo aceptado';
exception when sqlstate '22023' then raise notice 'OK: respuestas inválido → 22023';
end $$;
do $$ begin
  perform public.enviar_intento_actividad(gen_random_uuid(), '{}'::jsonb, 10);
  raise exception 'FALLO: actividad inexistente aceptada';
exception when sqlstate 'P0002' then raise notice 'OK: actividad inexistente → P0002';
end $$;

-- 3e. No puede insertar intentos directamente (solo vía RPC)
do $$ begin
  insert into public.intentos_actividad (usuario_id, actividad_id, puntaje)
  values (current_setting('test.est1')::uuid, current_setting('test.cuestionario_id')::uuid, 100);
  raise exception 'FALLO: insertó un intento directamente';
exception when insufficient_privilege then raise notice 'OK: no se pueden fabricar intentos sin la RPC';
end $$;

-- 3f. calificar_intento
do $$ begin
  perform public.calificar_intento(current_setting('test.intento_est1')::uuid, 4);
  if (select calificacion from public.intentos_actividad where id = current_setting('test.intento_est1')::uuid) <> 4 then
    raise exception 'FALLO: calificacion no guardada';
  end if;
  raise notice 'OK: calificar_intento guarda la calificación del dueño';
end $$;
do $$ begin
  perform public.calificar_intento(current_setting('test.intento_est1')::uuid, 6);
  raise exception 'FALLO: calificacion 6 aceptada';
exception when sqlstate '22023' then raise notice 'OK: calificacion fuera de 1..5 → 22023';
end $$;

-- 3g. Perfil: puede cambiar su nombre, no su rol ni el perfil de otros
do $$ begin
  update public.perfiles set rol = 'docente' where id = current_setting('test.est1')::uuid;
  raise exception 'FALLO: el estudiante cambió su rol';
exception when insufficient_privilege then raise notice 'OK: el estudiante no puede cambiar su rol';
end $$;
do $$
declare n int;
begin
  update public.perfiles set nombre_completo = 'Ana E.' where id = current_setting('test.est1')::uuid;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'FALLO: no pudo actualizar su nombre'; end if;
  update public.perfiles set nombre_completo = 'Hackeado' where id = current_setting('test.est2')::uuid;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FALLO: actualizó el perfil de otro usuario'; end if;
  if (select count(*) from public.perfiles) <> 1 then raise exception 'FALLO: el estudiante ve perfiles ajenos'; end if;
  raise notice 'OK: el estudiante solo ve y edita su propio perfil (nombre/grado)';
end $$;

-- 3g-bis. Datos del perfil: guarda su meta, con límite de longitud y sin tocar la de otros
do $$
declare n int;
begin
  update public.perfiles set grado = 10, meta_futura = 'Ingeniera de sistemas' where id = current_setting('test.est1')::uuid;
  get diagnostics n = row_count;
  if n <> 1 or (select meta_futura from public.perfiles where id = current_setting('test.est1')::uuid) <> 'Ingeniera de sistemas' then
    raise exception 'FALLO: el estudiante no pudo guardar su meta';
  end if;
  update public.perfiles set meta_futura = 'Hackeado' where id = current_setting('test.est2')::uuid;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FALLO: cambió la meta de otro estudiante'; end if;
  begin
    update public.perfiles set meta_futura = repeat('x', 121) where id = current_setting('test.est1')::uuid;
    raise exception 'FALLO: aceptó una meta de más de 120 caracteres';
  exception when check_violation then null;
  end;
  begin
    update public.perfiles set meta_futura = '   ' where id = current_setting('test.est1')::uuid;
    raise exception 'FALLO: aceptó una meta en blanco';
  exception when check_violation then null;
  end;
  raise notice 'OK: el estudiante guarda grado y meta_futura solo en su perfil (1..120 caracteres)';
end $$;

-- 3h. Inscripción, progreso y finalización del curso
do $$
declare v_curso uuid; n int; v_total int;
begin
  select id into v_curso from public.cursos where slug = 'ruta-estudiantes';
  select count(*) into v_total from public.lecciones l join public.modulos m on m.id = l.modulo_id where m.curso_id = v_curso;
  insert into public.inscripciones (usuario_id, curso_id) values (current_setting('test.est1')::uuid, v_curso);
  begin
    insert into public.inscripciones (usuario_id, curso_id) values (current_setting('test.est2')::uuid, v_curso);
    raise exception 'FALLO: inscribió a otro usuario';
  exception when insufficient_privilege then null;
  end;
  -- equivalente a upsert con ignoreDuplicates de supabase-js
  insert into public.inscripciones (usuario_id, curso_id) values (current_setting('test.est1')::uuid, v_curso)
  on conflict do nothing;

  insert into public.progreso_lecciones (usuario_id, leccion_id)
  select current_setting('test.est1')::uuid, l.id
  from public.lecciones l join public.modulos m on m.id = l.modulo_id
  where m.curso_id = v_curso and l.slug <> 'cierre-de-la-ruta';

  if (select completado_en from public.inscripciones where curso_id = v_curso) is not null then
    raise exception 'FALLO: curso marcado completo antes de tiempo';
  end if;
  if (select porcentaje from public.mi_progreso_cursos where curso_id = v_curso) <> round(100.0 * (v_total - 1) / v_total) then
    raise exception 'FALLO: porcentaje esperado %, obtenido %', round(100.0 * (v_total - 1) / v_total), (select porcentaje from public.mi_progreso_cursos);
  end if;

  insert into public.progreso_lecciones (usuario_id, leccion_id)
  select current_setting('test.est1')::uuid, l.id from public.lecciones l
  join public.modulos m on m.id = l.modulo_id
  where m.curso_id = v_curso and l.slug = 'cierre-de-la-ruta';

  if (select completado_en from public.inscripciones where curso_id = v_curso) is null then
    raise exception 'FALLO: el trigger no marcó completado_en';
  end if;
  select count(*) into n from public.mi_progreso_cursos where porcentaje = 100 and lecciones_completadas = v_total and total_lecciones = v_total;
  if n <> 1 then raise exception 'FALLO: mi_progreso_cursos no refleja 100 %%'; end if;

  -- completar una lección de otro curso inscribe automáticamente
  insert into public.progreso_lecciones (usuario_id, leccion_id)
  select current_setting('test.est1')::uuid, l.id from public.lecciones l where l.slug = 'bienvenida-ruta-padres';
  if (select count(*) from public.mi_progreso_cursos) <> 2 then
    raise exception 'FALLO: completar una lección no inscribió en el curso';
  end if;
  raise notice 'OK: inscripción propia, progreso, completado_en por trigger y mi_progreso_cursos (0..100)';
end $$;

-- 3i. tablero prohibido para estudiantes
do $$ begin
  perform * from public.tablero_resumen();
  raise exception 'FALLO: el estudiante vio el tablero';
exception when insufficient_privilege then raise notice 'OK: tablero_resumen() → 42501 para estudiante';
end $$;
do $$ begin
  perform * from public.tablero_progreso_estudiantes();
  raise exception 'FALLO: el estudiante vio tablero_progreso_estudiantes';
exception when insufficient_privilege then raise notice 'OK: tablero_progreso_estudiantes() → 42501 para estudiante';
end $$;

-- 3j. No puede fijar completado_en (siempre lo pone el default now())
do $$ begin
  insert into public.progreso_lecciones (usuario_id, leccion_id, completado_en)
  values (current_setting('test.est1')::uuid, (select id from public.lecciones limit 1), now() + interval '1 day');
  raise exception 'FALLO: el estudiante pudo fijar completado_en';
exception when insufficient_privilege then raise notice 'OK: completado_en no se puede fijar desde el cliente';
end $$;

-- 3k. Los ayudantes de RLS no están en public (no se exponen como RPC)
do $$ begin
  if to_regprocedure('public.es_docente_o_administrador()') is not null
     or to_regprocedure('public.es_docente_del_aula(uuid)') is not null
     or to_regprocedure('public.es_miembro_del_aula(uuid)') is not null then
    raise exception 'FALLO: hay ayudantes de RLS expuestos en public';
  end if;
  raise notice 'OK: ayudantes de RLS solo en el esquema privado';
end $$;
reset role;

-- -----------------------------------------------------------------------------
-- 4. Estudiante 2: no ve intentos ni respuestas de otros, no puede calificarlos
-- -----------------------------------------------------------------------------
select set_config('request.jwt.claims', json_build_object('sub', :'est2', 'role', 'authenticated')::text, true);
set local role authenticated;
do $$ begin
  if (select count(*) from public.intentos_actividad) <> 0 then raise exception 'FALLO: est2 ve intentos ajenos'; end if;
  if (select count(*) from public.respuestas_intento) <> 0 then raise exception 'FALLO: est2 ve respuestas ajenas'; end if;
  if (select count(*) from public.inscripciones) <> 0 then raise exception 'FALLO: est2 ve inscripciones ajenas'; end if;
  if (select count(*) from public.mi_progreso_cursos) <> 0 then raise exception 'FALLO: est2 ve progreso ajeno'; end if;
  raise notice 'OK: un estudiante no puede leer intentos, respuestas ni progreso de otro';
end $$;
do $$ begin
  perform public.calificar_intento(current_setting('test.intento_est1')::uuid, 1);
  raise exception 'FALLO: est2 calificó un intento ajeno';
exception when sqlstate 'P0002' then raise notice 'OK: calificar_intento sobre intento ajeno → P0002';
end $$;
reset role;

-- -----------------------------------------------------------------------------
-- 5. Docente: tablero y lectura global
-- -----------------------------------------------------------------------------
-- curso no publicado (solo visible para personal docente/administrador)
insert into public.cursos (slug, titulo, audiencia, posicion, publicado)
values ('borrador-docente', 'Borrador', 'estudiantes', 3, false);

select set_config('request.jwt.claims', json_build_object('sub', :'doc', 'role', 'authenticated')::text, true);
set local role authenticated;
do $$
declare o record; n int;
begin
  select * into o from public.tablero_resumen();
  -- est1, est2, rar = 3 estudiantes; pad = 1 acudiente (más los que ya hubiera en la BD)
  if o.estudiantes <> 3 + current_setting('test.base_estudiantes')::int
     or o.acudientes <> 1 + current_setting('test.base_acudientes')::int or o.activos_ultimos_7d <> 1 or o.puntaje_promedio is null or o.progreso_promedio is null then
    raise exception 'FALLO: tablero_resumen inesperado: %', o;
  end if;
  select count(*) into n from public.tablero_resumen();
  if n <> 1 then raise exception 'FALLO: tablero_resumen debe devolver una fila'; end if;
  select count(*) into n from public.tablero_estadisticas_actividades();
  if n <> (select count(*) from public.actividades) then
    raise exception 'FALLO: tablero_estadisticas_actividades devolvió % filas de %', n, (select count(*) from public.actividades);
  end if;
  if (select intentos from public.tablero_estadisticas_actividades() where titulo = 'Sopa de letras: huella digital') <> 2 then
    raise exception 'FALLO: conteo de intentos por actividad';
  end if;
  if (select calificacion_promedio from public.tablero_estadisticas_actividades() where titulo = 'Cazador de phishing') <> 4 then
    raise exception 'FALLO: calificacion_promedio';
  end if;
  -- cada concepto del «Cazador de phishing» debe sumar tantas respuestas como preguntas suyas respondió est1 en 3a (las 4)
  if exists (select 1 from (select concepto, count(*) as n from public.preguntas
                            where actividad_id = current_setting('test.cuestionario_id')::uuid group by concepto) e
             left join public.tablero_estadisticas_conceptos() t using (concepto)
             where t.respuestas is distinct from e.n::int or not (t.tasa_error between 0 and 1)) then
    raise exception 'FALLO: tablero_estadisticas_conceptos: %', (select json_agg(t) from public.tablero_estadisticas_conceptos() t);
  end if;
  select count(*) into n from public.tablero_progreso_estudiantes();
  if n <> 4 + current_setting('test.base_estudiantes')::int + current_setting('test.base_acudientes')::int then
    raise exception 'FALLO: tablero_progreso_estudiantes devolvió % filas', n; end if;
  if not exists (select 1 from public.tablero_progreso_estudiantes()
                 where usuario_id = current_setting('test.est1')::uuid
                   -- est1 completó toda la Ruta Estudiantes y una lección de la Ruta Padres (se inscribió en ambas)
                   and lecciones_completadas = (select count(*) from public.progreso_lecciones
                                                where usuario_id = current_setting('test.est1')::uuid)
                   and total_lecciones = (select count(*) from public.lecciones l
                                          join public.modulos m on m.id = l.modulo_id
                                          join public.inscripciones i on i.curso_id = m.curso_id
                                          where i.usuario_id = current_setting('test.est1')::uuid)
                   and ultima_actividad_en is not null) then
    raise exception 'FALLO: progreso de est1 en tablero: %', (select json_agg(t) from public.tablero_progreso_estudiantes() t);
  end if;
  if (select count(*) from public.intentos_actividad) < 4 then raise exception 'FALLO: docente no ve todos los intentos'; end if;
  if (select count(*) from public.perfiles) <> 5 + current_setting('test.base_perfiles')::int then raise exception 'FALLO: docente no ve todos los perfiles'; end if;
  if (select count(*) from public.cursos) <> 3 then raise exception 'FALLO: docente no ve el curso no publicado'; end if;
  raise notice 'OK: tableros funcionan para el docente: %', o;
end $$;
do $$
declare n int;
begin
  if (select meta_futura from public.tablero_progreso_estudiantes()
      where usuario_id = current_setting('test.est1')::uuid) is distinct from 'Ingeniera de sistemas' then
    raise exception 'FALLO: el tablero no muestra la meta del estudiante';
  end if;
  update public.perfiles set cargo = 'Docente de aula', especialidad = 'Tecnología e Informática'
   where id = current_setting('test.doc')::uuid;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'FALLO: el docente no pudo guardar cargo y especialidad'; end if;
  update public.perfiles set meta_futura = 'Otra' where id = current_setting('test.est1')::uuid;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FALLO: el docente editó el perfil de un estudiante'; end if;
  raise notice 'OK: el docente guarda cargo y especialidad, y ve (sin editar) la meta de cada estudiante';
end $$;
reset role;

-- el estudiante no ve el curso no publicado
select set_config('request.jwt.claims', json_build_object('sub', :'est1', 'role', 'authenticated')::text, true);
set local role authenticated;
do $$ begin
  if exists (select 1 from public.cursos where slug = 'borrador-docente') then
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
  select m.id into v_mod from public.modulos m join public.cursos c on c.id = m.curso_id
   where c.slug = 'ruta-estudiantes' and m.posicion = 2;
  begin
    insert into public.lecciones (modulo_id, posicion, slug, titulo) values (v_mod, 9, 'bienvenida', 'Duplicada');
    raise exception 'FALLO: slug duplicado en el mismo curso aceptado';
  exception when unique_violation then null;
  end;
  select m.id into v_mod_padres from public.modulos m join public.cursos c on c.id = m.curso_id
   where c.slug = 'ruta-padres' and m.posicion = 2;
  insert into public.lecciones (modulo_id, posicion, slug, titulo) values (v_mod_padres, 9, 'bienvenida', 'Mismo slug, otro curso');
  raise notice 'OK: slug de lección único por curso (repetible entre cursos)';
end $$;

-- -----------------------------------------------------------------------------
-- 7. Endurecimiento: dueños, privilegios por defecto y políticas
-- -----------------------------------------------------------------------------
do $$ begin
  if exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
             where n.nspname in ('public', 'privado') and c.relkind in ('r', 'v', 'm')
               and c.relowner <> 'postgres'::regrole)
     or exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                where n.nspname in ('public', 'privado') and p.proowner <> 'postgres'::regrole) then
    raise exception 'FALLO: hay objetos de public/privado que no son de postgres (Studio no podría editarlos)';
  end if;
  raise notice 'OK: tablas, vistas y funciones de public/privado son de postgres';
end $$;

do $$ begin
  if exists (select 1 from pg_default_acl d join pg_namespace n on n.oid = d.defaclnamespace
             where n.nspname = 'public' and d.defaclacl::text ~ '(^|[{,])(anon|authenticated)=') then
    raise exception 'FALLO: quedan privilegios por defecto para anon/authenticated en public';
  end if;
  raise notice 'OK: sin privilegios por defecto para anon/authenticated en public';
end $$;

-- Funciones: anon no ejecuta ninguna; authenticated solo las del contrato. Las migraciones
-- corren como supabase_admin, que conserva EXECUTE a PUBLIC por defecto: esto obliga a revocarlo.
do $$
declare v_extra text;
begin
  select string_agg(p.oid::regprocedure::text, ', ') into v_extra
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname in ('public', 'privado')
    and (has_function_privilege('anon', p.oid, 'execute')
         or (has_function_privilege('authenticated', p.oid, 'execute')
             and p.oid::regprocedure::text not in (
               'enviar_intento_actividad(uuid,jsonb,integer)', 'calificar_intento(uuid,integer)',
               'tablero_resumen()', 'tablero_estadisticas_actividades()', 'tablero_estadisticas_conceptos()',
               'tablero_progreso_estudiantes()', 'generar_codigo_aula()',
               'privado.es_docente_o_administrador()', 'privado.es_docente_del_aula(uuid)',
               'privado.es_miembro_del_aula(uuid)')));
  if v_extra is not null then
    raise exception 'FALLO: funciones ejecutables de más por anon/authenticated: %', v_extra;
  end if;
  raise notice 'OK: anon no ejecuta funciones; authenticated solo las del contrato';
end $$;

-- Registro real: GoTrue inserta en auth.users como supabase_auth_admin y el trigger (ahora de postgres) crea el perfil
select pg_has_role(current_user, 'supabase_auth_admin', 'member') as puede_ser_auth \gset
\if :puede_ser_auth
set local role supabase_auth_admin;
insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at) values
  ('66666666-6666-6666-6666-666666666666', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
   'registro@prueba.local', '{"nombre_completo":"Registro GoTrue","rol":"docente"}', now(), now());
reset role;
do $$ begin
  if not exists (select 1 from public.perfiles where id = '66666666-6666-6666-6666-666666666666' and rol = 'estudiante') then
    raise exception 'FALLO: el registro como supabase_auth_admin no creó el perfil (o concedió otro rol)';
  end if;
  raise notice 'OK: registro como supabase_auth_admin crea el perfil con rol estudiante';
end $$;
\else
\echo 'AVISO: prueba de registro como supabase_auth_admin omitida (ejecuta como supabase_admin para incluirla)'
\endif

-- Un objeto nuevo creado por postgres (Studio o una migración futura) nace cerrado
set local role postgres;
create table public.prueba_objeto_futuro (id int);
create function public.prueba_funcion_futura() returns int language sql as 'select 1';
do $$ begin
  if has_table_privilege('anon', 'public.prueba_objeto_futuro', 'select')
     or has_table_privilege('authenticated', 'public.prueba_objeto_futuro', 'insert')
     or has_function_privilege('anon', 'public.prueba_funcion_futura()', 'execute')
     or has_function_privilege('authenticated', 'public.prueba_funcion_futura()', 'execute') then
    raise exception 'FALLO: un objeto nuevo de public nace accesible para anon/authenticated';
  end if;
  raise notice 'OK: tablas y funciones nuevas de public nacen sin privilegios para anon/authenticated';
end $$;
reset role;

do $$ begin
  if exists (
    select 1
    from pg_policies p, unnest(p.roles) r(rol),
         lateral unnest(case when p.cmd = 'ALL' then array['SELECT', 'INSERT', 'UPDATE', 'DELETE'] else array[p.cmd] end) a(accion)
    where p.schemaname = 'public' and p.permissive = 'PERMISSIVE'
    group by p.tablename, r.rol, a.accion having count(*) > 1) then
    raise exception 'FALLO: hay políticas permisivas duplicadas para el mismo rol y acción';
  end if;
  if exists (select 1 from pg_policies where schemaname = 'public'
             and (coalesce(qual, '') || coalesce(with_check, '')) ~ 'es_docente_o_administrador\(\)'
             and (coalesce(qual, '') || coalesce(with_check, '')) !~ 'SELECT privado\.es_docente_o_administrador\(\)') then
    raise exception 'FALLO: hay políticas que llaman a es_docente_o_administrador() sin (select …)';
  end if;
  raise notice 'OK: una política permisiva por rol y acción; ayudante evaluado una vez por consulta';
end $$;

\echo 'TODAS LAS PRUEBAS PASARON'
rollback;
