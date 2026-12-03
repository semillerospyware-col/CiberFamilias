# Modelo de datos

Base de datos relacional en PostgreSQL 17 (Supabase), esquema `public`. La definición está en `supabase/migrations/`:

| Archivo | Contenido |
| --- | --- |
| `0001_esquema.sql` | enums, tablas, claves, índices y restricciones |
| `0002_funciones.sql` | triggers, funciones de calificación y del dashboard, vista de progreso |
| `0003_seguridad.sql` | RLS, privilegios por columna y permisos de ejecución |
| `../seed/seed.sql` | contenido: 2 rutas, 19 módulos, 21 lecciones, 18 actividades, 49 preguntas |

## Diagrama entidad-relación

```mermaid
erDiagram
    AUTH_USERS ||--|| PROFILES : "1 a 1"
    PROFILES ||--o{ CLASSROOMS : "docente de"
    CLASSROOMS ||--o{ CLASSROOM_MEMBERS : tiene
    PROFILES ||--o{ CLASSROOM_MEMBERS : "pertenece a"
    PROFILES |o--o{ COURSES : "creado por"
    COURSES ||--o{ MODULES : contiene
    MODULES ||--o{ LESSONS : contiene
    LESSONS ||--o{ ACTIVITIES : tiene
    ACTIVITIES ||--o{ QUESTIONS : tiene
    QUESTIONS ||--o{ QUESTION_OPTIONS : tiene
    PROFILES ||--o{ ENROLLMENTS : "se inscribe"
    COURSES ||--o{ ENROLLMENTS : recibe
    PROFILES ||--o{ LESSON_PROGRESS : completa
    LESSONS ||--o{ LESSON_PROGRESS : "completada en"
    PROFILES ||--o{ ACTIVITY_ATTEMPTS : juega
    ACTIVITIES ||--o{ ACTIVITY_ATTEMPTS : recibe
    ACTIVITY_ATTEMPTS ||--o{ ATTEMPT_ANSWERS : registra
    QUESTIONS ||--o{ ATTEMPT_ANSWERS : "respondida en"
    QUESTION_OPTIONS |o--o{ ATTEMPT_ANSWERS : elegida

    PROFILES { uuid id PK "= auth.users.id" text full_name user_role role smallint grade "10 u 11, solo estudiantes" }
    COURSES { uuid id PK text slug UK text title course_audience audience boolean is_published }
    MODULES { uuid id PK uuid course_id FK int position }
    LESSONS { uuid id PK uuid module_id FK text slug "único por curso" text content_md text video_url int estimated_minutes }
    ACTIVITIES { uuid id PK uuid lesson_id FK activity_type type jsonb config "word_search: words, grid_size" int passing_score }
    QUESTIONS { uuid id PK uuid activity_id FK text prompt text explanation text concept "alimenta las falencias" }
    QUESTION_OPTIONS { uuid id PK uuid question_id FK text label boolean is_correct "oculta a los clientes" }
    ENROLLMENTS { uuid user_id PK uuid course_id PK timestamptz completed_at }
    LESSON_PROGRESS { uuid user_id PK uuid lesson_id PK timestamptz completed_at }
    ACTIVITY_ATTEMPTS { uuid id PK uuid user_id FK uuid activity_id FK int score "0-100" int duration_seconds smallint rating "1-5" }
    ATTEMPT_ANSWERS { uuid attempt_id PK uuid question_id PK uuid option_id FK boolean is_correct }
```

Todas las claves foráneas borran en cascada, salvo `courses.created_by` y `attempt_answers.option_id` (`set null`), para no perder historial.

## Enums

- `user_role`: `student`, `guardian`, `teacher`, `admin`.
- `course_audience`: `students`, `guardians`.
- `activity_type`: `quiz`, `true_false`, `word_search`.

## Funciones

| Función | Tipo | Qué hace |
| --- | --- | --- |
| `handle_new_user()` | trigger en `auth.users` | crea el perfil; el registro solo acepta `student` o `guardian` y valida el grado |
| `prevent_role_change()` | trigger | un usuario no puede cambiar su propio rol (solo `service_role`/staff) |
| `handle_lesson_completed()` | trigger | marca `enrollments.completed_at` al completar la última lección |
| `ensure_lesson_slug_unique()`, `ensure_module_move_keeps_slugs()` | trigger | slug de lección único dentro de cada curso |
| `submit_activity_attempt(activity_id, answers, duration)` | RPC `security definer` | califica en la base y guarda el intento con sus respuestas; devuelve puntaje y retroalimentación (ADR-0004) |
| `rate_attempt(attempt_id, rating)` | RPC | calificación de 1 a 5 estrellas, solo del dueño del intento |
| `dashboard_overview()`, `dashboard_activity_stats()`, `dashboard_concept_stats()`, `dashboard_student_progress()` | RPC | indicadores del panel docente; error `42501` si no es staff |
| `is_staff()`, `is_classroom_teacher()`, `is_classroom_member()` | apoyo de RLS | |
| `my_course_progress` | vista (`security_invoker`) | avance del usuario por curso, en 0–100 |

Errores de dominio: `P0002` (no existe), `22023` (datos inválidos), `42501` (sin permiso). El backend los traduce en `server/errors.ts`.

## Seguridad (RLS)

- **Contenido** (`courses` → `question_options`): `anon` y `authenticated` leen solo lo publicado; el staff ve también los borradores.
- **`question_options.is_correct`**: sin privilegio de lectura para los clientes; `select *` falla y hay que listar las columnas.
- **Datos personales** (`profiles`, `enrollments`, `lesson_progress`, `activity_attempts`, `attempt_answers`): cada usuario ve y edita solo lo suyo; el staff lo lee todo.
- **Intentos**: no se pueden insertar directamente, solo con `submit_activity_attempt`.

## Pruebas

`supabase/tests/01_rls_rpc.sql` cubre el trigger de perfiles, la RLS por rol, los privilegios por columna, la calificación de los tres tipos de juego, los códigos de error y los dashboards. Corre dentro de una transacción con `ROLLBACK` y no deja datos:

```bash
docker compose exec -T db psql -U postgres -d postgres -v ON_ERROR_STOP=1 < supabase/tests/01_rls_rpc.sql
```

Cada prueba imprime `OK: …`; la primera que falla aborta con `FALLO: …` y un código de salida distinto de 0.
