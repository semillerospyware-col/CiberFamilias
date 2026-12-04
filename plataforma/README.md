# Plataforma CiberFamilias (MVP de cursos)

Aplicación web de cursos de ciberseguridad para estudiantes de grado 10.° y 11.° y sus padres o cuidadores, con juegos (quiz, verdadero o falso, sopa de letras) y un dashboard para docentes.

- **Web:** Next.js 16 (App Router, Server Actions, React Compiler) + Tailwind CSS 4, con estilo inspirado en nextjs.org (sistema Geist).
- **Datos y autenticación:** Supabase autohospedado (Postgres 17, GoTrue, PostgREST y gateway Envoy).
- **Caché y límite de peticiones:** Valkey 8.
- **Orquestación:** Docker Compose. **Paquetes:** pnpm.

La arquitectura, los contratos entre capas y el modelo de datos están en [ARQUITECTURA.md](ARQUITECTURA.md). Las decisiones están en [docs/adr](docs/adr). El diseño en Figma: [CiberFamilias — Plataforma MVP](https://www.figma.com/design/AJwhhZEt7sk3LlEcltgKPP).

## Requisitos

- Docker Desktop (o Docker Engine) con Docker Compose v2.
- Node.js 22 o superior (para generar las claves y para desarrollar sin Docker).
- pnpm 11 (`corepack enable`).

## Levantar todo

```bash
cd plataforma
node supabase/scripts/generar-claves.mjs   # crea .env con secretos propios (solo la primera vez)
docker compose up -d --build
```

Al terminar:

| Servicio | URL |
| --- | --- |
| Aplicación | http://localhost:3000 |
| API de Supabase (gateway) | http://localhost:8000 |
| Estado de la app | http://localhost:3000/api/health |
| Postgres | `localhost:54322` (usuario `postgres`, contraseña en `.env`) |
| Studio (opcional) | `docker compose --profile studio up -d` → http://localhost:54323 |

En el primer arranque la base de datos aplica las migraciones y el contenido de los cursos, y el contenedor `seed-users` crea los usuarios demo:

| Correo | Contraseña | Rol (`rol_usuario`) |
| --- | --- | --- |
| `docente@ciberfamilias.local` | `Docente123!` | `docente` (ve `/docente`) |
| `estudiante@ciberfamilias.local` | `Estudiante123!` | `estudiante` (grado 11) |
| `padre@ciberfamilias.local` | `Padre123!` | `acudiente` (padre o cuidador) |

## Desarrollo

**Opción A: web en tu equipo** (recomendada, recarga más rápida):

```bash
docker compose up -d --scale web=0       # Supabase + Valkey
cd web
cp .env.local.example .env.local         # pega ANON_KEY de ../.env en NEXT_PUBLIC_SUPABASE_ANON_KEY
pnpm install
pnpm dev
```

**Opción B: web en Docker con recarga en caliente:**

```bash
docker compose -f docker-compose.yml -f compose.dev.yml up -d --build
```

Comandos útiles:

```bash
docker compose logs -f web db             # registros
docker compose ps                         # estado y salud de los servicios
docker compose down                       # detener
docker compose down -v                    # detener y BORRAR la base de datos (vuelve a aplicar migraciones y semilla)
cd web && pnpm lint && pnpm exec tsc --noEmit && pnpm build
```

Las migraciones solo se aplican con la base de datos vacía. Si cambias algo en `supabase/migrations` o `supabase/seed`, ejecuta `docker compose down -v` y vuelve a levantar.

## Estructura

```
plataforma/
├── docker-compose.yml        # db, auth, rest, api-gw, seed-users, valkey, web (+ meta y studio en el perfil studio)
├── compose.dev.yml           # override de desarrollo (pnpm dev con el código montado)
├── .env.example              # variables; .env se genera con supabase/scripts/generar-claves.mjs
├── ARQUITECTURA.md           # contrato entre capas, modelo de datos y patrones
├── docs/                     # guía visual, modelo de datos y ADR
├── supabase/
│   ├── api/envoy/            # gateway oficial de Supabase
│   ├── init/                 # scripts de arranque de Postgres (oficiales + zz-ciberfamilias.sh)
│   ├── migrations/           # esquema relacional, funciones, RLS
│   ├── seed/                 # contenido de las rutas Estudiantes y Padres
│   └── scripts/              # generar-claves.mjs, seed-users.sh
└── web/                      # Next.js
    └── src/
        ├── app/              # páginas y route handlers
        ├── components/       # UI, juegos, dashboard
        ├── domain/types.ts   # DTOs compartidos
        ├── server/           # env, clientes, caché, repositorios, mappers, servicios, actions
        └── proxy.ts          # refresco de sesión y rutas protegidas
```

## Seguridad

- Los secretos se generan por equipo y `.env` no se versiona.
- La seguridad de los datos vive en la base de datos (RLS); el navegador no puede leer las respuestas correctas (`opciones_pregunta.es_correcta`) y el puntaje se calcula en Postgres (`enviar_intento_actividad`).
- Los puertos de Postgres, Supabase y Valkey solo escuchan en `127.0.0.1`.
