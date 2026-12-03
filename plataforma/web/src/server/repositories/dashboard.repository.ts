import "server-only";
import { assertNoError } from "@/server/errors";
import type { AppSupabaseClient } from "@/server/supabase/server";

export async function fetchDashboardOverview(client: AppSupabaseClient) {
  const { data, error } = await client.rpc("dashboard_overview");
  assertNoError("dashboard.overview", error);
  return data ?? [];
}

export async function fetchDashboardActivityStats(client: AppSupabaseClient) {
  const { data, error } = await client.rpc("dashboard_activity_stats");
  assertNoError("dashboard.activityStats", error);
  return data ?? [];
}

export async function fetchDashboardConceptStats(client: AppSupabaseClient) {
  const { data, error } = await client.rpc("dashboard_concept_stats");
  assertNoError("dashboard.conceptStats", error);
  return data ?? [];
}

export async function fetchDashboardStudentProgress(client: AppSupabaseClient) {
  const { data, error } = await client.rpc("dashboard_student_progress");
  assertNoError("dashboard.studentProgress", error);
  return data ?? [];
}

export type OverviewRow = Awaited<ReturnType<typeof fetchDashboardOverview>>[number];
export type ActivityStatRow = Awaited<ReturnType<typeof fetchDashboardActivityStats>>[number];
export type ConceptStatRow = Awaited<ReturnType<typeof fetchDashboardConceptStats>>[number];
export type StudentProgressDbRow = Awaited<ReturnType<typeof fetchDashboardStudentProgress>>[number];
