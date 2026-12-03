import { connection } from "next/server";
import { pingValkey } from "@/server/cache/valkey";
import { getEnv } from "@/server/env";

const SUPABASE_TIMEOUT_MS = 2_000;

async function checkSupabase(): Promise<boolean> {
  try {
    const env = getEnv();
    const response = await fetch(`${env.SUPABASE_INTERNAL_URL}/auth/v1/health`, {
      headers: { apikey: env.NEXT_PUBLIC_SUPABASE_ANON_KEY },
      cache: "no-store",
      signal: AbortSignal.timeout(SUPABASE_TIMEOUT_MS),
    });
    return response.ok;
  } catch {
    return false;
  }
}

/** GET /api/health → { status, supabase, valkey }. 200 si todo responde, 503 si está degradado. */
export async function GET() {
  // Siempre en tiempo de petición: nunca se prerenderiza ni se cachea.
  await connection();

  const [supabase, valkey] = await Promise.all([checkSupabase(), pingValkey()]);
  const status = supabase && valkey ? "ok" : "degraded";

  return Response.json(
    { status, supabase, valkey },
    {
      status: status === "ok" ? 200 : 503,
      headers: { "Cache-Control": "no-store, max-age=0" },
    },
  );
}
