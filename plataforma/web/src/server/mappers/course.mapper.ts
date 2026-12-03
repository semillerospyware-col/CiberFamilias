import "server-only";
import type {
  CourseDetail,
  CourseSummary,
  LessonSummary,
  ModuleWithLessons,
} from "@/domain/types";
import type { CourseListRow, CourseStructureRow } from "@/server/repositories/courses.repository";

const byPosition = <T extends { position: number }>(a: T, b: T) => a.position - b.position;

export function toCourseSummary(row: CourseListRow): CourseSummary {
  const lessons = row.modules.flatMap((module) => module.lessons);
  return {
    id: row.id,
    slug: row.slug,
    title: row.title,
    summary: row.summary ?? "",
    audience: row.audience,
    moduleCount: row.modules.length,
    lessonCount: lessons.length,
    estimatedMinutes: lessons.reduce((total, lesson) => total + (lesson.estimated_minutes ?? 0), 0),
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
  const modules: StructureModule[] = [...row.modules].sort(byPosition).map((module) => ({
    id: module.id,
    position: module.position,
    title: module.title,
    summary: module.summary ?? "",
    lessons: [...module.lessons].sort(byPosition).map((lesson) => ({
      id: lesson.id,
      slug: lesson.slug,
      position: lesson.position,
      title: lesson.title,
      estimatedMinutes: lesson.estimated_minutes ?? 0,
      hasActivity: lesson.activities.length > 0,
    })),
  }));
  const lessons = modules.flatMap((module) => module.lessons);
  return {
    id: row.id,
    slug: row.slug,
    title: row.title,
    summary: row.summary ?? "",
    description: row.description ?? "",
    audience: row.audience,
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
