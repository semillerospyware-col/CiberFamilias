import "server-only";
import type {
  CourseDetail,
  CourseSummary,
  LessonSummary,
  ModuleWithLessons,
} from "@/domain/types";
import type { CourseListRow, CourseStructureRow } from "@/server/repositories/courses.repository";
import { toAudience } from "./enums.mapper";

const byPosicion = <T extends { posicion: number }>(a: T, b: T) => a.posicion - b.posicion;

export function toCourseSummary(row: CourseListRow): CourseSummary {
  const lessons = row.modulos.flatMap((module) => module.lecciones);
  return {
    id: row.id,
    slug: row.slug,
    title: row.titulo,
    summary: row.resumen ?? "",
    audience: toAudience(row.audiencia),
    moduleCount: row.modulos.length,
    lessonCount: lessons.length,
    estimatedMinutes: lessons.reduce((total, lesson) => total + (lesson.minutos_estimados ?? 0), 0),
  };
}

/** Lección dentro de la estructura cacheada (sin datos del usuario). */
export type StructureLesson = Omit<LessonSummary, "completed">;
export type StructureModule = Omit<ModuleWithLessons, "lessons"> & { lessons: StructureLesson[] };

/**
 * Estructura pública de un curso (cacheable para todos los usuarios):
 * igual que `CourseDetail` pero sin `enrolled`, `completedLessons` ni `completed`.
 */
export type CourseStructure = Omit<CourseDetail, "enrolled" | "completedLessons" | "modules"> & {
  modules: StructureModule[];
};

export function toCourseStructure(row: CourseStructureRow): CourseStructure {
  const modules: StructureModule[] = [...row.modulos].sort(byPosicion).map((module) => ({
    id: module.id,
    position: module.posicion,
    title: module.titulo,
    summary: module.resumen ?? "",
    lessons: [...module.lecciones].sort(byPosicion).map((lesson) => ({
      id: lesson.id,
      slug: lesson.slug,
      position: lesson.posicion,
      title: lesson.titulo,
      estimatedMinutes: lesson.minutos_estimados ?? 0,
      hasActivity: lesson.actividades.length > 0,
    })),
  }));
  const lessons = modules.flatMap((module) => module.lessons);
  return {
    id: row.id,
    slug: row.slug,
    title: row.titulo,
    summary: row.resumen ?? "",
    description: row.descripcion ?? "",
    audience: toAudience(row.audiencia),
    moduleCount: modules.length,
    lessonCount: lessons.length,
    estimatedMinutes: lessons.reduce((total, lesson) => total + lesson.estimatedMinutes, 0),
    modules,
  };
}

/** Lecciones del curso en orden módulo → lección, con su módulo. */
export function flattenLessons(structure: CourseStructure) {
  return structure.modules.flatMap((module) => module.lessons.map((lesson) => ({ lesson, module })));
}

/** Combina la estructura cacheada con los datos del usuario. */
export function toCourseDetail(
  structure: CourseStructure,
  enrolled: boolean,
  completedLessonIds: ReadonlySet<string>,
): CourseDetail {
  let completedLessons = 0;
  const modules: ModuleWithLessons[] = structure.modules.map((module) => ({
    ...module,
    lessons: module.lessons.map((lesson) => {
      const completed = completedLessonIds.has(lesson.id);
      if (completed) completedLessons += 1;
      return { ...lesson, completed };
    }),
  }));
  return { ...structure, modules, enrolled, completedLessons };
}
