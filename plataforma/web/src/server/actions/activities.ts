"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import type { ActionResult, AttemptResult, SubmitAttemptInput } from "@/domain/types";
import { toActionError } from "@/server/errors";
import { rateMyAttempt, submitAttempt } from "@/server/services/activities";
import { parseInput, uuidSchema } from "@/server/validation";

const MAX_DURATION_SECONDS = 4 * 60 * 60;

const submitSchema = z.object({
  activityId: uuidSchema,
  answers: z
    .array(z.object({ questionId: uuidSchema, optionId: uuidSchema }))
    .max(200, { error: "Demasiadas respuestas." }),
  foundWords: z
    .array(z.string().trim().min(1).max(40))
    .max(100, { error: "Demasiadas palabras." })
    // Normaliza a mayúsculas sin duplicados (las palabras del juego se guardan en mayúsculas).
    .transform((words) => [...new Set(words.map((word) => word.toLocaleUpperCase("es")))]),
  durationSeconds: z
    .number({ error: "Duración inválida." })
    .transform((seconds) => Math.min(Math.max(Math.round(seconds), 0), MAX_DURATION_SECONDS)),
});

const rateSchema = z.object({
  attemptId: uuidSchema,
  rating: z
    .number({ error: "La calificación debe ser un número." })
    .int({ error: "La calificación debe ser un número entero." })
    .min(1, { error: "La calificación mínima es 1." })
    .max(5, { error: "La calificación máxima es 5." }),
});

/** Envía un intento: la calificación ocurre en la BD (RPC enviar_intento_actividad). */
export async function submitAttemptAction(input: SubmitAttemptInput): Promise<ActionResult<AttemptResult>> {
  try {
    const data = parseInput(submitSchema, input, "Las respuestas enviadas no son válidas.");
    const result = await submitAttempt(data);
    revalidatePath("/mi-progreso");
    return { ok: true, data: result };
  } catch (error) {
    return toActionError(error, "submitAttemptAction");
  }
}

/** El dueño califica su intento de 1 a 5 (RPC calificar_intento). */
export async function rateAttemptAction(attemptId: string, rating: number): Promise<ActionResult<null>> {
  try {
    const data = parseInput(rateSchema, { attemptId, rating }, "Calificación inválida.");
    await rateMyAttempt(data.attemptId, data.rating);
    return { ok: true, data: null };
  } catch (error) {
    return toActionError(error, "rateAttemptAction");
  }
}
