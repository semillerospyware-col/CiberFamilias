import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";
import { AUTH_COOKIE_NAME, AUTH_COOKIE_OPTIONS, readProxySupabaseConfig } from "@/server/supabase/config";
import type { Database } from "@/server/supabase/database.types";

/** Rutas que exigen sesión (comprobación optimista; los servicios vuelven a verificar). */
const PROTECTED_PREFIXES = ["/mi-progreso", "/perfil", "/docente"];

function isProtected(pathname: string): boolean {
  return PROTECTED_PREFIXES.some((prefix) => pathname === prefix || pathname.startsWith(`${prefix}/`));
}

function hasAuthCookie(request: NextRequest): boolean {
  // @supabase/ssr puede dividir la sesión en varias cookies: nombre, nombre.0, nombre.1…
  return request.cookies.getAll().some(({ name }) => name.startsWith(AUTH_COOKIE_NAME));
}

function redirectToLogin(request: NextRequest, response: NextResponse): NextResponse {
  const url = request.nextUrl.clone();
  url.pathname = "/login";
  url.search = "";
  url.searchParams.set("next", `${request.nextUrl.pathname}${request.nextUrl.search}`);
  const redirect = NextResponse.redirect(url);
  // Conserva las cookies que el refresco haya escrito (p. ej. al borrar una sesión inválida).
  for (const cookie of response.cookies.getAll()) redirect.cookies.set(cookie);
  redirect.headers.set("Cache-Control", "private, no-store");
  return redirect;
}

/**
 * Proxy (antes "middleware" en Next ≤ 15): refresca la sesión de Supabase en cada
 * petición para que los Server Components lean cookies vigentes, y protege rutas privadas.
 */
export async function proxy(request: NextRequest) {
  const { pathname } = request.nextUrl;

  // Sin cookie de sesión no hay nada que refrescar: evitamos llamar a GoTrue.
  if (!hasAuthCookie(request)) {
    return isProtected(pathname) ? redirectToLogin(request, NextResponse.next()) : NextResponse.next();
  }

  const config = readProxySupabaseConfig();
  if (!config) {
    console.error("[proxy] faltan NEXT_PUBLIC_SUPABASE_URL / NEXT_PUBLIC_SUPABASE_ANON_KEY");
    return NextResponse.next();
  }

  let response = NextResponse.next({ request });

  const supabase = createServerClient<Database>(config.url, config.anonKey, {
    cookieOptions: AUTH_COOKIE_OPTIONS,
    cookies: {
      getAll() {
        return request.cookies.getAll();
      },
      setAll(cookiesToSet, headers) {
        // 1) Actualiza la petición para que los Server Components vean la sesión nueva.
        for (const { name, value } of cookiesToSet) request.cookies.set(name, value);
        // 2) Recrea la respuesta con la petición actualizada y escribe las cookies al navegador.
        response = NextResponse.next({ request });
        for (const { name, value, options } of cookiesToSet) response.cookies.set(name, value, options);
        // 3) Cabeceras anti-caché que exige @supabase/ssr al escribir cookies de sesión.
        for (const [key, value] of Object.entries(headers ?? {})) response.headers.set(key, value);
      },
    },
  });

  // IMPORTANTE: nada entre createServerClient y getUser(); getUser valida el JWT con GoTrue
  // y dispara el refresco del token si caducó.
  let authenticated = false;
  try {
    const { data } = await supabase.auth.getUser();
    authenticated = Boolean(data.user);
  } catch (error) {
    console.error("[proxy] no se pudo validar la sesión", error);
  }

  if (!authenticated && isProtected(pathname)) {
    return redirectToLogin(request, response);
  }

  return response;
}

export const config = {
  matcher: [
    /*
     * Todas las rutas excepto:
     * - _next/static, _next/image (archivos estáticos y optimización de imágenes)
     * - api/health (sondeo de salud: no necesita sesión)
     * - favicon, robots, sitemap y archivos con extensión de imagen/fuente/etc.
     */
    "/((?!_next/static|_next/image|api/health|favicon.ico|robots.txt|sitemap.xml|.*\\.(?:svg|png|jpg|jpeg|gif|webp|avif|ico|css|js|map|txt|woff2?)$).*)",
  ],
};
