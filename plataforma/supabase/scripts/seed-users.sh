#!/bin/sh
# Crea los usuarios demo (ARQUITECTURA.md §6) con la API de administración de GoTrue y asigna el rol de docente.
# Idempotente: si un usuario ya existe, GoTrue responde 422 y se continúa.
# Corre en el contenedor `seed-users` (postgres:alpine: trae wget de busybox y psql).
set -eu

API="${SUPABASE_INTERNAL_URL:-http://api-gw:8000}"
KEY="${SERVICE_ROLE_KEY:?Falta SERVICE_ROLE_KEY}"

echo "seed-users: esperando a Auth en $API…"
i=0
until wget -q -O /dev/null --header "apikey: $KEY" "$API/auth/v1/health"; do
  i=$((i + 1))
  [ "$i" -gt 60 ] && { echo "seed-users: Auth no respondió"; exit 1; }
  sleep 2
done

crear() {
  email="$1"; password="$2"; metadata="$3"
  body="{\"email\":\"$email\",\"password\":\"$password\",\"email_confirm\":true,\"user_metadata\":$metadata}"
  if wget -q -O /dev/null \
      --header "apikey: $KEY" \
      --header "Authorization: Bearer $KEY" \
      --header "Content-Type: application/json" \
      --post-data "$body" "$API/auth/v1/admin/users"; then
    echo "seed-users: creado $email"
  else
    echo "seed-users: $email ya existía (o no se pudo crear); se continúa"
  fi
}

crear "docente@ciberfamilias.local" "Docente123!" '{"nombre_completo":"Docente Demo","rol":"estudiante"}'
crear "estudiante@ciberfamilias.local" "Estudiante123!" '{"nombre_completo":"Estudiante Demo","rol":"estudiante","grado":11}'
crear "padre@ciberfamilias.local" "Padre123!" '{"nombre_completo":"Padre Demo","rol":"acudiente"}'

# El registro nunca concede el rol de docente (lo impide crear_perfil_nuevo_usuario): se asigna aquí, con acceso directo a la BD.
export PGPASSWORD="${POSTGRES_PASSWORD:?Falta POSTGRES_PASSWORD}"
psql -h db -U supabase_admin -d postgres -v ON_ERROR_STOP=1 -c \
  "update public.perfiles set rol = 'docente', grado = null
     where id = (select id from auth.users where email = 'docente@ciberfamilias.local');"

echo "seed-users: listo"
