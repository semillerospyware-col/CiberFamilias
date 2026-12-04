import "server-only";
import { assertNoError } from "@/server/errors";
import type { Json } from "@/server/supabase/database.types";
import type { AppSupabaseClient } from "@/server/supabase/server";

export async function listRecentAttempts(client: AppSupabaseClient, userId: string, limit: number) {
  const { data, error } = await client
    .from("intentos_actividad")
    .select("id, puntaje, creado_en, actividades(titulo)")
    .eq("usuario_id", userId)
    .order("creado_en", { ascending: false })
    .limit(limit);
  assertNoError("attempts.listRecentAttempts", error);
  return data ?? [];
}
export type RecentAttemptRow = Awaited<ReturnType<typeof listRecentAttempts>>[number];

/** Puntajes del usuario para calcular el promedio (PostgREST no expone agregados por defecto). */
export async function listScores(client: AppSupabaseClient, userId: string, limit = 1000): Promise<number[]> {
  const { data, error } = await client
    .from("intentos_actividad")
    .select("puntaje")
    .eq("usuario_id", userId)
    .order("creado_en", { ascending: false })
    .limit(limit);
  assertNoError("attempts.listScores", error);
  return (data ?? []).map((row) => Number(row.puntaje));
}

export interface SubmitAttemptParams {
  activityId: string;
  answers: { questionId: string; optionId: string }[];
  foundWords: string[];
  durationSeconds: number;
}

/** RPC `enviar_intento_actividad`: califica en la BD. Devuelve el JSON sin validar. */
export async function submitActivityAttempt(client: AppSupabaseClient, params: SubmitAttemptParams): Promise<Json> {
  const { data, error } = await client.rpc("enviar_intento_actividad", {
    p_actividad_id: params.activityId,
    p_respuestas: {
      respuestas: params.answers.map((answer) => ({
        pregunta_id: answer.questionId,
        opcion_id: answer.optionId,
      })),
      palabras_encontradas: params.foundWords,
    },
    p_duracion_segundos: params.durationSeconds,
  });
  assertNoError("attempts.submitActivityAttempt", error);
  return data as Json;
}

export async function rateAttempt(client: AppSupabaseClient, attemptId: string, rating: number): Promise<void> {
  const { error } = await client.rpc("calificar_intento", { p_intento_id: attemptId, p_calificacion: rating });
  assertNoError("attempts.rateAttempt", error);
}
