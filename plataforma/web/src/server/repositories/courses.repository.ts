import "server-only";
import { assertNoError } from "@/server/errors";
import type { AppSupabaseClient } from "@/server/supabase/server";

/** Catálogo publicado con lo mínimo para calcular conteos de módulos, lecciones y minutos. */
export async function listPublishedCoursesWithCounts(client: AppSupabaseClient) {
  const { data, error } = await client
    .from("cursos")
    .select("id, slug, titulo, resumen, audiencia, posicion, modulos(id, lecciones(id, minutos_estimados))")
    .eq("publicado", true)
    .order("posicion", { ascending: true })
    .order("titulo", { ascending: true });
  assertNoError("courses.listPublishedCoursesWithCounts", error);
  return data ?? [];
}
export type CourseListRow = Awaited<ReturnType<typeof listPublishedCoursesWithCounts>>[number];

/** Estructura completa del curso publicado (módulos → lecciones → ids de actividades). */
export async function findPublishedCourseStructureBySlug(client: AppSupabaseClient, slug: string) {
  const { data, error } = await client
    .from("cursos")
    .select(
      "id, slug, titulo, resumen, descripcion, audiencia, modulos(id, posicion, titulo, resumen, lecciones(id, slug, posicion, titulo, minutos_estimados, actividades(id)))",
    )
    .eq("slug", slug)
    .eq("publicado", true)
    .maybeSingle();
  assertNoError("courses.findPublishedCourseStructureBySlug", error);
  return data;
}
export type CourseStructureRow = NonNullable<Awaited<ReturnType<typeof findPublishedCourseStructureBySlug>>>;

/** Datos básicos de varios cursos (para la página de progreso). */
export async function findCoursesByIds(client: AppSupabaseClient, ids: string[]) {
  if (ids.length === 0) return [];
  const { data, error } = await client.from("cursos").select("id, slug, titulo, posicion").in("id", ids);
  assertNoError("courses.findCoursesByIds", error);
  return data ?? [];
}
