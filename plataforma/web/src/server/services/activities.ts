import "server-only";
import type { AttemptResult } from "@/domain/types";
import { rateLimit } from "@/server/cache/valkey";
import { RateLimitError, UnauthorizedError } from "@/server/errors";
import { toAttemptResult } from "@/server/mappers/progress.mapper";
import { rateAttempt, submitActivityAttempt } from "@/server/repositories/attempts.repository";
import { getAuthContext } from "./auth";

/** Rate limit de envíos de intentos (ARQUITECTURA.md §7): 20 por minuto y usuario. */
const ATTEMPT_LIMIT = 20;
const ATTEMPT_WINDOW_SECONDS = 60;

/** Entrada ya validada por la Server Action (zod). */
export interface ValidatedAttempt {
  activityId: string;
  answers: { questionId: string; optionId: string }[];
  foundWords: string[];
  durationSeconds: number;
}

async function requireSession(message: string) {
  const auth = await getAuthContext();
  if (!auth.user) throw new UnauthorizedError(message);
  return { supabase: auth.supabase, userId: auth.user.id };
}

/**
 * Envía un intento. La calificación ocurre en la BD (RPC `submit_activity_attempt`):
 * el cliente nunca recibe `is_correct` antes de enviar.
 */
export async function submitAttempt(input: ValidatedAttempt): Promise<AttemptResult> {
  const { supabase, userId } = await requireSession("Inicia sesión para guardar tus resultados.");

  const limit = await rateLimit(`attempt:${userId}`, ATTEMPT_LIMIT, ATTEMPT_WINDOW_SECONDS);
  if (!limit.allowed) {
    throw new RateLimitError("Enviaste demasiados intentos seguidos. Espera un minuto e inténtalo de nuevo.");
  }

  // Una respuesta por pregunta (si se repite, gana la última).
  const answers = [...new Map(input.answers.map((answer) => [answer.questionId, answer.optionId])).entries()].map(
    ([questionId, optionId]) => ({ question_id: questionId, option_id: optionId }),
  );

  const raw = await submitActivityAttempt(supabase, {
    activityId: input.activityId,
    answers,
    foundWords: input.foundWords,
    durationSeconds: input.durationSeconds,
  });
  return toAttemptResult(raw);
}

/** El dueño califica su intento de 1 a 5 (RPC `rate_attempt`, que verifica la propiedad). */
export async function rateMyAttempt(attemptId: string, rating: number): Promise<void> {
  const { supabase } = await requireSession("Inicia sesión para calificar la actividad.");
  await rateAttempt(supabase, attemptId, rating);
}
