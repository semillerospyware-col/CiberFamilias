import "server-only";
import { assertNoError } from "@/server/errors";
import type { AppSupabaseClient } from "@/server/supabase/server";

const UNIQUE_VIOLATION = "23505";

function isUniqueViolation(error: { code?: string } | null): boolean {
  return error?.code === UNIQUE_VIOLATION;
}

export async function isEnrolled(client: AppSupabaseClient, userId: string, courseId: string): Promise<boolean> {
  const { data, error } = await client
    .from("inscripciones")
    .select("curso_id")
    .eq("usuario_id", userId)
    .eq("curso_id", courseId)
    .maybeSingle();
  assertNoError("progress.isEnrolled", error);
  return data !== null;
}

/** Inscribe al usuario; si ya estaba inscrito no hace nada. */
export async function insertEnrollment(client: AppSupabaseClient, userId: string, courseId: string): Promise<void> {
  const { error } = await client.from("inscripciones").insert({ usuario_id: userId, curso_id: courseId });
  if (isUniqueViolation(error)) return;
  assertNoError("progress.insertEnrollment", error);
}

/** Ids de lecciones completadas por el usuario dentro del conjunto dado. */
export async function listCompletedLessonIds(
  client: AppSupabaseClient,
  userId: string,
  lessonIds: string[],
): Promise<Set<string>> {
  if (lessonIds.length === 0) return new Set();
  const { data, error } = await client
    .from("progreso_lecciones")
    .select("leccion_id")
    .eq("usuario_id", userId)
    .in("leccion_id", lessonIds);
  assertNoError("progress.listCompletedLessonIds", error);
  return new Set((data ?? []).map((row) => row.leccion_id));
}

/**
 * Marca la lección como completada. Es un "upsert" de solo inserción: si ya existía
 * se conserva la fecha original (RLS solo permite insertar filas propias, no actualizarlas).
 */
export async function insertLessonProgress(client: AppSupabaseClient, userId: string, lessonId: string): Promise<void> {
  const { error } = await client.from("progreso_lecciones").insert({ usuario_id: userId, leccion_id: lessonId });
  if (isUniqueViolation(error)) return;
  assertNoError("progress.insertLessonProgress", error);
}

/** Vista `mi_progreso_cursos` (security_invoker): solo cursos inscritos del usuario actual. */
export async function listMyCourseProgress(client: AppSupabaseClient) {
  const { data, error } = await client
    .from("mi_progreso_cursos")
    .select("curso_id, lecciones_completadas, total_lecciones, porcentaje, curso_slug, curso_titulo");
  assertNoError("progress.listMyCourseProgress", error);
  return data ?? [];
}
export type MyCourseProgressRow = Awaited<ReturnType<typeof listMyCourseProgress>>[number];
