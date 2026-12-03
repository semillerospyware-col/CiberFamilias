import "server-only";
import { assertNoError } from "@/server/errors";
import type { AppSupabaseClient } from "@/server/supabase/server";

/** Contenido de una lección. */
export async function findLessonContentById(client: AppSupabaseClient, lessonId: string) {
  const { data, error } = await client
    .from("lessons")
    .select("id, slug, title, content_md, video_url, estimated_minutes")
    .eq("id", lessonId)
    .maybeSingle();
  assertNoError("lessons.findLessonContentById", error);
  return data;
}
export type LessonContentRow = NonNullable<Awaited<ReturnType<typeof findLessonContentById>>>;

/**
 * Primera actividad de la lección con preguntas y opciones.
 * De `question_options` solo se piden columnas legibles por el cliente (nunca `is_correct`).
 */
export async function findActivityForLesson(client: AppSupabaseClient, lessonId: string) {
  const { data, error } = await client
    .from("activities")
    .select(
      "id, type, title, instructions, config, passing_score, position, questions(id, position, prompt, concept, question_options(id, question_id, position, label))",
    )
    .eq("lesson_id", lessonId)
    .order("position", { ascending: true })
    .limit(1)
    .maybeSingle();
  assertNoError("lessons.findActivityForLesson", error);
  return data;
}
export type ActivityRow = NonNullable<Awaited<ReturnType<typeof findActivityForLesson>>>;
