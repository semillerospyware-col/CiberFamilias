import "server-only";
import { assertNoError } from "@/server/errors";
import type { AppSupabaseClient } from "@/server/supabase/server";

/** Contenido de una lección. */
export async function findLessonContentById(client: AppSupabaseClient, lessonId: string) {
  const { data, error } = await client
    .from("lecciones")
    .select("id, slug, titulo, contenido_md, url_video, minutos_estimados")
    .eq("id", lessonId)
    .maybeSingle();
  assertNoError("lessons.findLessonContentById", error);
  return data;
}
export type LessonContentRow = NonNullable<Awaited<ReturnType<typeof findLessonContentById>>>;

/**
 * Primera actividad de la lección con preguntas y opciones.
 * De `opciones_pregunta` solo se piden columnas legibles por el cliente (nunca `es_correcta`).
 */
export async function findActivityForLesson(client: AppSupabaseClient, lessonId: string) {
  const { data, error } = await client
    .from("actividades")
    .select(
      "id, tipo, titulo, instrucciones, configuracion, puntaje_aprobacion, posicion, preguntas(id, posicion, enunciado, concepto, opciones_pregunta(id, pregunta_id, posicion, texto))",
    )
    .eq("leccion_id", lessonId)
    .order("posicion", { ascending: true })
    .limit(1)
    .maybeSingle();
  assertNoError("lessons.findActivityForLesson", error);
  return data;
}
export type ActivityRow = NonNullable<Awaited<ReturnType<typeof findActivityForLesson>>>;
