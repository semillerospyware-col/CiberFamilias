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
alter table public.perfiles           enable row level security;
alter table public.aulas              enable row level security;
alter table public.miembros_aula      enable row level security;
alter table public.cursos             enable row level security;
alter table public.modulos            enable row level security;
alter table public.lecciones          enable row level security;
alter table public.actividades        enable row level security;
alter table public.preguntas          enable row level security;
alter table public.opciones_pregunta  enable row level security;
alter table public.inscripciones      enable row level security;
alter table public.progreso_lecciones enable row level security;
alter table public.intentos_actividad enable row level security;
alter table public.respuestas_intento enable row level security;

-- -----------------------------------------------------------------------------
-- Contenido: lectura si el curso está publicado; el personal docente/administrador
-- además ve los borradores y es el único que escribe.
-- Una sola política SELECT por rol (evita políticas permisivas duplicadas) y el
-- ayudante envuelto en (select …) para que Postgres lo evalúe una vez por consulta.
-- -----------------------------------------------------------------------------
create policy cursos_leer_publicados on public.cursos
  for select to anon
  using (publicado);
create policy cursos_leer_publicados_o_personal on public.cursos
  for select to authenticated
  using ((select privado.es_docente_o_administrador()) or publicado);
create policy cursos_personal_insertar on public.cursos
  for insert to authenticated
  with check ((select privado.es_docente_o_administrador()));
create policy cursos_personal_actualizar on public.cursos
  for update to authenticated
  using ((select privado.es_docente_o_administrador())) with check ((select privado.es_docente_o_administrador()));
create policy cursos_personal_eliminar on public.cursos
  for delete to authenticated
  using ((select privado.es_docente_o_administrador()));

create policy modulos_leer_publicados on public.modulos
  for select to anon
  using (exists (
    select 1 from public.cursos c
    where c.id = modulos.curso_id and c.publicado
  ));
create policy modulos_leer_publicados_o_personal on public.modulos
  for select to authenticated
  using ((select privado.es_docente_o_administrador()) or exists (
    select 1 from public.cursos c
    where c.id = modulos.curso_id and c.publicado
  ));
create policy modulos_personal_insertar on public.modulos
  for insert to authenticated
  with check ((select privado.es_docente_o_administrador()));
create policy modulos_personal_actualizar on public.modulos
  for update to authenticated
  using ((select privado.es_docente_o_administrador())) with check ((select privado.es_docente_o_administrador()));
create policy modulos_personal_eliminar on public.modulos
  for delete to authenticated
  using ((select privado.es_docente_o_administrador()));

create policy lecciones_leer_publicadas on public.lecciones
  for select to anon
  using (exists (
    select 1 from public.modulos m
    join public.cursos c on c.id = m.curso_id
    where m.id = lecciones.modulo_id and c.publicado
  ));
create policy lecciones_leer_publicadas_o_personal on public.lecciones
  for select to authenticated
  using ((select privado.es_docente_o_administrador()) or exists (
    select 1 from public.modulos m
    join public.cursos c on c.id = m.curso_id
    where m.id = lecciones.modulo_id and c.publicado
  ));
create policy lecciones_personal_insertar on public.lecciones
  for insert to authenticated
  with check ((select privado.es_docente_o_administrador()));
create policy lecciones_personal_actualizar on public.lecciones
  for update to authenticated
  using ((select privado.es_docente_o_administrador())) with check ((select privado.es_docente_o_administrador()));
create policy lecciones_personal_eliminar on public.lecciones
  for delete to authenticated
  using ((select privado.es_docente_o_administrador()));

create policy actividades_leer_publicadas on public.actividades
  for select to anon
  using (exists (
    select 1 from public.lecciones l
    join public.modulos m on m.id = l.modulo_id
    join public.cursos c on c.id = m.curso_id
    where l.id = actividades.leccion_id and c.publicado
  ));
create policy actividades_leer_publicadas_o_personal on public.actividades
  for select to authenticated
  using ((select privado.es_docente_o_administrador()) or exists (
    select 1 from public.lecciones l
    join public.modulos m on m.id = l.modulo_id
    join public.cursos c on c.id = m.curso_id
    where l.id = actividades.leccion_id and c.publicado
  ));
create policy actividades_personal_insertar on public.actividades
  for insert to authenticated
  with check ((select privado.es_docente_o_administrador()));
create policy actividades_personal_actualizar on public.actividades
  for update to authenticated
  using ((select privado.es_docente_o_administrador())) with check ((select privado.es_docente_o_administrador()));
create policy actividades_personal_eliminar on public.actividades
  for delete to authenticated
  using ((select privado.es_docente_o_administrador()));

create policy preguntas_leer_publicadas on public.preguntas
  for select to anon
  using (exists (
    select 1 from public.actividades a
    join public.lecciones l on l.id = a.leccion_id
    join public.modulos m on m.id = l.modulo_id
    join public.cursos c on c.id = m.curso_id
    where a.id = preguntas.actividad_id and c.publicado
  ));
create policy preguntas_leer_publicadas_o_personal on public.preguntas
  for select to authenticated
  using ((select privado.es_docente_o_administrador()) or exists (
    select 1 from public.actividades a
    join public.lecciones l on l.id = a.leccion_id
    join public.modulos m on m.id = l.modulo_id
    join public.cursos c on c.id = m.curso_id
    where a.id = preguntas.actividad_id and c.publicado
  ));
create policy preguntas_personal_insertar on public.preguntas
  for insert to authenticated
  with check ((select privado.es_docente_o_administrador()));
create policy preguntas_personal_actualizar on public.preguntas
  for update to authenticated
  using ((select privado.es_docente_o_administrador())) with check ((select privado.es_docente_o_administrador()));
create policy preguntas_personal_eliminar on public.preguntas
  for delete to authenticated
  using ((select privado.es_docente_o_administrador()));

create policy opciones_pregunta_leer_publicadas on public.opciones_pregunta
  for select to anon
  using (exists (
    select 1 from public.preguntas p
    join public.actividades a on a.id = p.actividad_id
    join public.lecciones l on l.id = a.leccion_id
    join public.modulos m on m.id = l.modulo_id
    join public.cursos c on c.id = m.curso_id
    where p.id = opciones_pregunta.pregunta_id and c.publicado
  ));
create policy opciones_pregunta_leer_publicadas_o_personal on public.opciones_pregunta
  for select to authenticated
  using ((select privado.es_docente_o_administrador()) or exists (
    select 1 from public.preguntas p
    join public.actividades a on a.id = p.actividad_id
    join public.lecciones l on l.id = a.leccion_id
    join public.modulos m on m.id = l.modulo_id
    join public.cursos c on c.id = m.curso_id
    where p.id = opciones_pregunta.pregunta_id and c.publicado
  ));
create policy opciones_pregunta_personal_insertar on public.opciones_pregunta
  for insert to authenticated
  with check ((select privado.es_docente_o_administrador()));
create policy opciones_pregunta_personal_actualizar on public.opciones_pregunta
  for update to authenticated
  using ((select privado.es_docente_o_administrador())) with check ((select privado.es_docente_o_administrador()));
create policy opciones_pregunta_personal_eliminar on public.opciones_pregunta
  for delete to authenticated
  using ((select privado.es_docente_o_administrador()));

-- -----------------------------------------------------------------------------
-- Perfiles: cada quien lee y actualiza el suyo (sin rol); el personal lee todos.
-- No hay INSERT/DELETE para usuarios: el perfil lo crea crear_perfil_nuevo_usuario.
-- -----------------------------------------------------------------------------
create policy perfiles_leer_propio_o_personal on public.perfiles
  for select to authenticated
  using (id = (select auth.uid()) or (select privado.es_docente_o_administrador()));
create policy perfiles_actualizar_propio on public.perfiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- -----------------------------------------------------------------------------
-- Inscripciones y progreso de lecciones: cada quien lee e inserta lo suyo.
-- -----------------------------------------------------------------------------
create policy inscripciones_leer_propia_o_personal on public.inscripciones
  for select to authenticated
  using (usuario_id = (select auth.uid()) or (select privado.es_docente_o_administrador()));
create policy inscripciones_insertar_propia on public.inscripciones
  for insert to authenticated
  with check (
    usuario_id = (select auth.uid())
    and exists (select 1 from public.cursos c where c.id = curso_id and c.publicado)
  );

create policy progreso_lecciones_leer_propio_o_personal on public.progreso_lecciones
  for select to authenticated
  using (usuario_id = (select auth.uid()) or (select privado.es_docente_o_administrador()));
create policy progreso_lecciones_insertar_propio on public.progreso_lecciones
  for insert to authenticated
  with check (
    usuario_id = (select auth.uid())
    and exists (
      select 1 from public.lecciones l
      join public.modulos m on m.id = l.modulo_id
      join public.cursos c on c.id = m.curso_id
      where l.id = leccion_id and c.publicado
    )
  );

-- -----------------------------------------------------------------------------
-- Intentos y respuestas: cada quien lee lo suyo; el personal lee todo.
-- La inserción se hace SOLO mediante enviar_intento_actividad (security definer)
-- para que nadie pueda fabricar puntajes; la calificación, con calificar_intento.
-- -----------------------------------------------------------------------------
create policy intentos_actividad_leer_propio_o_personal on public.intentos_actividad
  for select to authenticated
  using (usuario_id = (select auth.uid()) or (select privado.es_docente_o_administrador()));

create policy respuestas_intento_leer_propia_o_personal on public.respuestas_intento
  for select to authenticated
  using (
    (select privado.es_docente_o_administrador())
    or exists (
      select 1 from public.intentos_actividad ia
      where ia.id = respuestas_intento.intento_id and ia.usuario_id = (select auth.uid())
    )
  );

-- -----------------------------------------------------------------------------
-- Aulas: el docente gestiona las suyas; el miembro ve las suyas.
-- -----------------------------------------------------------------------------
create policy aulas_leer on public.aulas
  for select to authenticated
  using (
    docente_id = (select auth.uid())
    or (select privado.es_docente_o_administrador())
    or privado.es_miembro_del_aula(id)
  );
create policy aulas_docente_insertar on public.aulas
  for insert to authenticated
  with check (docente_id = (select auth.uid()) and (select privado.es_docente_o_administrador()));
create policy aulas_docente_actualizar on public.aulas
  for update to authenticated
  using (docente_id = (select auth.uid()) and (select privado.es_docente_o_administrador()))
  with check (docente_id = (select auth.uid()) and (select privado.es_docente_o_administrador()));
create policy aulas_docente_eliminar on public.aulas
  for delete to authenticated
  using (docente_id = (select auth.uid()) and (select privado.es_docente_o_administrador()));

create policy miembros_aula_leer on public.miembros_aula
  for select to authenticated
  using (
    usuario_id = (select auth.uid())
    or privado.es_docente_del_aula(aula_id)
    or (select privado.es_docente_o_administrador())
  );
create policy miembros_aula_docente_insertar on public.miembros_aula
  for insert to authenticated
  with check (privado.es_docente_del_aula(aula_id));
create policy miembros_aula_docente_eliminar on public.miembros_aula
  for delete to authenticated
  using (privado.es_docente_del_aula(aula_id));

-- =============================================================================
-- Privilegios
-- =============================================================================
grant usage on schema public to anon, authenticated, service_role;

-- Esquema privado: solo lo usan las políticas (como authenticated) y service_role.
revoke all on schema privado from public;
grant usage on schema privado to authenticated, service_role;

-- Partir de cero para anon/authenticated (anula los privilegios por defecto).
revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;

-- service_role: acceso completo (scripts administrativos; tiene BYPASSRLS).
grant all on all tables in schema public to service_role;
grant all on all sequences in schema public to service_role;

-- Contenido: lectura para anon y authenticated; escritura (filtrada por RLS a personal).
grant select on public.cursos, public.modulos, public.lecciones, public.actividades, public.preguntas
  to anon, authenticated;
grant insert, update, delete on public.cursos, public.modulos, public.lecciones, public.actividades,
  public.preguntas, public.opciones_pregunta
  to authenticated;

-- opciones_pregunta: privilegio por columna; es_correcta NO es legible.
-- (consecuencia: "select=*" sobre opciones_pregunta falla; hay que listar columnas)
grant select (id, pregunta_id, posicion, texto) on public.opciones_pregunta to anon, authenticated;

-- Perfiles: leer; actualizar solo nombre y grado (nunca rol ni id).
grant select on public.perfiles to authenticated;
grant update (nombre_completo, grado) on public.perfiles to authenticated;

-- Inscripciones y progreso: leer e insertar (completado_en de inscripciones lo fija el trigger).
grant select on public.inscripciones, public.progreso_lecciones to authenticated;
grant insert (usuario_id, curso_id) on public.inscripciones to authenticated;
-- completado_en no se concede: siempre lo fija el default now() (nadie puede falsear la fecha).
grant insert (usuario_id, leccion_id) on public.progreso_lecciones to authenticated;

-- Intentos: solo lectura directa (se escriben por RPC).
grant select on public.intentos_actividad, public.respuestas_intento to authenticated;

-- Aulas
grant select, insert, update, delete on public.aulas to authenticated;
grant select, insert, delete on public.miembros_aula to authenticated;

-- Vista de progreso
grant select on public.mi_progreso_cursos to authenticated;

-- -----------------------------------------------------------------------------
-- Funciones: nada ejecutable por defecto; luego se concede lo necesario.
-- -----------------------------------------------------------------------------
revoke execute on all functions in schema public from public, anon, authenticated;
revoke execute on all functions in schema privado from public, anon, authenticated;
grant execute on all functions in schema public to service_role;
grant execute on all functions in schema privado to service_role;

-- usadas dentro de políticas RLS (las evalúa el rol que consulta; ninguna política de anon las usa)
grant execute on function privado.es_docente_o_administrador() to authenticated;
grant execute on function privado.es_docente_del_aula(uuid) to authenticated;
grant execute on function privado.es_miembro_del_aula(uuid) to authenticated;

-- RPC del contrato
grant execute on function public.enviar_intento_actividad(uuid, jsonb, int) to authenticated;
grant execute on function public.calificar_intento(uuid, int) to authenticated;
grant execute on function public.tablero_resumen() to authenticated;
grant execute on function public.tablero_estadisticas_actividades() to authenticated;
grant execute on function public.tablero_estadisticas_conceptos() to authenticated;
grant execute on function public.tablero_progreso_estudiantes() to authenticated;

-- generar_codigo_aula se usa como DEFAULT al insertar aulas
grant execute on function public.generar_codigo_aula() to authenticated;

-- -----------------------------------------------------------------------------
-- Objetos FUTUROS: la imagen de Supabase trae privilegios por defecto que conceden
-- ALL a anon/authenticated sobre toda tabla, secuencia y función nueva de public.
-- Se quitan para que una migración nueva nazca cerrada (igual que Supabase Cloud
-- desde 2026: las tablas nuevas no se exponen solas). Cada migración que cree
-- objetos debe conceder explícitamente lo necesario y activar RLS.
-- -----------------------------------------------------------------------------
alter default privileges for role postgres, supabase_admin in schema public
  revoke all on tables from anon, authenticated;
alter default privileges for role postgres, supabase_admin in schema public
  revoke all on sequences from anon, authenticated;
alter default privileges for role postgres, supabase_admin in schema public
  revoke all on functions from anon, authenticated;
-- EXECUTE a PUBLIC es un privilegio por defecto global de Postgres (no se puede quitar por
-- esquema). Se quita para postgres (dueño final de los objetos y usuario de Studio), lo que
-- afecta a sus funciones nuevas en cualquier esquema. En supabase_admin no se toca porque es
-- el rol interno de Supabase y crea objetos en sus propios esquemas: por eso las migraciones,
-- que corren como supabase_admin, deben revocarlo explícitamente (como hace este archivo con
-- "revoke execute on all functions"). La sección 7 de tests/01_rls_rpc.sql lo vigila.
alter default privileges for role postgres
  revoke execute on functions from public;

commit;
