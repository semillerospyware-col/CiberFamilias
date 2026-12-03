import "server-only";
import { z } from "zod";
import { ValidationError } from "@/server/errors";

/** Valida con zod; si falla lanza `ValidationError` con errores por campo en español. */
export function parseInput<S extends z.ZodType>(schema: S, input: unknown, message?: string): z.output<S> {
  const result = schema.safeParse(input);
  if (result.success) return result.data;
  const { fieldErrors, formErrors } = z.flattenError(result.error);
  const cleaned: Record<string, string[]> = {};
  for (const [field, errors] of Object.entries(fieldErrors as Record<string, string[] | undefined>)) {
    if (errors && errors.length > 0) cleaned[field] = errors;
  }
  throw new ValidationError(message ?? formErrors[0] ?? "Revisa los datos del formulario.", cleaned);
}

/** Lee un campo de texto de un FormData (los File se ignoran). */
export function formString(form: FormData, key: string): string | undefined {
  const value = form.get(key);
  return typeof value === "string" ? value : undefined;
}

export const uuidSchema = z.uuid({ error: "Identificador inválido." });
export const slugSchema = z
  .string()
  .min(1)
  .max(120)
  .regex(/^[a-z0-9]+(?:-[a-z0-9]+)*$/, { error: "Identificador inválido." });
