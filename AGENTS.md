# AGENTS.md — Guía para agentes en CiberFamilias

Plataforma web gamificada de aprendizaje en ciberseguridad para estudiantes de grado 10.° y 11.° y sus acudientes, con tablero analítico para docentes (*Semillero Spyware*).

---

## 1. Mapa del repositorio y fuentes de verdad

- **`plataforma/`** — **MVP implementado y activo** (código fuente real).
  - [`plataforma/ARQUITECTURA.md`](plataforma/ARQUITECTURA.md): **contrato principal entre capas** (infra, BD, backend y frontend). Si cambias el esquema, una RPC, un servicio o una variable de entorno, actualiza este archivo en el mismo cambio.
  - [`plataforma/docs/modelo-datos.md`](plataforma/docs/modelo-datos.md): diagrama ER y detalle de tablas, restricciones y RLS.
  - [`plataforma/docs/design-spec.md`](plataforma/docs/design-spec.md): guía visual basada en Geist (`nextjs.org`).
  - [`plataforma/docs/adr/`](plataforma/docs/adr): decisiones de arquitectura (Supabase autohospedado, Valkey, Server Actions, calificación en BD).
- **`docs/`** — Documentación inicial de la fase de análisis y diseño (visión, casos de uso, diagramas UML propuestos). Sirve como contexto funcional, **no** como especificación técnica del código actual en `plataforma/`.

---

## 2. Stack y arquitectura del MVP

```text
Navegador ──HTTP──▶ web (Next.js 16, React 19, Tailwind 4 · :3000)
                      ├──HTTP──▶ api-gw (Envoy · :8000) ──▶ auth (GoTrue) / rest (PostgREST) ──▶ db (Postgres 17 · :54322)
                      └──RESP──▶ valkey (Valkey 8 · :6379, caché y rate limiting)
```

- **Gestor de paquetes:** `pnpm` (en `plataforma/web/`). No usar `npm` ni `yarn`.
- **El navegador no habla directo con Supabase:** toda sesión pasa por Server Actions y cookies `httpOnly` (`@supabase/ssr`, cookie `sb-ciberfamilias-auth-token`).
- **Next.js 16:** usa `cacheComponents: true`, React Compiler y `src/proxy.ts` (en Next 16 reemplaza a `middleware.ts`). Antes de usar APIs de caché, rutas dinámicas o `cookies()`/`headers()`, consulta `plataforma/web/node_modules/next/dist/docs/`. No elimines el bloque autogenerado de `plataforma/web/AGENTS.md`.

---

## 3. Fronteras entre capas (`plataforma/web/src/`)

Respeta estrictamente la dirección de dependencias:

```text
app/ & components/  ──▶  server/actions/*, server/services/*, domain/types.ts
                              │
                              ▼
                         server/repositories/*  +  server/mappers/*  +  server/cache/valkey.ts
                              │
                              ▼
                         server/supabase/{server,admin}.ts  ──▶  Supabase (PostgREST / GoTrue)
```

- **UI (`app/**`, `components/**`):**
  - Server Components por defecto; `'use client'` únicamente para interactividad (juegos, formularios, controles con estado).
  - **Prohibido** importar desde `@/server/repositories/*`, `@/server/mappers/*`, `@/server/cache/*` o `@/server/supabase/*` en páginas o componentes.
- **Traducción de idioma en la frontera (`server/mappers/*`):**
  - La base de datos está **100 % en español** (`snake_case`).
  - Los DTOs de `@/domain/types.ts`, servicios y componentes mantienen identificadores en **inglés** (`camelCase`: `Role`, `Audience`, `ActivityType`, `CourseDetail`, etc.).
  - Toda conversión `perfiles`/`cursos`/enums en español ↔ DTOs en inglés vive en `src/server/mappers/` (ver `enums.mapper.ts`).
- **Server Actions (`server/actions/*`):**
  - Validan toda entrada con `zod`.
  - Nunca lanzan errores sin capturar hacia el cliente: devuelven `ActionResult<T>` con mensajes claros en **español**.
- **Cliente administrativo (`server/supabase/admin.ts`):**
  - Usa `SUPABASE_SERVICE_ROLE_KEY` (salta RLS). Reservado para tareas internas de servidor; jamás exponer la clave ni datos sin filtrar al cliente.
- **Valkey (`server/cache/valkey.ts`):**
  - La caché es opcional (*cache-aside*): si Valkey cae, la app debe degradar con elegancia leyendo de Postgres y reportando `degraded` en `GET /api/health`.

---

## 4. Reglas de Base de Datos (`plataforma/supabase/`)

1. **Idioma y formato:**
   - Todos los objetos del esquema `public` (tablas, columnas, tipos enumerados y sus valores, funciones, parámetros `p_*`, variables `v_*`, vistas, triggers, índices, políticas RLS y claves JSON internas) van en **español**, `snake_case`, **sin tildes ni `ñ`** (`posicion`, `configuracion`, `tamano_cuadricula`, `calificacion`).
   - Nombres de tablas en **plural** (`perfiles`, `aulas`, `miembros_aula`, `cursos`, `modulos`, `lecciones`, `actividades`, `preguntas`, `opciones_pregunta`, `inscripciones`, `progreso_lecciones`, `intentos_actividad`, `respuestas_intento`).
   - Enums: `rol_usuario` (`estudiante`, `acudiente`, `docente`, `administrador`), `audiencia_curso` (`estudiantes`, `acudientes`), `tipo_actividad` (`cuestionario`, `verdadero_falso`, `sopa_letras`).
2. **Restricciones e índices explícitos:**
   - Declarar siempre las restricciones **a nivel de tabla** con nombre explícito (nunca anónimas en línea):
     - `pk_<tabla>` — clave primaria
     - `fk_<tabla>_<columna>` — clave foránea
     - `uq_<tabla>_<columnas>` — unicidad
     - `ck_<tabla>_<columna|regla>` — verificación (`check`)
   - Índices: `idx_<tabla>_<columnas>` (crear índice para toda FK no cubierta por PK/UNIQUE).
   - Triggers: `trg_<tabla>_<accion>`.
3. **Seguridad y calificación:**
   - Activar RLS en toda tabla nueva y definir permisos explícitos en `0003_seguridad.sql`. Las tablas y funciones nuevas de `public` nacen **sin** privilegios para `anon`/`authenticated` (se quitaron los privilegios por defecto de la imagen); si una migración corre como `supabase_admin`, revoca también `EXECUTE` a `public` en sus funciones.
   - Los ayudantes de RLS van en el esquema `privado` (no expuesto por PostgREST), no en `public`. En las políticas, envuelve los que no dependen de la fila en `(select …)` y deja una sola política permisiva por rol y acción.
   - Toda función `security definer` debe fijar `set search_path = public, pg_temp`.
   - `opciones_pregunta.es_correcta` **no** tiene permiso `SELECT` para `anon`/`authenticated`: en consultas PostgREST sobre `opciones_pregunta` lista siempre las columnas (`id, pregunta_id, posicion, texto`), nunca `*`.
   - La calificación de juegos ocurre en Postgres mediante `enviar_intento_actividad`, nunca en el navegador.
4. **Sincronización al cambiar el esquema:**
   - Actualizar en conjunto: `migrations/*.sql`, `seed/seed.sql`, `tests/01_rls_rpc.sql`, `web/src/server/supabase/database.types.ts`, repositorios/mappers afectados, `plataforma/ARQUITECTURA.md` y `plataforma/docs/modelo-datos.md`.

---

## 5. Interfaz y estilo visual

- Todo texto visible para el usuario (etiquetas, botones, estados vacíos, metadatos SEO, mensajes de validación y error) va en **español**.
- Seguir [`plataforma/docs/design-spec.md`](plataforma/docs/design-spec.md): estética minimalista Geist, superficies planas, bordes `1px` (`gray-400`), tipografía Geist Sans / Geist Mono, sin gradientes decorativos y anillos de foco accesibles (`focus-visible`).

---

## 6. Convenciones de archivos y Git

- **Finales de línea LF (`\n`) y UTF-8 sin BOM** en todo el repositorio (`.gitattributes` fuerza `eol=lf`). En Windows, ten especial cuidado al editar scripts `.sh` (`plataforma/supabase/init/`, `plataforma/supabase/scripts/`), ya que `CRLF` rompe su ejecución dentro de los contenedores Linux.
- No versionar secretos: `plataforma/.env` y `plataforma/web/.env.local` se generan localmente.

---

## 7. Comandos de desarrollo y verificación

### Verificación rápida del código web (desde `plataforma/web`)
```bash
pnpm exec tsc --noEmit
pnpm lint
pnpm build
```

### Entorno completo con Docker (desde `plataforma/`)
```bash
# Primera vez: generar secretos en plataforma/.env
node supabase/scripts/generar-claves.mjs

# Levantar todos los servicios
docker compose up -d --build

# Si cambiaste supabase/migrations o supabase/seed (solo corren con volumen vacío):
docker compose down -v
docker compose up -d --build
```

### Pruebas SQL de RLS y RPC (con `db` y `auth` arriba, desde `plataforma/`)
```bash
docker compose exec -T db psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 < supabase/tests/01_rls_rpc.sql
```
