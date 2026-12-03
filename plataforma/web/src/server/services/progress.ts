import "server-only";
import { redirect } from "next/navigation";
import type { MyProgress } from "@/domain/types";
import { NotFoundError, UnauthorizedError } from "@/server/errors";
import { flattenLessons } from "@/server/mappers/course.mapper";
import { average, toCourseProgress, toRecentAttempt } from "@/server/mappers/progress.mapper";
import { listRecentAttempts, listScores } from "@/server/repositories/attempts.repository";
import { findCoursesByIds } from "@/server/repositories/courses.repository";
import {
  insertEnrollment,
  insertLessonProgress,
  listMyCourseProgress,
} from "@/server/repositories/progress.repository";
import { getAuthContext } from "./auth";
import { getCourseStructure } from "./courses";

const RECENT_ATTEMPTS = 5;

/** Progreso del usuario actual: cursos inscritos, últimos intentos y promedio. Exige sesión. */
export async function getMyProgress(): Promise<MyProgress> {
  const { supabase, user } = await getAuthContext();
  if (!user) redirect("/login?next=/mi-progreso");

  const progressWithCourses = listMyCourseProgress(supabase).then(async (rows) => {
    const courses = await findCoursesByIds(
      supabase,
      rows.map((row) => row.course_id),
    );
    return { rows, courses };
  });

  const [{ rows, courses }, recent, scores] = await Promise.all([
    progressWithCourses,
    listRecentAttempts(supabase, user.id, RECENT_ATTEMPTS),
    listScores(supabase, user.id),
  ]);

  const courseById = new Map(courses.map((course) => [course.id, course]));
  const ordered = [...rows].sort(
    (a, b) =>
      (courseById.get(a.course_id)?.position ?? Number.MAX_SAFE_INTEGER) -
      (courseById.get(b.course_id)?.position ?? Number.MAX_SAFE_INTEGER),
  );

  return {
    courses: ordered.map((row) => toCourseProgress(row, courseById.get(row.course_id))),
    recentAttempts: recent.map(toRecentAttempt),
    averageScore: average(scores),
  };
}

async function requireSession() {
  const auth = await getAuthContext();
  if (!auth.user) throw new UnauthorizedError("Inicia sesión para guardar tu progreso.");
  return { supabase: auth.supabase, userId: auth.user.id };
}

/** Inscribe al usuario actual en un curso publicado (idempotente). */
export async function enrollInCourse(courseId: string, courseSlug: string): Promise<void> {
  const { supabase, userId } = await requireSession();
  const structure = await getCourseStructure(courseSlug);
  if (!structure || structure.id !== courseId) throw new NotFoundError("El curso no existe o no está disponible.");
  await insertEnrollment(supabase, userId, courseId);
}

/**
 * Marca una lección como completada. Verifica que la lección pertenece al curso indicado
 * e inscribe automáticamente al usuario (idempotente) antes de registrar el progreso.
 */
export async function completeLesson(lessonId: string, courseSlug: string, lessonSlug: string): Promise<void> {
  const { supabase, userId } = await requireSession();
  const structure = await getCourseStructure(courseSlug);
  const match = structure
    ? flattenLessons(structure).find(({ lesson }) => lesson.id === lessonId && lesson.slug === lessonSlug)
    : undefined;
  if (!structure || !match) throw new NotFoundError("La lección no existe o no está disponible.");

  await insertEnrollment(supabase, userId, structure.id);
  await insertLessonProgress(supabase, userId, lessonId);
}
