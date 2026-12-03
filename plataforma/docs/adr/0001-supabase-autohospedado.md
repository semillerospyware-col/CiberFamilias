# ADR-0001: Supabase autohospedado en Docker Compose

- **Estado:** aceptada
- **Fecha:** 2026-12-02

## Contexto

La plataforma necesita autenticación, una base de datos relacional con seguridad por fila y una API REST, todo levantable en el equipo de cualquier integrante del semillero con un solo comando. El usuario pidió Docker Compose con Next.js, Supabase y Valkey.

## Decisión

- Usar el compose oficial de autohospedaje de Supabase (`github.com/supabase/supabase`, carpeta `docker/`) recortado al MVP: `db` (supabase/postgres 17), `auth` (GoTrue), `rest` (PostgREST) y el gateway oficial **Envoy** en el puerto 8000.
- Studio y postgres-meta quedan en el perfil `studio`, para no gastar memoria si no se usan.
- Se quitan Realtime, Storage, Edge Functions, el pooler, imgproxy y los registros: el MVP no los usa.
- La configuración de Envoy y los scripts `roles.sql`, `jwt.sql` y `webhooks.sql` se copian sin cambios del self-host oficial.
- Las migraciones y el contenido semilla de CiberFamilias se aplican en el primer arranque con `supabase/init/zz-ciberfamilias.sh`, que corre después del `migrate.sh` de la imagen.
- Los secretos se generan por equipo con `supabase/scripts/generar-claves.mjs`; ningún secreto se versiona.

## Consecuencias

- Un solo `docker compose up -d --build` levanta todo, sin depender de la nube de Supabase.
- Las migraciones solo corren con el volumen vacío: para aplicar cambios de esquema en desarrollo se usa `docker compose down -v`. Cuando haya datos reales, se adoptará una herramienta de migraciones incremental (dbmate, que ya trae la imagen, o el CLI de Supabase).
- Actualizar Supabase significa comparar con el compose oficial y subir las versiones de imagen juntas.
