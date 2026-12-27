# Modelo de datos

Base de datos relacional en PostgreSQL 17 (Supabase), esquema `public`. Todos los identificadores propios están en **español** (`snake_case`, sin tildes ni `ñ`; solo se mantienen `id`, `slug` y los objetos de Supabase/Postgres como `auth.users`, `auth.uid()`, `raw_user_meta_data`, `anon`, `authenticated` y `service_role`). La definición está en `supabase/migrations/`:

| Archivo | Contenido |
| --- | --- |
| `0001_esquema.sql` | tipos enumerados, tablas, restricciones explícitas (`pk_`, `fk_`, `uq_`, `ck_`), índices (`idx_`) y triggers de esquema |
| `0002_funciones.sql` | triggers de negocio, funciones de calificación y del tablero docente, vista de progreso |
| `0003_seguridad.sql` | RLS, políticas en español, privilegios por columna y permisos de ejecución |
| `0004_datos_perfil.sql` | `cargo`, `especialidad` y `meta_futura` en `perfiles`; se puede aplicar sobre una base ya creada sin borrarla |
| `../seed/seed.sql` | contenido: 2 rutas, 19 módulos, 27 lecciones, 25 actividades, 120 preguntas (la Ruta Estudiantes se basa en el material del Semillero Spyware en Google Classroom; ver `docs/contenido-classroom/`) |

## Convención de nombres de restricciones e índices

Todas las restricciones se declaran a nivel de tabla con nombre explícito:

- `pk_<tabla>`: clave primaria
- `fk_<tabla>_<columna>`: clave foránea
- `uq_<tabla>_<columnas>`: unicidad
- `ck_<tabla>_<columna|regla>`: verificación (`check`)
- `idx_<tabla>_<columnas>`: índices

## Diagrama entidad-relación

```mermaid
erDiagram
    auth_users ||--|| perfiles : "1 a 1 (fk_perfiles_id)"
    perfiles ||--o{ aulas : "docente de (fk_aulas_docente_id)"
    aulas ||--o{ miembros_aula : "tiene (fk_miembros_aula_aula_id)"
    perfiles ||--o{ miembros_aula : "pertenece a (fk_miembros_aula_usuario_id)"
    perfiles |o--o{ cursos : "creado por (fk_cursos_creado_por)"
    cursos ||--o{ modulos : "contiene (fk_modulos_curso_id)"
    modulos ||--o{ lecciones : "contiene (fk_lecciones_modulo_id)"
    lecciones ||--o{ actividades : "tiene (fk_actividades_leccion_id)"
    actividades ||--o{ preguntas : "tiene (fk_preguntas_actividad_id)"
    preguntas ||--o{ opciones_pregunta : "tiene (fk_opciones_pregunta_pregunta_id)"
    perfiles ||--o{ inscripciones : "se inscribe (fk_inscripciones_usuario_id)"
    cursos ||--o{ inscripciones : "recibe (fk_inscripciones_curso_id)"
    perfiles ||--o{ progreso_lecciones : "completa (fk_progreso_lecciones_usuario_id)"
    lecciones ||--o{ progreso_lecciones : "completada en (fk_progreso_lecciones_leccion_id)"
    perfiles ||--o{ intentos_actividad : "realiza (fk_intentos_actividad_usuario_id)"
    actividades ||--o{ intentos_actividad : "recibe (fk_intentos_actividad_actividad_id)"
    intentos_actividad ||--o{ respuestas_intento : "registra (fk_respuestas_intento_intento_id)"
    preguntas ||--o{ respuestas_intento : "respondida en (fk_respuestas_intento_pregunta_id)"
    opciones_pregunta |o--o{ respuestas_intento : "elegida (fk_respuestas_intento_opcion_id)"

    auth_users {
        uuid id PK "auth.users"
    }
    perfiles {
        uuid id PK "pk_perfiles, fk_perfiles_id"
        text nombre_completo "ck_perfiles_nombre_completo"
        rol_usuario rol "estudiante, acudiente, docente, administrador"
        smallint grado "ck_perfiles_grado: 10 u 11"
        text cargo "docentes, ck_perfiles_cargo"
        text especialidad "docentes, ck_perfiles_especialidad"
        text meta_futura "estudiantes, ck_perfiles_meta_futura"
        timestamptz creado_en
        timestamptz actualizado_en
    }
    aulas {
        uuid id PK "pk_aulas"
        text nombre "ck_aulas_nombre"
        char7 codigo UK "uq_aulas_codigo, ck_aulas_codigo"
        uuid docente_id FK "fk_aulas_docente_id"
        timestamptz creado_en
    }
    miembros_aula {
        uuid aula_id PK "pk_miembros_aula, fk_miembros_aula_aula_id"
        uuid usuario_id PK "pk_miembros_aula, fk_miembros_aula_usuario_id"
        timestamptz unido_en
    }
    cursos {
        uuid id PK "pk_cursos"
        text slug UK "uq_cursos_slug, ck_cursos_slug"
        text titulo "ck_cursos_titulo"
        text resumen
        text descripcion
        audiencia_curso audiencia "estudiantes, acudientes"
        int posicion "ck_cursos_posicion"
        boolean publicado
        uuid creado_por FK "fk_cursos_creado_por"
        timestamptz creado_en
        timestamptz actualizado_en
    }
    modulos {
        uuid id PK "pk_modulos"
        uuid curso_id FK "fk_modulos_curso_id, uq_modulos_curso_id_posicion"
        int posicion "uq_modulos_curso_id_posicion, ck_modulos_posicion"
        text titulo "ck_modulos_titulo"
        text resumen
        timestamptz creado_en
    }
    lecciones {
        uuid id PK "pk_lecciones"
        uuid modulo_id FK "fk_lecciones_modulo_id, uq_lecciones_modulo_id_posicion"
        int posicion "uq_lecciones_modulo_id_posicion, ck_lecciones_posicion"
        text slug "ck_lecciones_slug, unico por curso via trigger"
        text titulo "ck_lecciones_titulo"
        text contenido_md
        text url_video "ck_lecciones_url_video"
        int minutos_estimados "ck_lecciones_minutos_estimados"
        timestamptz creado_en
    }
    actividades {
        uuid id PK "pk_actividades"
        uuid leccion_id FK "fk_actividades_leccion_id, uq_actividades_leccion_id_posicion"
        tipo_actividad tipo "cuestionario, verdadero_falso, sopa_letras"
        text titulo "ck_actividades_titulo"
        text instrucciones
        jsonb configuracion "ck_actividades_configuracion, ck_actividades_configuracion_sopa_letras"
        int puntaje_aprobacion "ck_actividades_puntaje_aprobacion: 0-100"
        int posicion "uq_actividades_leccion_id_posicion, ck_actividades_posicion"
        timestamptz creado_en
    }
    preguntas {
        uuid id PK "pk_preguntas"
        uuid actividad_id FK "fk_preguntas_actividad_id, uq_preguntas_actividad_id_posicion"
        int posicion "uq_preguntas_actividad_id_posicion, ck_preguntas_posicion"
        text enunciado "ck_preguntas_enunciado"
        text explicacion
        text concepto "alimenta las falencias"
        timestamptz creado_en
    }
    opciones_pregunta {
        uuid id PK "pk_opciones_pregunta"
        uuid pregunta_id FK "fk_opciones_pregunta_pregunta_id, uq_opciones_pregunta_pregunta_id_posicion"
        int posicion "uq_opciones_pregunta_pregunta_id_posicion, ck_opciones_pregunta_posicion"
        text texto "ck_opciones_pregunta_texto"
        boolean es_correcta "oculta a anon y authenticated"
    }
    inscripciones {
        uuid usuario_id PK "pk_inscripciones, fk_inscripciones_usuario_id"
        uuid curso_id PK "pk_inscripciones, fk_inscripciones_curso_id"
        timestamptz inscrito_en
        timestamptz completado_en
    }
    progreso_lecciones {
        uuid usuario_id PK "pk_progreso_lecciones, fk_progreso_lecciones_usuario_id"
        uuid leccion_id PK "pk_progreso_lecciones, fk_progreso_lecciones_leccion_id"
        timestamptz completado_en
    }
    intentos_actividad {
        uuid id PK "pk_intentos_actividad"
        uuid usuario_id FK "fk_intentos_actividad_usuario_id"
        uuid actividad_id FK "fk_intentos_actividad_actividad_id"
        int puntaje "ck_intentos_actividad_puntaje: 0-100"
        int correctas "ck_intentos_actividad_correctas, ck_intentos_actividad_conteos"
        int total "ck_intentos_actividad_total, ck_intentos_actividad_conteos"
        int duracion_segundos "ck_intentos_actividad_duracion_segundos: 0-14400"
        smallint calificacion "ck_intentos_actividad_calificacion: 1-5"
        timestamptz creado_en
    }
    respuestas_intento {
        uuid intento_id PK "pk_respuestas_intento, fk_respuestas_intento_intento_id"
        uuid pregunta_id PK "pk_respuestas_intento, fk_respuestas_intento_pregunta_id"
        uuid opcion_id FK "fk_respuestas_intento_opcion_id"
        boolean es_correcta
    }
```

Todas las claves foráneas borran en cascada (`on delete cascade`), salvo `fk_cursos_creado_por` (`cursos.creado_por`) y `fk_respuestas_intento_opcion_id` (`respuestas_intento.opcion_id`), que usan `on delete set null` para no perder contenido ni historial.

## Tablas, restricciones e índices

| Tabla | Clave primaria (`pk_`) | Claves foráneas (`fk_`) y únicas (`uq_`) | Verificaciones (`ck_`) e índices (`idx_`) |
| --- | --- | --- | --- |
| `perfiles` | `pk_perfiles (id)` | `fk_perfiles_id (id → auth.users.id)` | `ck_perfiles_nombre_completo`, `ck_perfiles_grado` (`10, 11`), `ck_perfiles_cargo` y `ck_perfiles_especialidad` (1..80), `ck_perfiles_meta_futura` (1..120), `idx_perfiles_rol` |
| `aulas` | `pk_aulas (id)` | `fk_aulas_docente_id (docente_id → perfiles.id)`, `uq_aulas_codigo (codigo)` | `ck_aulas_nombre`, `ck_aulas_codigo`, `idx_aulas_docente_id` |
| `miembros_aula` | `pk_miembros_aula (aula_id, usuario_id)` | `fk_miembros_aula_aula_id`, `fk_miembros_aula_usuario_id` | `idx_miembros_aula_usuario_id` |
| `cursos` | `pk_cursos (id)` | `fk_cursos_creado_por (creado_por → perfiles.id)`, `uq_cursos_slug (slug)` | `ck_cursos_slug`, `ck_cursos_titulo`, `ck_cursos_posicion`, `idx_cursos_creado_por`, `idx_cursos_audiencia_posicion` |
| `modulos` | `pk_modulos (id)` | `fk_modulos_curso_id (curso_id → cursos.id)`, `uq_modulos_curso_id_posicion (curso_id, posicion)` | `ck_modulos_posicion`, `ck_modulos_titulo` |
| `lecciones` | `pk_lecciones (id)` | `fk_lecciones_modulo_id (modulo_id → modulos.id)`, `uq_lecciones_modulo_id_posicion (modulo_id, posicion)` | `ck_lecciones_posicion`, `ck_lecciones_slug`, `ck_lecciones_titulo`, `ck_lecciones_url_video`, `ck_lecciones_minutos_estimados`, `idx_lecciones_slug` |
| `actividades` | `pk_actividades (id)` | `fk_actividades_leccion_id (leccion_id → lecciones.id)`, `uq_actividades_leccion_id_posicion (leccion_id, posicion)` | `ck_actividades_titulo`, `ck_actividades_configuracion`, `ck_actividades_puntaje_aprobacion`, `ck_actividades_posicion`, `ck_actividades_configuracion_sopa_letras` (`configuracion.palabras`, `tamano_cuadricula`) |
| `preguntas` | `pk_preguntas (id)` | `fk_preguntas_actividad_id (actividad_id → actividades.id)`, `uq_preguntas_actividad_id_posicion (actividad_id, posicion)` | `ck_preguntas_posicion`, `ck_preguntas_enunciado`, `idx_preguntas_concepto` |
| `opciones_pregunta` | `pk_opciones_pregunta (id)` | `fk_opciones_pregunta_pregunta_id (pregunta_id → preguntas.id)`, `uq_opciones_pregunta_pregunta_id_posicion (pregunta_id, posicion)` | `ck_opciones_pregunta_posicion`, `ck_opciones_pregunta_texto` |
| `inscripciones` | `pk_inscripciones (usuario_id, curso_id)` | `fk_inscripciones_usuario_id`, `fk_inscripciones_curso_id` | `idx_inscripciones_curso_id` |
| `progreso_lecciones` | `pk_progreso_lecciones (usuario_id, leccion_id)` | `fk_progreso_lecciones_usuario_id`, `fk_progreso_lecciones_leccion_id` | `idx_progreso_lecciones_leccion_id` |
| `intentos_actividad` | `pk_intentos_actividad (id)` | `fk_intentos_actividad_usuario_id`, `fk_intentos_actividad_actividad_id` | `ck_intentos_actividad_puntaje`, `ck_intentos_actividad_correctas`, `ck_intentos_actividad_total`, `ck_intentos_actividad_conteos`, `ck_intentos_actividad_duracion_segundos`, `ck_intentos_actividad_calificacion`, `idx_intentos_actividad_actividad_id`, `idx_intentos_actividad_usuario_id_creado_en` |
| `respuestas_intento` | `pk_respuestas_intento (intento_id, pregunta_id)` | `fk_respuestas_intento_intento_id`, `fk_respuestas_intento_pregunta_id`, `fk_respuestas_intento_opcion_id` | `idx_respuestas_intento_pregunta_id`, `idx_respuestas_intento_opcion_id` |

## Tipos enumerados

- `rol_usuario`: `estudiante`, `acudiente`, `docente`, `administrador`.
- `audiencia_curso`: `estudiantes`, `acudientes`.
- `tipo_actividad`: `cuestionario`, `verdadero_falso`, `sopa_letras`.

## Funciones, vista y triggers

| Objeto | Tipo | Qué hace |
| --- | --- | --- |
| `crear_perfil_nuevo_usuario()` (`trg_auth_usuario_creado`) | trigger en `auth.users` | crea la fila en `perfiles` leyendo `nombre_completo`, `rol` y `grado` de `raw_user_meta_data`; el registro solo acepta `estudiante` o `acudiente` y valida el grado (`10` u `11`) |
| `impedir_cambio_rol()` (`trg_perfiles_impedir_cambio_rol`) | trigger en `perfiles` | un usuario `anon`/`authenticated` no puede cambiar `perfiles.rol` (solo `service_role`) |
| `procesar_leccion_completada()` (`trg_progreso_lecciones_completada`) | trigger en `progreso_lecciones` | asegura la inscripción y marca `inscripciones.completado_en` al completar la última lección del curso |
| `fijar_actualizado_en()` (`trg_perfiles_actualizado_en`, `trg_cursos_actualizado_en`) | trigger en `perfiles` y `cursos` | actualiza `actualizado_en` en cada `UPDATE` |
| `validar_slug_leccion_unico()` (`trg_lecciones_slug_unico_por_curso`), `validar_slugs_al_mover_modulo()` (`trg_modulos_mover_conserva_slugs`) | triggers en `lecciones` y `modulos` | garantizan que `lecciones.slug` sea único dentro de cada curso |
| `generar_codigo_aula()`, `normalizar_palabra(p_palabra)` | funciones auxiliares | código por defecto de `aulas.codigo` (7 caracteres) y normalización de palabras en `sopa_letras` |
| `enviar_intento_actividad(p_actividad_id, p_respuestas, p_duracion_segundos)` | RPC `security definer` | recibe `{"respuestas":[{"pregunta_id","opcion_id"}],"palabras_encontradas":[...]}`; califica en la base, guarda `intentos_actividad` y `respuestas_intento`, y devuelve `{"intento_id","puntaje","correctas","total","aprobado","retroalimentacion":[{"pregunta_id","correcta","opcion_correcta_id","explicacion"}]}` (ADR-0004) |
| `calificar_intento(p_intento_id, p_calificacion)` | RPC `security definer` | calificación de 1 a 5 estrellas en `intentos_actividad.calificacion`, solo del dueño del intento |
| `tablero_resumen()`, `tablero_estadisticas_actividades()`, `tablero_estadisticas_conceptos()`, `tablero_progreso_estudiantes()` | RPC `security definer` | indicadores del panel docente; error `42501` si no cumple `es_docente_o_administrador()` |
| `privado.es_docente_o_administrador()`, `privado.es_docente_del_aula(p_aula_id)`, `privado.es_miembro_del_aula(p_aula_id)` | apoyo de RLS (`security definer`, esquema `privado`, no expuesto por PostgREST) | verificación de rol y pertenencia a aulas sin recursión en políticas |
| `mi_progreso_cursos` | vista (`security_invoker`) | avance del usuario actual por curso inscrito (`curso_id, lecciones_completadas, total_lecciones, porcentaje, curso_slug, curso_titulo`), en 0–100 |

Errores de dominio: `P0002` (no existe), `22023` (datos inválidos), `42501` (sin permiso). El backend los traduce en `server/errors.ts`, y los mappers (`server/mappers/*`) convierten las filas en español a los DTOs en inglés de `domain/types.ts`.

## Seguridad (RLS)

Las políticas siguen la convención `<tabla>_<accion>[_<alcance>]` en español (p. ej. `cursos_leer_publicados`, `cursos_leer_publicados_o_personal`, `cursos_personal_insertar`, `perfiles_leer_propio_o_personal`, `perfiles_actualizar_propio`, `inscripciones_insertar_propia`, `aulas_docente_eliminar`, `miembros_aula_leer`):

- **Contenido** (`cursos` → `opciones_pregunta`): `anon` y `authenticated` leen solo cuando `cursos.publicado` es `true`; docentes y administradores ven y editan también los borradores. Hay una sola política `SELECT` por rol y el ayudante va como `(select privado.es_docente_o_administrador())`.
- **`opciones_pregunta.es_correcta`**: sin privilegio de lectura para `anon` ni `authenticated`; `select *` falla y hay que listar las columnas (`id, pregunta_id, posicion, texto`).
- **Datos personales** (`perfiles`, `inscripciones`, `progreso_lecciones`, `intentos_actividad`, `respuestas_intento`): cada usuario ve y edita solo lo suyo; docentes y administradores lo leen todo, incluida `perfiles.meta_futura` (el formulario se lo avisa al estudiante). `progreso_lecciones.completado_en` lo fija siempre la BD (`now()`).
- **Intentos**: no se pueden insertar directamente en `intentos_actividad` ni `respuestas_intento`, solo mediante `enviar_intento_actividad` (y la valoración con `calificar_intento`).
- **Objetos nuevos**: sin privilegios por defecto para `anon`/`authenticated` en `public`; cada migración concede lo suyo y activa RLS.
- **Dueño**: tablas, vistas, funciones y tipos de `public` y `privado` son de `postgres` (lo asigna `supabase/init/zz-ciberfamilias.sh` al final del arranque), para que Studio pueda editarlos.

## Pruebas

`supabase/tests/01_rls_rpc.sql` cubre el trigger de `perfiles`, la RLS por rol, los privilegios por columna (`es_correcta`), la calificación de los tres tipos de juego (`cuestionario`, `verdadero_falso`, `sopa_letras`), los códigos de error, las funciones `tablero_*` y el endurecimiento (dueños, privilegios por defecto, políticas sin duplicados y `completado_en` no editable). Corre dentro de una transacción con `ROLLBACK` y no deja datos:

```bash
docker compose exec -T db psql -U postgres -d postgres -v ON_ERROR_STOP=1 < supabase/tests/01_rls_rpc.sql
```

Cada prueba imprime `OK: …`; la primera que falla aborta con `FALLO: …` y un código de salida distinto de 0.
