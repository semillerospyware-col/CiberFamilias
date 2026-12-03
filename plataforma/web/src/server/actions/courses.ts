"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import type { ActionResult } from "@/domain/types";
import { toActionError } from "@/server/errors";
import { completeLesson, enrollInCourse } from "@/server/services/progress";
import { parseInput, slugSchema, uuidSchema } from "@/server/validation";

const enrollSchema = z.object({ courseId: uuidSchema, courseSlug: slugSchema });
const completeSchema = z.object({ lessonId: uuidSchema, courseSlug: slugSchema, lessonSlug: slugSchema });

/** Rutas cuyo contenido depende de la inscripción/progreso del usuario. */
function revalidateCoursePaths(courseSlug: string, lessonSlug?: string) {
  revalidatePath(`/cursos/${courseSlug}`);
  if (lessonSlug) revalidatePath(`/cursos/${courseSlug}/${lessonSlug}`);
  revalidatePath("/mi-progreso");
}

export async function enrollAction(courseId: string, courseSlug: string): Promise<ActionResult<null>> {
  try {
    const input = parseInput(enrollSchema, { courseId, courseSlug }, "Curso inválido.");
    await enrollInCourse(input.courseId, input.courseSlug);
    revalidateCoursePaths(input.courseSlug);
    return { ok: true, data: null };
  } catch (error) {
    return toActionError(error, "enrollAction");
  }
}

export async function completeLessonAction(
  lessonId: string,
  courseSlug: string,
  lessonSlug: string,
): Promise<ActionResult<null>> {
  try {
    const input = parseInput(completeSchema, { lessonId, courseSlug, lessonSlug }, "Lección inválida.");
    await completeLesson(input.lessonId, input.courseSlug, input.lessonSlug);
    revalidateCoursePaths(input.courseSlug, input.lessonSlug);
    return { ok: true, data: null };
  } catch (error) {
    return toActionError(error, "completeLessonAction");
  }
}
