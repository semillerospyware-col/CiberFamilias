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
- La calificación de actividades se hace **en la base de datos** (RPC `submit_activity_attempt`), nunca en el cliente: el cliente no puede leer qué opción es la correcta.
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

Tipos enumerados:

- `user_role`: `student`, `guardian`, `teacher`, `admin`
- `course_audience`: `students`, `guardians`
- `activity_type`: `quiz`, `true_false`, `word_search`

Tablas (todas con `id uuid primary key default gen_random_uuid()` salvo las de clave compuesta; `created_at timestamptz default now()`):

| Tabla | Columnas clave |
| --- | --- |
| `profiles` | `id uuid PK → auth.users(id) on delete cascade`, `full_name text not null`, `role user_role not null default 'student'`, `grade smallint null check (grade in (10,11))`, `created_at`, `updated_at` |
| `classrooms` | `id`, `name text`, `code char(7) unique` (código de clase), `teacher_id → profiles`, `created_at` |
| `classroom_members` | `classroom_id → classrooms`, `user_id → profiles`, `joined_at`; PK compuesta |
| `courses` | `id`, `slug text unique`, `title`, `summary`, `description`, `audience course_audience`, `position int`, `is_published bool default true`, `created_by → profiles null`, `created_at`, `updated_at` |
| `modules` | `id`, `course_id → courses on delete cascade`, `position int`, `title`, `summary`; `unique(course_id, position)` |
| `lessons` | `id`, `module_id → modules on delete cascade`, `position int`, `slug text`, `title`, `content_md text`, `video_url text null`, `estimated_minutes int default 5`; `unique(module_id, position)`; slug único por curso (constraint o índice vía función/trigger) |
| `activities` | `id`, `lesson_id → lessons on delete cascade`, `type activity_type`, `title`, `instructions`, `config jsonb default '{}'` (p. ej. `{"words":["PHISHING",...],"grid_size":12}` para `word_search`), `passing_score int default 60`, `position int` |
| `questions` | `id`, `activity_id → activities on delete cascade`, `position int`, `prompt text`, `explanation text`, `concept text` (etiqueta para detectar falencias) |
| `question_options` | `id`, `question_id → questions on delete cascade`, `position int`, `label text`, `is_correct bool` — **`is_correct` NO es legible por `anon`/`authenticated`** (privilegios por columna) |
| `enrollments` | `user_id → profiles`, `course_id → courses`, `enrolled_at`, `completed_at null`; PK compuesta |
| `lesson_progress` | `user_id`, `lesson_id`, `completed_at`; PK compuesta |
| `activity_attempts` | `id`, `user_id`, `activity_id`, `score int 0..100`, `correct_count int`, `total_count int`, `duration_seconds int`, `rating smallint null 1..5`, `created_at` |
| `attempt_answers` | `attempt_id → activity_attempts on delete cascade`, `question_id`, `option_id null`, `is_correct bool`; PK (`attempt_id`,`question_id`) |

Índices en todas las FK y en `activity_attempts(activity_id)`, `activity_attempts(user_id, created_at desc)`.

Funciones y vistas (contrato con el backend):

| Objeto | Firma | Descripción |
| --- | --- | --- |
| `is_staff()` | `returns boolean` | `true` si el `auth.uid()` tiene rol `teacher` o `admin` |
| trigger `handle_new_user` | en `auth.users` insert | crea `profiles` con `full_name`, `grade` y `role` desde `raw_user_meta_data` (solo acepta `student` o `guardian`; cualquier otro valor → `student`) |
| `my_course_progress` | vista `security_invoker` | `course_id, completed_lessons, total_lessons, percent` del usuario actual (solo cursos inscritos) |
| `submit_activity_attempt(p_activity_id uuid, p_answers jsonb, p_duration_seconds int)` | `returns jsonb`, `security definer` | `p_answers` = `{"answers":[{"question_id":"…","option_id":"…"}], "found_words":["…"]}`. Califica en la BD, inserta intento y respuestas. Devuelve `{"attempt_id","score","correct_count","total_count","passed","feedback":[{"question_id","correct","correct_option_id","explanation"}]}`. Para `word_search`, el puntaje = palabras válidas encontradas ÷ total de `config.words` |
| `rate_attempt(p_attempt_id uuid, p_rating int)` | `returns void` | el dueño califica su intento (1–5) |
| `dashboard_overview()` | `returns table(students int, guardians int, active_last_7d int, avg_progress numeric, avg_score numeric)` | solo staff |
| `dashboard_activity_stats()` | `returns table(activity_id uuid, title text, course_title text, type activity_type, attempts int, avg_score numeric, avg_rating numeric)` | solo staff |
| `dashboard_concept_stats()` | `returns table(concept text, answers int, error_rate numeric)` | solo staff; `error_rate` en 0..1 |
| `dashboard_student_progress()` | `returns table(user_id uuid, full_name text, role user_role, grade smallint, completed_lessons int, total_lessons int, percent numeric, last_activity_at timestamptz)` | solo staff |

Además, un trigger marca `enrollments.completed_at` cuando el usuario completa todas las lecciones del curso.

RLS (activado en todas las tablas):

- Contenido (`courses`, `modules`, `lessons`, `activities`, `questions`, `question_options`): lectura para cualquiera si el curso está publicado; escritura solo `is_staff()`.
- `profiles`: cada usuario lee y actualiza el suyo (sin poder cambiar `role`); staff lee todos.
- `enrollments`, `lesson_progress`, `activity_attempts`, `attempt_answers`: cada usuario lee e inserta lo suyo; staff lee todo.
- `classrooms`/`classroom_members`: el docente gestiona los suyos; el miembro ve los suyos.

Usuarios demo (los crea `seed-users.sh`):

| Correo | Contraseña | Rol |
| --- | --- | --- |
| `docente@ciberfamilias.local` | `Docente123!` | teacher |
| `estudiante@ciberfamilias.local` | `Estudiante123!` | student (grado 11) |
| `padre@ciberfamilias.local` | `Padre123!` | guardian |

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
| `@/server/services/activities` | `submitAttempt`, `rateMyAttempt` | envío al RPC `submit_activity_attempt` (límite 20/min por usuario) y calificación 1–5 |

Server Actions (`'use server'`, compatibles con `useActionState` cuando reciben `FormData`):

| Módulo | Acción | Firma |
| --- | --- | --- |
| `@/server/actions/auth` | `signInAction` | `(prev: ActionResult<null> \| null, form: FormData) => Promise<ActionResult<null>>` — campos `email`, `password`, `next?`; redirige al terminar |
| `@/server/actions/auth` | `signUpAction` | igual, campos `fullName`, `email`, `password`, `role` (`student`\|`guardian`), `grade?` |
| `@/server/actions/auth` | `signOutAction` | `() => Promise<void>` |
| `@/server/actions/courses` | `enrollAction` | `(courseId: string, courseSlug: string) => Promise<ActionResult<null>>` |
| `@/server/actions/courses` | `completeLessonAction` | `(lessonId: string, courseSlug: string, lessonSlug: string) => Promise<ActionResult<null>>` |
| `@/server/actions/activities` | `submitAttemptAction` | `(input: SubmitAttemptInput) => Promise<ActionResult<AttemptResult>>` (rate limit 20/min por usuario) |
| `@/server/actions/activities` | `rateAttemptAction` | `(attemptId: string, rating: number) => Promise<ActionResult<null>>` |

Route handlers: `GET /api/health` → `{ status: 'ok' \| 'degraded', supabase: boolean, valkey: boolean }`.

Las acciones validan la entrada con **zod** y nunca lanzan errores al cliente: devuelven `ActionResult` con un mensaje en español.

## 8. Patrones

- **Capas:** `actions`/`app` → `services` (casos de uso) → `repositories` (Supabase) → BD. Los mappers convierten `snake_case` a DTOs `camelCase`.
- **Cache-aside** con Valkey para lecturas públicas y estables (catálogo). La caché es opcional: si Valkey cae, se lee de la BD (degradación elegante) y `/api/health` reporta `degraded`.
- **Rate limiting** con ventana fija en Valkey (`INCR` + `EXPIRE`).
- **Seguridad en profundidad:** RLS en la BD + verificación de rol en servicios + validación zod en acciones.
- **Server Components por defecto**; `'use client'` solo para interactividad (juegos, formularios).
- **Sin secretos en el cliente:** solo variables `NEXT_PUBLIC_*` llegan al navegador.
- Textos de interfaz en **español**.
