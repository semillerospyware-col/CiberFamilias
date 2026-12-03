import "server-only";
import { createServerClient } from "@supabase/ssr";
import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import { cookies } from "next/headers";
import { getEnv } from "@/server/env";
import { AUTH_COOKIE_OPTIONS } from "./config";
import type { Database } from "./database.types";

export type AppSupabaseClient = SupabaseClient<Database>;

/**
 * Cliente de Supabase con la sesión del usuario (cookies httpOnly).
 * Crear uno por petición; nunca compartirlo entre peticiones.
 *
 * `setAll` falla cuando se invoca desde un Server Component (allí no se pueden
 * escribir cookies): se ignora porque src/proxy.ts ya refresca la sesión en cada petición.
 */
export async function createSupabaseServerClient(): Promise<AppSupabaseClient> {
  // Primero cookies(): marca la ruta como dinámica antes de validar el entorno, para que el prerender de
  // `next build` no falle cuando faltan variables (se resuelven en tiempo de petición).
  const cookieStore = await cookies();
  const env = getEnv();

  return createServerClient<Database>(env.SUPABASE_INTERNAL_URL, env.NEXT_PUBLIC_SUPABASE_ANON_KEY, {
    cookieOptions: AUTH_COOKIE_OPTIONS,
    cookies: {
      getAll() {
        return cookieStore.getAll();
      },
      setAll(cookiesToSet) {
        try {
          for (const { name, value, options } of cookiesToSet) {
            cookieStore.set(name, value, options);
          }
        } catch {
          // Llamado desde un Server Component: el proxy se encarga de persistir la sesión.
        }
      },
    },
  });
}

let publicClient: AppSupabaseClient | null = null;

/**
 * Cliente anónimo sin cookies para lecturas públicas (catálogo publicado).
 * No depende de la petición, así que puede reutilizarse y usarse dentro de cachés.
 */
export function getSupabasePublicClient(): AppSupabaseClient {
  if (publicClient) return publicClient;
  const env = getEnv();
  publicClient = createClient<Database>(env.SUPABASE_INTERNAL_URL, env.NEXT_PUBLIC_SUPABASE_ANON_KEY, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
  return publicClient;
}
