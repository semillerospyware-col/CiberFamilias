"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import type { ActionResult } from "@/domain/types";
import { toActionError } from "@/server/errors";
import { signInWithPassword, signOut, signUpWithPassword } from "@/server/services/auth";
import { formString, parseInput } from "@/server/validation";

const emailSchema = z
  .string({ error: "Escribe tu correo." })
  .trim()
  .toLowerCase()
  .pipe(z.email({ error: "Escribe un correo válido." }));

const signInSchema = z.object({
  email: emailSchema,
  password: z.string({ error: "Escribe tu contraseña." }).min(1, { error: "Escribe tu contraseña." }).max(200),
  next: z.string().max(500).optional(),
});

const gradeSchema = z.preprocess(
  (value) => (value === undefined || value === null || value === "" ? undefined : Number(value)),
  z.union([z.literal(10), z.literal(11)], { error: "El grado debe ser 10.° u 11.°." }).optional(),
);

const signUpSchema = z
  .object({
    fullName: z
      .string({ error: "Escribe tu nombre completo." })
      .trim()
      .min(3, { error: "Escribe tu nombre completo (mínimo 3 caracteres)." })
      .max(80, { error: "El nombre es demasiado largo (máximo 80 caracteres)." }),
    email: emailSchema,
    password: z
      .string({ error: "Escribe una contraseña." })
      .min(8, { error: "La contraseña debe tener al menos 8 caracteres." })
      .max(72, { error: "La contraseña es demasiado larga (máximo 72 caracteres)." }),
    role: z.enum(["student", "guardian"], { error: "Selecciona si eres estudiante o padre/cuidador." }),
    grade: gradeSchema,
    next: z.string().max(500).optional(),
  })
  .superRefine((value, ctx) => {
    if (value.role === "student" && value.grade === undefined) {
      ctx.addIssue({ code: "custom", path: ["grade"], message: "Selecciona tu grado (10.° u 11.°)." });
    }
  });

export async function signInAction(prev: ActionResult<null> | null, form: FormData): Promise<ActionResult<null>> {
  void prev;
  let destination: string;
  try {
    const input = parseInput(signInSchema, {
      email: formString(form, "email"),
      password: formString(form, "password"),
      next: formString(form, "next") || undefined,
    });

    destination = await signInWithPassword(input);
  } catch (error) {
    return toActionError(error, "signInAction");
  }
  // La sesión cambia la UI de todas las rutas: invalida todo el árbol antes de redirigir.
  revalidatePath("/", "layout");
  // redirect() lanza una excepción de control: debe ir fuera del try/catch.
  redirect(destination);
}

export async function signUpAction(prev: ActionResult<null> | null, form: FormData): Promise<ActionResult<null>> {
  void prev;
  let destination: string;
  try {
    const input = parseInput(signUpSchema, {
      fullName: formString(form, "fullName"),
      email: formString(form, "email"),
      password: formString(form, "password"),
      role: formString(form, "role"),
      grade: formString(form, "grade"),
      next: formString(form, "next") || undefined,
    });

    const outcome = await signUpWithPassword(input);
    if (outcome.status === "confirmation_required") {
      return {
        ok: false,
        error: "Tu cuenta fue creada. Revisa tu correo para confirmarla y luego inicia sesión.",
      };
    }
    destination = outcome.destination;
  } catch (error) {
    return toActionError(error, "signUpAction");
  }
  revalidatePath("/", "layout");
  redirect(destination);
}

export async function signOutAction(): Promise<void> {
  await signOut();
  // La sesión cambia la UI de todas las rutas (cabecera, progreso): invalida todo el árbol.
  revalidatePath("/", "layout");
  redirect("/");
}
