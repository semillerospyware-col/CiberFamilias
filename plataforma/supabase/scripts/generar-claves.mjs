#!/usr/bin/env node
// Genera los secretos de desarrollo de Supabase y crea plataforma/.env a partir de .env.example.
//
//   node supabase/scripts/generar-claves.mjs            → crea .env si no existe
//   node supabase/scripts/generar-claves.mjs --forzar   → lo reescribe con secretos nuevos
//
// Firma ANON_KEY y SERVICE_ROLE_KEY con HS256 usando JWT_SECRET (sin dependencias).
// Si cambias las claves con la base de datos ya creada, ejecuta `docker compose down -v` y vuelve a levantar.
import { randomBytes, createHmac } from "node:crypto";
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const raiz = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const ejemplo = join(raiz, ".env.example");
const destino = join(raiz, ".env");
const forzar = process.argv.includes("--forzar");

if (existsSync(destino) && !forzar) {
  console.log(".env ya existe; usa --forzar para regenerarlo.");
  process.exit(0);
}

const b64url = (buf) => Buffer.from(buf).toString("base64url");
const secreto = (bytes) => randomBytes(bytes).toString("base64url");

function firmar(payload, clave) {
  const cabecera = b64url(JSON.stringify({ alg: "HS256", typ: "JWT" }));
  const cuerpo = b64url(JSON.stringify(payload));
  const firma = createHmac("sha256", clave).update(`${cabecera}.${cuerpo}`).digest("base64url");
  return `${cabecera}.${cuerpo}.${firma}`;
}

const jwtSecret = secreto(48);
const ahora = Math.floor(Date.now() / 1000);
const diezAnios = ahora + 10 * 365 * 24 * 3600;
const valores = {
  POSTGRES_PASSWORD: secreto(24),
  JWT_SECRET: jwtSecret,
  ANON_KEY: firmar({ role: "anon", iss: "supabase", iat: ahora, exp: diezAnios }, jwtSecret),
  SERVICE_ROLE_KEY: firmar({ role: "service_role", iss: "supabase", iat: ahora, exp: diezAnios }, jwtSecret),
  DASHBOARD_PASSWORD: secreto(18),
  PG_META_CRYPTO_KEY: secreto(32),
};

const salida = readFileSync(ejemplo, "utf8")
  .split(/\r?\n/)
  .map((linea) => {
    const m = linea.match(/^([A-Z0-9_]+)=/);
    return m && m[1] in valores ? `${m[1]}=${valores[m[1]]}` : linea;
  })
  .join("\n");

writeFileSync(destino, salida);
console.log(`.env creado en ${destino}`);
