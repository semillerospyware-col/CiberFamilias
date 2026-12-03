#!/bin/sh
# Aplica el modelo de CiberFamilias en el primer arranque de la base de datos (volumen vacío).
#
# La imagen supabase/postgres ejecuta los archivos de /docker-entrypoint-initdb.d en orden alfabético:
# primero migrate.sh (esquemas propios de Supabase: auth, storage, roles…) y después este script ("zz-").
# Corre como supabase_admin (superusuario) porque crea un trigger sobre auth.users.
set -eu

export PGHOST="${POSTGRES_HOST:-/var/run/postgresql}"
export PGPORT="${POSTGRES_PORT:-5432}"
export PGDATABASE="${POSTGRES_DB:-postgres}"
export PGPASSWORD="${POSTGRES_PASSWORD:-}"

run() {
  echo "ciberfamilias: aplicando $1"
  psql -v ON_ERROR_STOP=1 --no-password --no-psqlrc -U supabase_admin -f "$1"
}

for sql in /ciberfamilias/migrations/*.sql; do
  [ -e "$sql" ] && run "$sql"
done

for sql in /ciberfamilias/seed/*.sql; do
  [ -e "$sql" ] && run "$sql"
done

echo "ciberfamilias: base de datos lista"
