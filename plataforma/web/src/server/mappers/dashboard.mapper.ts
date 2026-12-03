import "server-only";
import type { ActivityStat, ConceptStat, DashboardOverview, StudentProgressRow } from "@/domain/types";
import type {
  ActivityStatRow,
  ConceptStatRow,
  OverviewRow,
  StudentProgressDbRow,
} from "@/server/repositories/dashboard.repository";
import { roundTo } from "./progress.mapper";
import { toGrade } from "./profile.mapper";

/** `numeric` de Postgres puede llegar como número o cadena; null → valor por defecto. */
function num(value: number | string | null | undefined, fallback = 0): number {
  if (value === null || value === undefined) return fallback;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : fallback;
}

export function toDashboardOverview(row: OverviewRow | undefined): DashboardOverview {
  return {
    students: num(row?.students),
    guardians: num(row?.guardians),
    activeLast7d: num(row?.active_last_7d),
    avgProgress: roundTo(num(row?.avg_progress), 1),
    avgScore: roundTo(num(row?.avg_score), 1),
  };
}

export function toActivityStat(row: ActivityStatRow): ActivityStat {
  return {
    activityId: row.activity_id,
    title: row.title,
    courseTitle: row.course_title,
    type: row.type,
    attempts: num(row.attempts),
    avgScore: roundTo(num(row.avg_score), 1),
    avgRating: row.avg_rating === null || row.avg_rating === undefined ? null : roundTo(num(row.avg_rating), 1),
  };
}

export function toConceptStat(row: ConceptStatRow): ConceptStat {
  return {
    concept: row.concept,
    answers: num(row.answers),
    errorRate: Math.min(1, Math.max(0, roundTo(num(row.error_rate), 3))),
  };
}

export function toStudentProgressRow(row: StudentProgressDbRow): StudentProgressRow {
  return {
    userId: row.user_id,
    fullName: row.full_name,
    role: row.role,
    grade: toGrade(row.grade),
    completedLessons: num(row.completed_lessons),
    totalLessons: num(row.total_lessons),
    percent: roundTo(num(row.percent), 0),
    lastActivityAt: row.last_activity_at ?? null,
  };
}
