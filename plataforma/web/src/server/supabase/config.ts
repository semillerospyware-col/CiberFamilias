/**
 * Constantes compartidas por los clientes de Supabase. También las usa src/proxy.ts,
 * por eso este módulo NO importa "server-only", zod ni APIs de next/headers.
 */
export const AUTH_COOKIE_NAME = "sb-ciberfamilias-auth-token";

/**
 * Opciones de la cookie de sesión (ADR-0003). La app no usa cliente de Supabase en el navegador, así que la
 * cookie es httpOnly: un XSS no puede robar el token. `secure` se activa cuando la app se sirve por HTTPS.
 */
export const AUTH_COOKIE_OPTIONS = {
  name: AUTH_COOKIE_NAME,
  httpOnly: true,
  sameSite: "lax",
  path: "/",
  secure: (process.env.APP_URL ?? "").startsWith("https://"),
} as const;

/**
 * Configuración mínima para el proxy (lectura directa de process.env, sin validación zod).
 * Devuelve null si faltan variables: el proxy deja pasar la petición sin refrescar la sesión.
 */
export function readProxySupabaseConfig(): { url: string; anonKey: string } | null {
  const url = (process.env.SUPABASE_INTERNAL_URL || process.env.NEXT_PUBLIC_SUPABASE_URL || "").trim();
  const anonKey = (process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY || "").trim();
  if (!url || !anonKey) return null;
  return { url: url.replace(/\/+$/, ""), anonKey };
}
