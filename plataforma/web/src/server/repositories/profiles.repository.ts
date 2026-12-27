import "server-only";
import { assertNoError } from "@/server/errors";
import type { Database } from "@/server/supabase/database.types";
import type { AppSupabaseClient } from "@/server/supabase/server";

export async function findProfileById(client: AppSupabaseClient, userId: string) {
  const { data, error } = await client
    .from("perfiles")
    .select("id, nombre_completo, rol, grado, cargo, especialidad, meta_futura")
    .eq("id", userId)
    .maybeSingle();
  assertNoError("profiles.findProfileById", error);
  return data;
}

export type ProfileChanges = Pick<
  Database["public"]["Tables"]["perfiles"]["Update"],
  "nombre_completo" | "grado" | "cargo" | "especialidad" | "meta_futura"
>;

/** Actualiza el perfil propio (RLS solo deja tocar la fila del usuario). `false` si no había fila. */
export async function updateProfileById(
  client: AppSupabaseClient,
  userId: string,
  changes: ProfileChanges,
): Promise<boolean> {
  const { data, error } = await client.from("perfiles").update(changes).eq("id", userId).select("id").maybeSingle();
  assertNoError("profiles.updateProfileById", error);
  return data !== null;
}

export type ProfileRow = NonNullable<Awaited<ReturnType<typeof findProfileById>>>;
