import "server-only";
import { assertNoError } from "@/server/errors";
import type { AppSupabaseClient } from "@/server/supabase/server";

const UNIQUE_VIOLATION = "23505";

function isUniqueViolation(error: { code?: string } | null): boolean {
  return error?.code === UNIQUE_VIOLATION;
}

export async function isEnrolled(client: AppSupabaseClient, userId: string, courseId: string): Promise<boolean> {
  const { data, error } = await client
    .from("enrollments")
    .select("course_id")
    .eq("user_id", userId)
    .eq("course_id", courseId)
    .maybeSingle();
  assertNoError("progress.isEnrolled", error);
  return data !== null;
}

/** Inscribe al usuario; si ya estaba inscrito no hace nada. */
export async function insertEnrollment(client: AppSupabaseClient, userId: string, courseId: string): Promise<void> {
  const { error } = await client.from("enrollments").insert({ user_id: userId, course_id: courseId });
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
    .from("lesson_progress")
    .select("lesson_id")
    .eq("user_id", userId)
    .in("lesson_id", lessonIds);
  assertNoError("progress.listCompletedLessonIds", error);
  return new Set((data ?? []).map((row) => row.lesson_id));
}

/**
 * Marca la lección como completada. Es un "upsert" de solo inserción: si ya existía
 * se conserva la fecha original (RLS solo permite insertar filas propias, no actualizarlas).
 */
export async function insertLessonProgress(client: AppSupabaseClient, userId: string, lessonId: string): Promise<void> {
  const { error } = await client.from("lesson_progress").insert({ user_id: userId, lesson_id: lessonId });
  if (isUniqueViolation(error)) return;
  assertNoError("progress.insertLessonProgress", error);
}

/** Vista `my_course_progress` (security_invoker): solo cursos inscritos del usuario actual. */
export async function listMyCourseProgress(client: AppSupabaseClient) {
  const { data, error } = await client
    .from("my_course_progress")
    .select("course_id, completed_lessons, total_lessons, percent");
  assertNoError("progress.listMyCourseProgress", error);
  return data ?? [];
}
export type MyCourseProgressRow = Awaited<ReturnType<typeof listMyCourseProgress>>[number];
