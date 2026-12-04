import "server-only";
import type { TeacherDashboard } from "@/domain/types";
import {
  toActivityStat,
  toConceptStat,
  toDashboardOverview,
  toStudentProgressRow,
} from "@/server/mappers/dashboard.mapper";
import {
  fetchDashboardActivityStats,
  fetchDashboardConceptStats,
  fetchDashboardOverview,
  fetchDashboardStudentProgress,
} from "@/server/repositories/dashboard.repository";
import { getAuthContext, requireStaff } from "./auth";

/** Panel docente. Exige rol docente/administrador (y las RPC vuelven a verificarlo en la BD). */
export async function getDashboard(): Promise<TeacherDashboard> {
  await requireStaff();
  const { supabase } = await getAuthContext();

  const [overview, activities, concepts, students] = await Promise.all([
    fetchDashboardOverview(supabase),
    fetchDashboardActivityStats(supabase),
    fetchDashboardConceptStats(supabase),
    fetchDashboardStudentProgress(supabase),
  ]);

  return {
    overview: toDashboardOverview(overview[0]),
    activities: activities.map(toActivityStat),
    concepts: concepts.map(toConceptStat),
    students: students.map(toStudentProgressRow),
  };
}
