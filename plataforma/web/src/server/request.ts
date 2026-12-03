import "server-only";
import { headers } from "next/headers";

/**
 * IP del cliente para rate limiting. Se toma el primer valor de `x-forwarded-for`
 * (lo fija el proxy inverso), luego `x-real-ip`. No es una identidad fiable:
 * solo sirve para frenar abusos.
 */
export async function getClientIp(): Promise<string> {
  const list = await headers();
  const forwarded = list.get("x-forwarded-for");
  const first = forwarded?.split(",")[0]?.trim();
  if (first) return first.slice(0, 64);
  const real = list.get("x-real-ip")?.trim();
  return real ? real.slice(0, 64) : "unknown";
}

/** Origen ficticio: solo sirve para que `URL` resuelva rutas relativas y detectar saltos de host. */
const INTERNAL_ORIGIN = "http://ciberfamilias.invalid";

/**
 * Devuelve una ruta interna segura para redirigir tras el login (evita open redirects).
 * Debe empezar por "/" y, al resolverla como lo haría el navegador, seguir en el mismo origen:
 * así se rechazan "//evil.com", "/\evil.com" y variantes con tabuladores o saltos de línea
 * (los navegadores los eliminan, convirtiendo "/<TAB>/evil.com" en "//evil.com").
 */
export function safeRedirectPath(next: string | null | undefined, fallback: string): string {
  if (!next) return fallback;
  const value = next.trim();
  // Sin caracteres de control ni barras invertidas (el navegador trata "\" como "/").
  if (!value.startsWith("/") || /[\u0000-\u001F\u007F\\]/.test(value)) return fallback;
  let url: URL;
  try {
    url = new URL(value, INTERNAL_ORIGIN);
  } catch {
    return fallback;
  }
  if (url.origin !== INTERNAL_ORIGIN) return fallback;
  const path = `${url.pathname}${url.search}${url.hash}`;
  // La normalización de "." y ".." puede producir "//host" (p. ej. "/a/../..//evil.com").
  return path.startsWith("//") ? fallback : path;
}
