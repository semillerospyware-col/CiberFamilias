import "server-only";
import type { ActivityStat, ConceptStat, DashboardOverview, StudentProgressRow } from "@/domain/types";
import type {
  ActivityStatRow,
  ConceptStatRow,
  OverviewRow,
  StudentProgressDbRow,
} from "@/server/repositories/dashboard.repository";
import { toActivityType, toRole } from "./enums.mapper";
import { toGrade } from "./profile.mapper";
import { roundTo } from "./progress.mapper";

/** `numeric` de Postgres puede llegar como número o cadena; null → valor por defecto. */
function num(value: number | string | null | undefined, fallback = 0): number {
  if (value === null || value === undefined) return fallback;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : fallback;
}

export function toDashboardOverview(row: OverviewRow | undefined): DashboardOverview {
  return {
    students: num(row?.estudiantes),
    guardians: num(row?.acudientes),
    activeLast7d: num(row?.activos_ultimos_7d),
    avgProgress: roundTo(num(row?.progreso_promedio), 1),
    avgScore: roundTo(num(row?.puntaje_promedio), 1),
  };
}

export function toActivityStat(row: ActivityStatRow): ActivityStat {
  return {
    activityId: row.actividad_id,
    title: row.titulo,
    courseTitle: row.curso_titulo,
    type: toActivityType(row.tipo),
    attempts: num(row.intentos),
    avgScore: roundTo(num(row.puntaje_promedio), 1),
    avgRating:
      row.calificacion_promedio === null || row.calificacion_promedio === undefined
        ? null
        : roundTo(num(row.calificacion_promedio), 1),
  };
}

export function toConceptStat(row: ConceptStatRow): ConceptStat {
  return {
    concept: row.concepto,
    answers: num(row.respuestas),
    errorRate: Math.min(1, Math.max(0, roundTo(num(row.tasa_error), 3))),
  };
}

export function toStudentProgressRow(row: StudentProgressDbRow): StudentProgressRow {
  return {
    userId: row.usuario_id,
    fullName: row.nombre_completo,
    role: toRole(row.rol),
    grade: toGrade(row.grado),
    completedLessons: num(row.lecciones_completadas),
    totalLessons: num(row.total_lecciones),
    percent: roundTo(num(row.porcentaje), 0),
    lastActivityAt: row.ultima_actividad_en ?? null,
    futureGoal: row.meta_futura ?? null,
  };
}
