import "server-only";
import { assertNoError } from "@/server/errors";
import type { AppSupabaseClient } from "@/server/supabase/server";

/** Catálogo publicado con lo mínimo para calcular conteos de módulos, lecciones y minutos. */
export async function listPublishedCoursesWithCounts(client: AppSupabaseClient) {
  const { data, error } = await client
    .from("courses")
    .select("id, slug, title, summary, audience, position, modules(id, lessons(id, estimated_minutes))")
    .eq("is_published", true)
    .order("position", { ascending: true })
    .order("title", { ascending: true });
  assertNoError("courses.listPublishedCoursesWithCounts", error);
  return data ?? [];
}
export type CourseListRow = Awaited<ReturnType<typeof listPublishedCoursesWithCounts>>[number];

/** Estructura completa del curso publicado (módulos → lecciones → ids de actividades). */
export async function findPublishedCourseStructureBySlug(client: AppSupabaseClient, slug: string) {
  const { data, error } = await client
    .from("courses")
    .select(
      "id, slug, title, summary, description, audience, modules(id, position, title, summary, lessons(id, slug, position, title, estimated_minutes, activities(id)))",
    )
    .eq("slug", slug)
    .eq("is_published", true)
    .maybeSingle();
  assertNoError("courses.findPublishedCourseStructureBySlug", error);
  return data;
}
export type CourseStructureRow = NonNullable<Awaited<ReturnType<typeof findPublishedCourseStructureBySlug>>>;

/** Datos básicos de varios cursos (para la página de progreso). */
export async function findCoursesByIds(client: AppSupabaseClient, ids: string[]) {
  if (ids.length === 0) return [];
  const { data, error } = await client.from("courses").select("id, slug, title, position").in("id", ids);
  assertNoError("courses.findCoursesByIds", error);
  return data ?? [];
}
