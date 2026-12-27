"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import type { ActionResult } from "@/domain/types";
import { toActionError } from "@/server/errors";
import { updateMyProfile } from "@/server/services/profile";
import { formString, fullNameSchema, gradeSchema, optionalText, parseInput } from "@/server/validation";

const profileSchema = z.object({
  fullName: fullNameSchema,
  grade: gradeSchema,
  position: optionalText(80, "El cargo es demasiado largo (máximo 80 caracteres)."),
  specialty: optionalText(80, "La especialidad es demasiado larga (máximo 80 caracteres)."),
  futureGoal: optionalText(120, "Resúmelo un poco: máximo 120 caracteres."),
});

export async function updateProfileAction(
  prev: ActionResult<null> | null,
  form: FormData,
): Promise<ActionResult<null>> {
  void prev;
  try {
    const input = parseInput(profileSchema, {
      fullName: formString(form, "fullName"),
      grade: formString(form, "grade"),
      position: formString(form, "position"),
      specialty: formString(form, "specialty"),
      futureGoal: formString(form, "futureGoal"),
    });
    await updateMyProfile(input);
  } catch (error) {
    return toActionError(error, "updateProfileAction");
  }
  // El nombre aparece en la cabecera de todas las rutas.
  revalidatePath("/", "layout");
  return { ok: true, data: null };
}
