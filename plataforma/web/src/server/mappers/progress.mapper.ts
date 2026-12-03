import "server-only";
import type { AttemptResult, CourseProgress, RecentAttempt } from "@/domain/types";
import { z } from "zod";
import type { RecentAttemptRow } from "@/server/repositories/attempts.repository";
import type { MyCourseProgressRow } from "@/server/repositories/progress.repository";

export function toCourseProgress(
  row: MyCourseProgressRow,
  course: { slug: string; title: string } | undefined,
): CourseProgress {
  return {
    courseId: row.course_id,
    courseSlug: course?.slug ?? "",
    courseTitle: course?.title ?? "Curso",
    completedLessons: Number(row.completed_lessons ?? 0),
    totalLessons: Number(row.total_lessons ?? 0),
    percent: roundTo(Number(row.percent ?? 0), 0),
  };
}

export function toRecentAttempt(row: RecentAttemptRow): RecentAttempt {
  return {
    attemptId: row.id,
    activityTitle: row.activities?.title ?? "Actividad",
    score: Number(row.score),
    createdAt: row.created_at,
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

/** Forma del JSON que devuelve la RPC `submit_activity_attempt` (ARQUITECTURA.md §6). */
const attemptRpcSchema = z.object({
  attempt_id: z.string(),
  score: z.coerce.number(),
  correct_count: z.coerce.number(),
  total_count: z.coerce.number(),
  passed: z.boolean(),
  feedback: z
    .array(
      z.object({
        question_id: z.string(),
        correct: z.boolean(),
        correct_option_id: z.string().nullable().optional(),
        explanation: z.string().nullable().optional(),
      }),
    )
    .nullable()
    .optional(),
});

/** Valida y convierte la respuesta de la RPC. Lanza si no tiene la forma acordada. */
export function toAttemptResult(raw: unknown): AttemptResult {
  const data = attemptRpcSchema.parse(raw);
  return {
    attemptId: data.attempt_id,
    score: data.score,
    correctCount: data.correct_count,
    totalCount: data.total_count,
    passed: data.passed,
    feedback: (data.feedback ?? []).map((item) => ({
      questionId: item.question_id,
      correct: item.correct,
      correctOptionId: item.correct_option_id ?? null,
      explanation: item.explanation ?? null,
    })),
  };
}
