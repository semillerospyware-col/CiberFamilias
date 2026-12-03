import "server-only";
import { createClient } from "@supabase/supabase-js";
import { getEnv } from "@/server/env";
import type { AppSupabaseClient } from "./server";
import type { Database } from "./database.types";

/**
 * Cliente con service role: salta RLS. SOLO para tareas administrativas internas;
 * nunca usarlo en flujos de usuario ni devolver sus datos sin filtrar.
 * Devuelve `null` si SUPABASE_SERVICE_ROLE_KEY no está configurada.
 */
export function createSupabaseAdminClient(): AppSupabaseClient | null {
  const env = getEnv();
  if (!env.SUPABASE_SERVICE_ROLE_KEY) return null;
  return createClient<Database>(env.SUPABASE_INTERNAL_URL, env.SUPABASE_SERVICE_ROLE_KEY, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
}
