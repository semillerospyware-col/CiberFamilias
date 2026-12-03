import "server-only";
import { assertNoError } from "@/server/errors";
import type { Json } from "@/server/supabase/database.types";
import type { AppSupabaseClient } from "@/server/supabase/server";

export async function listRecentAttempts(client: AppSupabaseClient, userId: string, limit: number) {
  const { data, error } = await client
    .from("activity_attempts")
    .select("id, score, created_at, activities(title)")
    .eq("user_id", userId)
    .order("created_at", { ascending: false })
    .limit(limit);
  assertNoError("attempts.listRecentAttempts", error);
  return data ?? [];
}
export type RecentAttemptRow = Awaited<ReturnType<typeof listRecentAttempts>>[number];

/** Puntajes del usuario para calcular el promedio (PostgREST no expone agregados por defecto). */
export async function listScores(client: AppSupabaseClient, userId: string, limit = 1000): Promise<number[]> {
  const { data, error } = await client
    .from("activity_attempts")
    .select("score")
    .eq("user_id", userId)
    .order("created_at", { ascending: false })
    .limit(limit);
  assertNoError("attempts.listScores", error);
  return (data ?? []).map((row) => Number(row.score));
}

export interface SubmitAttemptParams {
  activityId: string;
  answers: { question_id: string; option_id: string }[];
  foundWords: string[];
  durationSeconds: number;
}

/** RPC `submit_activity_attempt`: califica en la BD. Devuelve el JSON sin validar. */
export async function submitActivityAttempt(client: AppSupabaseClient, params: SubmitAttemptParams): Promise<Json> {
  const { data, error } = await client.rpc("submit_activity_attempt", {
    p_activity_id: params.activityId,
    p_answers: { answers: params.answers, found_words: params.foundWords },
    p_duration_seconds: params.durationSeconds,
  });
  assertNoError("attempts.submitActivityAttempt", error);
  return data as Json;
}

export async function rateAttempt(client: AppSupabaseClient, attemptId: string, rating: number): Promise<void> {
  const { error } = await client.rpc("rate_attempt", { p_attempt_id: attemptId, p_rating: rating });
  assertNoError("attempts.rateAttempt", error);
}
