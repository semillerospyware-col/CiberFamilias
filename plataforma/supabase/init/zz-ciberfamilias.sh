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

# Propietario final: postgres. Las migraciones corren como supabase_admin (hace falta para el trigger
# sobre auth.users), pero Studio y postgres-meta se conectan como postgres y no podrían modificar objetos
# ajenos. postgres tiene BYPASSRLS, así que las funciones security definer siguen leyendo sin RLS.
# Equivale a utils/reassign-owner.sh del self-hosting oficial, limitado a public y privado.
echo "ciberfamilias: asignando los objetos de public y privado a postgres"
psql -v ON_ERROR_STOP=1 --no-password --no-psqlrc -U supabase_admin <<'SQL'
do $$
declare
  r record;
begin
  for r in
    select c.oid::regclass as objeto,
           case c.relkind when 'v' then 'view' when 'm' then 'materialized view'
                          when 'f' then 'foreign table' else 'table' end as clase
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname in ('public', 'privado')
      and c.relkind in ('r', 'p', 'v', 'm', 'f')
      and c.relowner = 'supabase_admin'::regrole
  loop
    execute format('alter %s %s owner to postgres', r.clase, r.objeto);
  end loop;

  -- secuencias sueltas (las de columnas identity/serial cambian junto con su tabla)
  for r in
    select c.oid::regclass as objeto
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname in ('public', 'privado')
      and c.relkind = 'S'
      and c.relowner = 'supabase_admin'::regrole
      and not exists (select 1 from pg_depend d where d.objid = c.oid and d.deptype in ('a', 'i'))
  loop
    execute format('alter sequence %s owner to postgres', r.objeto);
  end loop;

  for r in
    select p.oid::regprocedure as objeto,
           case p.prokind when 'p' then 'procedure' when 'a' then 'aggregate' else 'function' end as clase
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('public', 'privado')
      and p.proowner = 'supabase_admin'::regrole
  loop
    execute format('alter %s %s owner to postgres', r.clase, r.objeto);
  end loop;

  -- tipos propios (enums y dominios; los tipos fila de las tablas cambian con ellas)
  for r in
    select t.oid::regtype as objeto
    from pg_type t
    join pg_namespace n on n.oid = t.typnamespace
    where n.nspname in ('public', 'privado')
      and t.typtype in ('e', 'd')
      and t.typowner = 'supabase_admin'::regrole
  loop
    execute format('alter type %s owner to postgres', r.objeto);
  end loop;

  alter schema privado owner to postgres;
end
$$;
SQL

echo "ciberfamilias: base de datos lista"
