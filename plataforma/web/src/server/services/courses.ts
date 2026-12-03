import "server-only";
import { io } from "next/cache";
import type { CourseDetail, CourseSummary, LessonDetail } from "@/domain/types";
import { cacheAside } from "@/server/cache/valkey";
import {
  flattenLessons,
  toCourseDetail,
  toCourseStructure,
  toCourseSummary,
  type CourseStructure,
} from "@/server/mappers/course.mapper";
import { toLessonContent, type LessonContent } from "@/server/mappers/lesson.mapper";
import {
  findPublishedCourseStructureBySlug,
  listPublishedCoursesWithCounts,
} from "@/server/repositories/courses.repository";
import { findActivityForLesson, findLessonContentById } from "@/server/repositories/lessons.repository";
import { isEnrolled, listCompletedLessonIds } from "@/server/repositories/progress.repository";
import { getSupabasePublicClient } from "@/server/supabase/server";
import { slugSchema } from "@/server/validation";
import { getAuthContext } from "./auth";

/** TTL de la caché de contenido público (catálogo, estructura de cursos, lecciones). */
const CONTENT_TTL_SECONDS = 300;

export const cacheKeys = {
  courseList: "cf:courses:list",
  courseStructure: (slug: string) => `cf:courses:slug:${slug}`,
  lessonContent: (lessonId: string) => `cf:lessons:${lessonId}`,
} as const;

function isValidSlug(slug: string): boolean {
  return slugSchema.safeParse(slug).success;
}

/** Catálogo de cursos publicados (cache-aside en Valkey, 5 min). */
export async function listCourses(): Promise<CourseSummary[]> {
  // Excluye la lectura del shell estático: el catálogo se cachea en Valkey, no en el build.
  await io();
  return cacheAside(cacheKeys.courseList, CONTENT_TTL_SECONDS, async () => {
    const rows = await listPublishedCoursesWithCounts(getSupabasePublicClient());
    return rows.map(toCourseSummary);
  });
}

/**
 * Estructura pública de un curso (cacheada por slug). Uso interno del servidor
 * (también la usan las Server Actions para validar lección ↔ curso).
 */
export async function getCourseStructure(slug: string): Promise<CourseStructure | null> {
  if (!isValidSlug(slug)) return null;
  await io();
  return cacheAside(cacheKeys.courseStructure(slug), CONTENT_TTL_SECONDS, async () => {
    const row = await findPublishedCourseStructureBySlug(getSupabasePublicClient(), slug);
    return row ? toCourseStructure(row) : null;
  });
}

/** Datos públicos para los metadatos de la página del curso (sin cookies: no consulta la sesión). */
export async function getCourseMetadata(slug: string): Promise<{ title: string; description: string } | null> {
  const structure = await getCourseStructure(slug);
  return structure ? { title: structure.title, description: structure.summary } : null;
}

/** Datos públicos para los metadatos de una lección (sin cookies: no consulta la sesión). */
export async function getLessonMetadata(
  courseSlug: string,
  lessonSlug: string,
): Promise<{ title: string; courseTitle: string } | null> {
  if (!isValidSlug(lessonSlug)) return null;
  const structure = await getCourseStructure(courseSlug);
  const match = structure ? flattenLessons(structure).find(({ lesson }) => lesson.slug === lessonSlug) : undefined;
  return structure && match ? { title: match.lesson.title, courseTitle: structure.title } : null;
}

/** Detalle del curso + inscripción y lecciones completadas del usuario (sin caché). */
export async function getCourseBySlug(slug: string): Promise<CourseDetail | null> {
  const [structure, auth] = await Promise.all([getCourseStructure(slug), getAuthContext()]);
  if (!structure) return null;

  if (!auth.user) return toCourseDetail(structure, false, new Set());

  const lessonIds = flattenLessons(structure).map(({ lesson }) => lesson.id);
  const [enrolled, completed] = await Promise.all([
    isEnrolled(auth.supabase, auth.user.id, structure.id),
    listCompletedLessonIds(auth.supabase, auth.user.id, lessonIds),
  ]);
  return toCourseDetail(structure, enrolled, completed);
}

async function getLessonContent(lessonId: string): Promise<LessonContent | null> {
  return cacheAside(cacheKeys.lessonContent(lessonId), CONTENT_TTL_SECONDS, async () => {
    const client = getSupabasePublicClient();
    const [lesson, activity] = await Promise.all([
      findLessonContentById(client, lessonId),
      findActivityForLesson(client, lessonId),
    ]);
    return lesson ? toLessonContent(lesson, activity) : null;
  });
}

/**
 * Lección con navegación anterior/siguiente (orden módulo → lección del curso),
 * actividad para jugar (sin respuestas correctas) y estado del usuario.
 */
export async function getLesson(courseSlug: string, lessonSlug: string): Promise<LessonDetail | null> {
  if (!isValidSlug(lessonSlug)) return null;
  const authPromise = getAuthContext();
  const structure = await getCourseStructure(courseSlug);
  if (!structure) return null;

  const ordered = flattenLessons(structure);
  const index = ordered.findIndex(({ lesson }) => lesson.slug === lessonSlug);
  if (index === -1) return null;
  const { lesson, module } = ordered[index];

  const [content, auth] = await Promise.all([getLessonContent(lesson.id), authPromise]);
  if (!content) return null;

  let enrolled = false;
  let completed = false;
  if (auth.user) {
    const [isUserEnrolled, completedIds] = await Promise.all([
      isEnrolled(auth.supabase, auth.user.id, structure.id),
      listCompletedLessonIds(auth.supabase, auth.user.id, [lesson.id]),
    ]);
    enrolled = isUserEnrolled;
    completed = completedIds.has(lesson.id);
  }

  const prev = index > 0 ? ordered[index - 1].lesson : null;
  const next = index < ordered.length - 1 ? ordered[index + 1].lesson : null;

  return {
    id: content.id,
    slug: content.slug,
    title: content.title,
    contentMd: content.contentMd,
    videoUrl: content.videoUrl,
    estimatedMinutes: content.estimatedMinutes,
    course: { id: structure.id, slug: structure.slug, title: structure.title },
    module: { title: module.title, position: module.position },
    prev: prev ? { slug: prev.slug, title: prev.title } : null,
    next: next ? { slug: next.slug, title: next.title } : null,
    activity: content.activity,
    completed,
    enrolled,
  };
}
