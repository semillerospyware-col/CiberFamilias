import "server-only";
import { assertNoError } from "@/server/errors";
import type { AppSupabaseClient } from "@/server/supabase/server";

export async function findProfileById(client: AppSupabaseClient, userId: string) {
  const { data, error } = await client
    .from("perfiles")
    .select("id, nombre_completo, rol, grado")
    .eq("id", userId)
    .maybeSingle();
  assertNoError("profiles.findProfileById", error);
  return data;
}
export type ProfileRow = NonNullable<Awaited<ReturnType<typeof findProfileById>>>;
