# Arquitectura de la plataforma CiberFamilias (MVP de cursos)

Este documento es el **contrato** entre los equipos de infraestructura, base de datos, backend y frontend. Si cambias algo de aquí, actualiza este archivo en el mismo cambio.

## 1. Vista general

```
Navegador ──HTTP──▶ web (Next.js 16, puerto 3000)
                      │  Server Components / Server Actions / Route Handlers
                      ├──HTTP──▶ api-gw (gateway Envoy de Supabase, alias kong, puerto 8000)
                      │             ├── /auth/v1  → auth (GoTrue)
                      │             └── /rest/v1  → rest (PostgREST) ──▶ db (Postgres de Supabase)
                      └──RESP──▶ valkey (caché y rate limiting, puerto 6379)
```

- Todo el acceso a datos pasa por **Supabase (PostgREST + RLS)** con el JWT del usuario: la seguridad vive en la base de datos (RLS), no solo en Next.
- La calificación de actividades se hace **en la base de datos** (RPC `enviar_intento_actividad`), nunca en el cliente: el cliente no puede leer qué opción es la correcta (`opciones_pregunta.es_correcta`).
- **Valkey** se usa para: caché del catálogo (cache-aside con TTL) y rate limiting de envíos de intentos e inicio de sesión.
- El navegador **no** habla con Supabase directamente en el MVP: la autenticación se hace con Server Actions que fijan cookies httpOnly mediante `@supabase/ssr`.

## 2. Estructura de carpetas y responsables

```
plataforma/
├── docker-compose.yml          # infra
├── compose.dev.yml             # infra (override para desarrollo con hot reload)
├── .env.example                # infra (valores de DESARROLLO; .env real va en .gitignore)
├── README.md                   # infra (cómo levantar todo)
├── ARQUITECTURA.md             # arquitectura (este archivo)
├── docs/
│   ├── design-spec.md          # guía visual estilo nextjs.org
│   └── adr/                    # decisiones de arquitectura (infra/arquitectura)
├── supabase/
│   ├── api/envoy/              # infra: gateway oficial de Supabase (Envoy)
│   ├── init/                   # infra: roles.sql, jwt.sql, webhooks.sql (oficiales) + zz-ciberfamilias.sh
│   ├── migrations/             # base de datos: NNNN_nombre.sql, en orden
│   ├── seed/seed.sql           # base de datos: contenido de cursos
│   └── scripts/                # infra: generar-claves.mjs (crea .env), seed-users.sh (usuarios demo)
└── web/                        # Next.js (pnpm)
    ├── Dockerfile, .dockerignore           # infra
    └── src/
        ├── domain/types.ts                 # arquitectura: DTOs compartidos (contrato)
        ├── server/                         # backend
        │   ├── env.ts                      # validación de variables con zod
        │   ├── supabase/{server,admin}.ts  # clientes
        │   ├── cache/valkey.ts             # cliente + cacheAside + rateLimit
        │   ├── repositories/*.ts           # acceso a datos (Supabase) → filas
        │   ├── mappers/*.ts                # filas → DTOs de domain
        │   ├── services/*.ts               # casos de uso (lo que consume el frontend)
        │   └── actions/*.ts                # Server Actions ('use server')
        ├── proxy.ts                        # backend (refresco de sesión; en Next 16 "middleware" se llama "proxy")
        ├── app/api/**                      # backend (route handlers: /api/health)
        ├── app/** (resto)                  # frontend (páginas, layouts, loading, error)
        ├── components/**                   # frontend
        └── lib/utils.ts                    # frontend (cn, formateadores)
```

**Regla de propiedad:** cada agente solo edita sus carpetas. Si necesitas algo de otra capa, impórtalo según este contrato; no lo reescribas.

## 3. Versiones

| Componente | Versión |
| --- | --- |
| Next.js | 16.4.x (App Router, `cacheComponents: true`, React Compiler) — leer `web/node_modules/next/dist/docs/` antes de codificar |
| React | 19.3 |
| Tailwind CSS | 4.3 |
| Gestor de paquetes | pnpm 11 |
| Postgres (Supabase) | `supabase/postgres:17.6.1.136` (ya en caché local) |
| GoTrue | `supabase/gotrue:v2.197.0` (ya en caché local) |
| PostgREST | `postgrest/postgrest:v14.18` (ya en caché local) |
| postgres-meta / Studio | `supabase/postgres-meta:v0.100.0` / `supabase/studio:2026.10.12-sha-3699278` (en caché) |
| Gateway | `kong:2.8.1` o `envoyproxy/envoy:v1.39.1` (envoy ya en caché; infra decide y documenta en ADR) |
| Valkey | `valkey/valkey:8.1-alpine` (en caché) |
| Cliente Valkey | `iovalkey` |

## 4. Variables de entorno

| Variable | Dónde | Ejemplo (dev) | Uso |
| --- | --- | --- | --- |
| `NEXT_PUBLIC_SUPABASE_URL` | web | `http://localhost:8000` | URL pública de Kong |
| `NEXT_PUBLIC_SUPABASE_ANON_KEY` | web | JWT anon demo | clave anónima |
| `SUPABASE_INTERNAL_URL` | web (servidor) | `http://api-gw:8000` en Docker, `http://localhost:8000` fuera | URL que usa el servidor de Next |
| `SUPABASE_SERVICE_ROLE_KEY` | seed / admin | JWT service demo | **solo** scripts y tareas administrativas, nunca en respuestas al usuario |
| `VALKEY_URL` | web (servidor) | `redis://valkey:6379` | conexión a Valkey |
| `APP_URL` | web | `http://localhost:3000` | URL pública de la app |
| `JWT_SECRET`, `POSTGRES_PASSWORD`, `ANON_KEY`, `SERVICE_ROLE_KEY` | compose | demo de Supabase | servicios de Supabase |

Cookie de sesión: todos los clientes `@supabase/ssr` usan `cookieOptions.name = 'sb-ciberfamilias-auth-token'` (evita que el nombre dependa del host `kong` vs `localhost`).

## 5. Puertos

| Servicio | Puerto host |
| --- | --- |
| web (Next) | 3000 |
| api-gw (API Supabase) | 8000 |
| db (Postgres) | 54322 |
| studio (perfil `studio`) | 54323 |
| valkey | 6379 |

## 6. Modelo de datos (esquema `public`)

Todos los identificadores del esquema `public` están en **español** en `snake_case`, **sin tildes ni `ñ`** (p. ej. `posicion`, `tamano_cuadricula`). Solo se conservan sin traducir `id`, `slug` y los objetos propios de Supabase/Postgres (`auth.users`, `auth.uid()`, `raw_user_meta_data`, roles `anon`, `authenticated`, `service_role`). El código TypeScript fuera de la capa de datos (`@/domain/types`, servicios, acciones y componentes) **permanece en inglés**; los mappers (`web/src/server/mappers/*`) traducen las filas, columnas y valores de enums en español de la BD a los DTOs de dominio en inglés.

Convención de restricciones explícitas a nivel de tabla e índices:

- `pk_<tabla>`: clave primaria
- `fk_<tabla>_<columna>`: clave foránea
- `uq_<tabla>_<columnas>`: unicidad
- `ck_<tabla>_<columna|regla>`: verificación (`check`)
- `idx_<tabla>_<columnas>`: índices

Tipos enumerados:

- `rol_usuario`: `estudiante`, `acudiente`, `docente`, `administrador`
- `audiencia_curso`: `estudiantes`, `acudientes`
- `tipo_actividad`: `cuestionario`, `verdadero_falso`, `sopa_letras`

Tablas (todas con `id uuid not null default gen_random_uuid()` salvo `perfiles` y las de clave primaria compuesta; `creado_en timestamptz not null default now()` donde aplica):

| Tabla | Columnas y restricciones clave |
| --- | --- |
| `perfiles` | `id uuid` (`pk_perfiles`, `fk_perfiles_id → auth.users(id) on delete cascade`), `nombre_completo text not null` (`ck_perfiles_nombre_completo` 1..120), `rol rol_usuario not null default 'estudiante'`, `grado smallint null` (`ck_perfiles_grado` en `10, 11`), `cargo text null` (`ck_perfiles_cargo` 1..80) y `especialidad text null` (`ck_perfiles_especialidad` 1..80) para docentes, `meta_futura text null` (`ck_perfiles_meta_futura` 1..120; qué quiere ser el estudiante), `creado_en`, `actualizado_en` |
| `aulas` | `id` (`pk_aulas`), `nombre text not null` (`ck_aulas_nombre` 1..120), `codigo char(7) not null default generar_codigo_aula()` (`uq_aulas_codigo`, `ck_aulas_codigo`), `docente_id uuid → perfiles(id) on delete cascade` (`fk_aulas_docente_id`), `creado_en` |
| `miembros_aula` | `aula_id → aulas(id) on delete cascade` (`fk_miembros_aula_aula_id`), `usuario_id → perfiles(id) on delete cascade` (`fk_miembros_aula_usuario_id`), `unido_en`; `pk_miembros_aula (aula_id, usuario_id)` |
| `cursos` | `id` (`pk_cursos`), `slug text` (`uq_cursos_slug`, `ck_cursos_slug`), `titulo` (`ck_cursos_titulo`), `resumen default ''`, `descripcion default ''`, `audiencia audiencia_curso`, `posicion int default 1` (`ck_cursos_posicion >= 1`), `publicado bool default true`, `creado_por → perfiles(id) on delete set null` (`fk_cursos_creado_por`), `creado_en`, `actualizado_en` |
| `modulos` | `id` (`pk_modulos`), `curso_id → cursos(id) on delete cascade` (`fk_modulos_curso_id`), `posicion int` (`ck_modulos_posicion >= 1`), `titulo` (`ck_modulos_titulo`), `resumen default ''`, `creado_en`; `uq_modulos_curso_id_posicion (curso_id, posicion)` |
| `lecciones` | `id` (`pk_lecciones`), `modulo_id → modulos(id) on delete cascade` (`fk_lecciones_modulo_id`), `posicion int` (`ck_lecciones_posicion >= 1`), `slug text` (`ck_lecciones_slug`), `titulo` (`ck_lecciones_titulo`), `contenido_md text default ''`, `url_video text null` (`ck_lecciones_url_video`), `minutos_estimados int default 5` (`ck_lecciones_minutos_estimados` 1..600), `creado_en`; `uq_lecciones_modulo_id_posicion (modulo_id, posicion)`; slug único por curso mediante triggers |
| `actividades` | `id` (`pk_actividades`), `leccion_id → lecciones(id) on delete cascade` (`fk_actividades_leccion_id`), `tipo tipo_actividad`, `titulo` (`ck_actividades_titulo`), `instrucciones default ''`, `configuracion jsonb default '{}'` (`ck_actividades_configuracion`, `ck_actividades_configuracion_sopa_letras`; p. ej. `{"palabras":["PHISHING",...],"tamano_cuadricula":12}` para `sopa_letras`), `puntaje_aprobacion int default 60` (`ck_actividades_puntaje_aprobacion` 0..100), `posicion int default 1` (`ck_actividades_posicion >= 1`), `creado_en`; `uq_actividades_leccion_id_posicion (leccion_id, posicion)` |
| `preguntas` | `id` (`pk_preguntas`), `actividad_id → actividades(id) on delete cascade` (`fk_preguntas_actividad_id`), `posicion int` (`ck_preguntas_posicion >= 1`), `enunciado text` (`ck_preguntas_enunciado`), `explicacion text null`, `concepto text null` (etiqueta para detectar falencias), `creado_en`; `uq_preguntas_actividad_id_posicion (actividad_id, posicion)` |
| `opciones_pregunta` | `id` (`pk_opciones_pregunta`), `pregunta_id → preguntas(id) on delete cascade` (`fk_opciones_pregunta_pregunta_id`), `posicion int` (`ck_opciones_pregunta_posicion >= 1`), `texto text` (`ck_opciones_pregunta_texto`), `es_correcta bool default false` — **`es_correcta` NO es legible por `anon`/`authenticated`** (privilegios por columna); `uq_opciones_pregunta_pregunta_id_posicion (pregunta_id, posicion)` |
| `inscripciones` | `usuario_id → perfiles(id) on delete cascade` (`fk_inscripciones_usuario_id`), `curso_id → cursos(id) on delete cascade` (`fk_inscripciones_curso_id`), `inscrito_en`, `completado_en null`; `pk_inscripciones (usuario_id, curso_id)` |
| `progreso_lecciones` | `usuario_id → perfiles(id) on delete cascade` (`fk_progreso_lecciones_usuario_id`), `leccion_id → lecciones(id) on delete cascade` (`fk_progreso_lecciones_leccion_id`), `completado_en`; `pk_progreso_lecciones (usuario_id, leccion_id)` |
| `intentos_actividad` | `id` (`pk_intentos_actividad`), `usuario_id → perfiles(id) on delete cascade` (`fk_intentos_actividad_usuario_id`), `actividad_id → actividades(id) on delete cascade` (`fk_intentos_actividad_actividad_id`), `puntaje int` (`ck_intentos_actividad_puntaje` 0..100), `correctas int` (`ck_intentos_actividad_correctas >= 0`), `total int` (`ck_intentos_actividad_total >= 0`, `ck_intentos_actividad_conteos: correctas <= total`), `duracion_segundos int` (`ck_intentos_actividad_duracion_segundos` 0..14400), `calificacion smallint null` (`ck_intentos_actividad_calificacion` 1..5), `creado_en` |
| `respuestas_intento` | `intento_id → intentos_actividad(id) on delete cascade` (`fk_respuestas_intento_intento_id`), `pregunta_id → preguntas(id) on delete cascade` (`fk_respuestas_intento_pregunta_id`), `opcion_id → opciones_pregunta(id) on delete set null` (`fk_respuestas_intento_opcion_id`), `es_correcta bool default false`; `pk_respuestas_intento (intento_id, pregunta_id)` |

Índices (`idx_<tabla>_<columnas>`) en todas las FK (o cubiertos por la columna líder de una `pk_`/`uq_`) más `idx_perfiles_rol`, `idx_cursos_audiencia_posicion`, `idx_lecciones_slug`, `idx_preguntas_concepto`, `idx_intentos_actividad_actividad_id` e `idx_intentos_actividad_usuario_id_creado_en (usuario_id, creado_en desc)`.

Funciones, vista y triggers (contrato con el backend):

| Objeto | Firma | Descripción |
| --- | --- | --- |
| `privado.es_docente_o_administrador()` | `returns boolean` (`security definer`, esquema `privado`: no es RPC) | `true` si `auth.uid()` tiene `rol` en `('docente', 'administrador')` en `perfiles` |
| `privado.es_docente_del_aula(p_aula_id uuid)`, `privado.es_miembro_del_aula(p_aula_id uuid)` | `returns boolean` (`security definer`, esquema `privado`) | ayudantes de RLS para `aulas` y `miembros_aula` sin recursión entre políticas |
| `generar_codigo_aula()` | `returns char(7)` | genera un código alfanumérico de 7 caracteres (sin `0/O/1/I`) por defecto en `aulas.codigo` |
| `normalizar_palabra(p_palabra text)` | `returns text` (`immutable`) | normaliza palabras de sopa de letras (mayúsculas, sin espacios, guiones ni tildes) |
| `crear_perfil_nuevo_usuario()` (trigger `trg_auth_usuario_creado`) | `after insert on auth.users` | crea fila en `perfiles` leyendo `nombre_completo`, `grado` y `rol` desde `raw_user_meta_data` (solo acepta `estudiante` o `acudiente`; cualquier otro valor → `estudiante`) |
| `impedir_cambio_rol()` (trigger `trg_perfiles_impedir_cambio_rol`) | `before update of rol on perfiles` | impide que `anon`/`authenticated` modifiquen `perfiles.rol` (`42501`) |
| `procesar_leccion_completada()` (trigger `trg_progreso_lecciones_completada`) | `after insert on progreso_lecciones` | asegura la inscripción en `inscripciones` y marca `inscripciones.completado_en` cuando el usuario completa todas las lecciones del curso |
| `fijar_actualizado_en()` (triggers `trg_perfiles_actualizado_en`, `trg_cursos_actualizado_en`) | `before update on perfiles, cursos` | actualiza `actualizado_en := now()` |
| `validar_slug_leccion_unico()` (`trg_lecciones_slug_unico_por_curso`), `validar_slugs_al_mover_modulo()` (`trg_modulos_mover_conserva_slugs`) | triggers en `lecciones` y `modulos` | garantizan unicidad de `lecciones.slug` por curso con candado consultivo (`23505`) |
| `mi_progreso_cursos` | vista `security_invoker` | `curso_id, lecciones_completadas, total_lecciones, porcentaje, curso_slug, curso_titulo` del usuario actual (solo cursos inscritos) |
| `enviar_intento_actividad(p_actividad_id uuid, p_respuestas jsonb, p_duracion_segundos int)` | `returns jsonb`, `security definer` | `p_respuestas` = `{"respuestas":[{"pregunta_id":"…","opcion_id":"…"}], "palabras_encontradas":["…"]}`. Califica en la BD e inserta en `intentos_actividad` y `respuestas_intento`. Devuelve `{"intento_id","puntaje","correctas","total","aprobado","retroalimentacion":[{"pregunta_id","correcta","opcion_correcta_id","explicacion"}]}`. Para `sopa_letras`, el puntaje = palabras válidas encontradas ÷ total de `configuracion.palabras` |
| `calificar_intento(p_intento_id uuid, p_calificacion int)` | `returns void`, `security definer` | el dueño califica su intento en `intentos_actividad.calificacion` (1–5) |
| `tablero_resumen()` | `returns table(estudiantes int, acudientes int, activos_ultimos_7d int, progreso_promedio numeric, puntaje_promedio numeric)` | solo `es_docente_o_administrador()` |
| `tablero_estadisticas_actividades()` | `returns table(actividad_id uuid, titulo text, curso_titulo text, tipo tipo_actividad, intentos int, puntaje_promedio numeric, calificacion_promedio numeric)` | solo `es_docente_o_administrador()` |
| `tablero_estadisticas_conceptos()` | `returns table(concepto text, respuestas int, tasa_error numeric)` | solo `es_docente_o_administrador()`; `tasa_error` en 0..1 |
| `tablero_progreso_estudiantes()` | `returns table(usuario_id uuid, nombre_completo text, rol rol_usuario, grado smallint, lecciones_completadas int, total_lecciones int, porcentaje numeric, ultima_actividad_en timestamptz, meta_futura text)` | solo `es_docente_o_administrador()` |

RLS (activado en todas las tablas; políticas con convención `<tabla>_<accion>[_<alcance>]` en español, p. ej. `cursos_leer_publicados` (anon), `cursos_leer_publicados_o_personal` (authenticated), `cursos_personal_insertar`/`_actualizar`/`_eliminar`, `perfiles_leer_propio_o_personal`, `perfiles_actualizar_propio`, `inscripciones_insertar_propia`, `aulas_docente_eliminar`, `miembros_aula_leer`):

- Contenido (`cursos`, `modulos`, `lecciones`, `actividades`, `preguntas`, `opciones_pregunta`): lectura para cualquiera si `cursos.publicado` es `true`; docentes y administradores ven también los borradores y son los únicos que escriben. Una sola política `SELECT` por rol, y el ayudante va envuelto en `(select privado.es_docente_o_administrador())` para evaluarse una vez por consulta. En `opciones_pregunta`, `es_correcta` no tiene privilegio `SELECT` para `anon` ni `authenticated`.
- `perfiles`: cada usuario lee y actualiza el suyo (`nombre_completo`, `grado`, `cargo`, `especialidad`, `meta_futura`, sin poder cambiar `rol`); docentes y administradores leen todos.
- `inscripciones`, `progreso_lecciones`: cada usuario lee e inserta lo suyo; docentes y administradores leen todo. `progreso_lecciones.completado_en` no se puede enviar desde el cliente: siempre es `now()`.
- `intentos_actividad`, `respuestas_intento`: cada usuario lee lo suyo y docentes/administradores leen todo; las escrituras solo se hacen mediante `enviar_intento_actividad` y `calificar_intento`.
- `aulas` / `miembros_aula`: el docente gestiona las suyas (`privado.es_docente_del_aula`); el miembro ve las suyas (`privado.es_miembro_del_aula`).
- Privilegios por defecto: `0003_seguridad.sql` quita los que la imagen de Supabase concede a `anon`/`authenticated` sobre objetos nuevos de `public`, y el `EXECUTE` a `PUBLIC` en funciones nuevas de `postgres`. Toda tabla o función nueva nace cerrada: cada migración debe activar RLS y conceder explícitamente lo necesario (y revocar `EXECUTE` a `public` si corre como `supabase_admin`).
- Dueño de los objetos: las migraciones corren como `supabase_admin`, pero al final `supabase/init/zz-ciberfamilias.sh` pasa tablas, vistas, funciones y tipos de `public` y `privado` a `postgres`, el usuario de Studio y postgres-meta (`postgres` tiene `BYPASSRLS`).
- GoTrue exige contraseñas de al menos 8 caracteres (`GOTRUE_PASSWORD_MIN_LENGTH`), igual que la validación de la app. `ENABLE_EMAIL_AUTOCONFIRM=true` es solo para desarrollo.

Usuarios demo (los crea `seed-users.sh` enviando `nombre_completo`, `rol` y `grado` en `raw_user_meta_data`):

| Correo | Contraseña | Rol (`rol_usuario`) |
| --- | --- | --- |
| `docente@ciberfamilias.local` | `Docente123!` | `docente` |
| `estudiante@ciberfamilias.local` | `Estudiante123!` | `estudiante` (grado 11) |
| `padre@ciberfamilias.local` | `Padre123!` | `acudiente` |

## 7. Contrato backend → frontend

Los DTOs están en `web/src/domain/types.ts`. El frontend **solo** importa de `@/domain/types`, `@/server/services/*` y `@/server/actions/*`.

Servicios (funciones async, solo servidor, `import 'server-only'`):

| Módulo | Función | Devuelve |
| --- | --- | --- |
| `@/server/services/auth` | `getCurrentUser()` | `Profile \| null` |
| `@/server/services/auth` | `requireUser()` | `Profile` (redirige a `/login` si no hay sesión) |
| `@/server/services/auth` | `requireStaff()` | `Profile` (redirige a `/` si no es docente/admin) |
| `@/server/services/courses` | `listCourses()` | `CourseSummary[]` (caché Valkey 5 min) |
| `@/server/services/courses` | `getCourseBySlug(slug)` | `CourseDetail \| null` (incluye `enrolled` y lecciones completadas del usuario) |
| `@/server/services/courses` | `getLesson(courseSlug, lessonSlug)` | `LessonDetail \| null` |
| `@/server/services/progress` | `getMyProgress()` | `MyProgress` |
| `@/server/services/dashboard` | `getDashboard()` | `TeacherDashboard` (exige staff) |
| `@/server/services/courses` | `getCourseMetadata(slug)`, `getLessonMetadata(courseSlug, lessonSlug)` | título y descripción para `generateMetadata` (sin cookies, desde la caché) |
| `@/server/services/auth` | `sanitizeNextPath(next)` | ruta interna segura para redirigir tras el login (evita redirecciones abiertas) |

Casos de uso que solo invocan las Server Actions (no los llama la UI directamente):

| Módulo | Función | Qué hace |
| --- | --- | --- |
| `@/server/services/auth` | `signInWithPassword`, `signUpWithPassword`, `signOut` | autenticación con GoTrue; límite por IP y por correo; traduce errores a `DomainError` |
| `@/server/services/progress` | `enrollInCourse`, `completeLesson` | inscripción idempotente; completar comprueba que la lección pertenece al curso |
| `@/server/services/profile` | `updateMyProfile` | actualiza el perfil propio (límite 10/min); lee el rol de la BD y solo guarda sus campos: estudiante → `grade`, `futureGoal`; docente/admin → `position`, `specialty` |
| `@/server/services/activities` | `submitAttempt`, `rateMyAttempt` | envío al RPC `enviar_intento_actividad` (límite 20/min por usuario) y calificación 1–5 (`calificar_intento`) |

Server Actions (`'use server'`, compatibles con `useActionState` cuando reciben `FormData`):

| Módulo | Acción | Firma |
| --- | --- | --- |
| `@/server/actions/auth` | `signInAction` | `(prev: ActionResult<null> \| null, form: FormData) => Promise<ActionResult<null>>` — campos `email`, `password`, `next?`; redirige al terminar |
| `@/server/actions/auth` | `signUpAction` | igual, campos `fullName`, `email`, `password`, `role` (`student`\|`guardian`), `grade?` |
| `@/server/actions/profile` | `updateProfileAction` | igual, campos `fullName`, `grade?`, `position?`, `specialty?`, `futureGoal?`; no redirige |
| `@/server/actions/auth` | `signOutAction` | `() => Promise<void>` |
| `@/server/actions/courses` | `enrollAction` | `(courseId: string, courseSlug: string) => Promise<ActionResult<null>>` |
| `@/server/actions/courses` | `completeLessonAction` | `(lessonId: string, courseSlug: string, lessonSlug: string) => Promise<ActionResult<null>>` |
| `@/server/actions/activities` | `submitAttemptAction` | `(input: SubmitAttemptInput) => Promise<ActionResult<AttemptResult>>` (rate limit 20/min por usuario) |
| `@/server/actions/activities` | `rateAttemptAction` | `(attemptId: string, rating: number) => Promise<ActionResult<null>>` |

Route handlers: `GET /api/health` → `{ status: 'ok' \| 'degraded', supabase: boolean, valkey: boolean }`.

Las acciones validan la entrada con **zod** y nunca lanzan errores al cliente: devuelven `ActionResult` con un mensaje en español.

## 8. Patrones

- **Capas:** `actions`/`app` → `services` (casos de uso) → `repositories` (Supabase) → BD. Los mappers (`web/src/server/mappers/*`) traducen las filas y enums en español (`snake_case`) de la BD a los DTOs de dominio en inglés (`camelCase` en `@/domain/types`).
- **Cache-aside** con Valkey para lecturas públicas y estables (catálogo). La caché es opcional: si Valkey cae, se lee de la BD (degradación elegante) y `/api/health` reporta `degraded`.
- **Rate limiting** con ventana fija en Valkey (`INCR` + `EXPIRE`).
- **Seguridad en profundidad:** RLS en la BD + verificación de rol en servicios + validación zod en acciones.
- **Server Components por defecto**; `'use client'` solo para interactividad (juegos, formularios).
- **Sin secretos en el cliente:** solo variables `NEXT_PUBLIC_*` llegan al navegador.
- Textos de interfaz en **español**.
