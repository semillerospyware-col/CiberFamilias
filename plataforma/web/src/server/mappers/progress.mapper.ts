import "server-only";
import type { AttemptResult, CourseProgress, RecentAttempt } from "@/domain/types";
import { z } from "zod";
import type { RecentAttemptRow } from "@/server/repositories/attempts.repository";
import type { MyCourseProgressRow } from "@/server/repositories/progress.repository";

export function toCourseProgress(
  row: MyCourseProgressRow,
  course: { slug: string; titulo: string } | undefined,
): CourseProgress {
  return {
    courseId: row.curso_id,
    courseSlug: course?.slug ?? row.curso_slug ?? "",
    courseTitle: course?.titulo ?? row.curso_titulo ?? "Curso",
    completedLessons: Number(row.lecciones_completadas ?? 0),
    totalLessons: Number(row.total_lecciones ?? 0),
    percent: roundTo(Number(row.porcentaje ?? 0), 0),
  };
}

export function toRecentAttempt(row: RecentAttemptRow): RecentAttempt {
  return {
    attemptId: row.id,
    activityTitle: row.actividades?.titulo ?? "Actividad",
    score: Number(row.puntaje),
    createdAt: row.creado_en,
  };
}

export function average(values: number[]): number | null {
  if (values.length === 0) return null;
  return roundTo(values.reduce((sum, value) => sum + value, 0) / values.length, 1);
}

export function roundTo(value: number, decimals: number): number {
  if (!Number.isFinite(value)) return 0;
  const factor = 10 ** decimals;
  return Math.round(value * factor) / factor;
}

/** Forma del JSON que devuelve la RPC `enviar_intento_actividad` (ARQUITECTURA.md §6). */
const attemptRpcSchema = z.object({
  intento_id: z.string(),
  puntaje: z.coerce.number(),
  correctas: z.coerce.number(),
  total: z.coerce.number(),
  aprobado: z.boolean(),
  retroalimentacion: z
    .array(
      z.object({
        pregunta_id: z.string(),
        correcta: z.boolean(),
        opcion_correcta_id: z.string().nullable().optional(),
        explicacion: z.string().nullable().optional(),
      }),
    )
    .nullable()
    .optional(),
});

/** Valida y convierte la respuesta de la RPC. Lanza si no tiene la forma acordada. */
export function toAttemptResult(raw: unknown): AttemptResult {
  const data = attemptRpcSchema.parse(raw);
  return {
    attemptId: data.intento_id,
    score: data.puntaje,
    correctCount: data.correctas,
    totalCount: data.total,
    passed: data.aprobado,
    feedback: (data.retroalimentacion ?? []).map((item) => ({
      questionId: item.pregunta_id,
      correct: item.correcta,
      correctOptionId: item.opcion_correcta_id ?? null,
      explanation: item.explicacion ?? null,
    })),
  };
}
