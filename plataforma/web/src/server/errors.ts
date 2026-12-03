import "server-only";
import type { ActionResult } from "@/domain/types";

/** Errores de dominio: su `message` es seguro para mostrar al usuario (en español). */
export class DomainError extends Error {
  constructor(message: string) {
    super(message);
    this.name = new.target.name;
  }
}

export class NotFoundError extends DomainError {
  constructor(message = "No encontramos lo que buscas.") {
    super(message);
  }
}

export class UnauthorizedError extends DomainError {
  constructor(message = "Debes iniciar sesión para continuar.") {
    super(message);
  }
}

export class ForbiddenError extends DomainError {
  constructor(message = "No tienes permiso para realizar esta acción.") {
    super(message);
  }
}

export class RateLimitError extends DomainError {
  constructor(message = "Demasiados intentos. Espera un momento e inténtalo de nuevo.") {
    super(message);
  }
}

export class ValidationError extends DomainError {
  constructor(
    message = "Revisa los datos del formulario.",
    readonly fieldErrors?: Record<string, string[]>,
  ) {
    super(message);
  }
}

/**
 * Error técnico (Supabase/Postgres/red). El mensaje original se conserva en `cause`
 * para los logs del servidor, pero nunca se envía al usuario.
 */
export class DataAccessError extends Error {
  constructor(
    readonly operation: string,
    cause: unknown,
  ) {
    super(`Fallo de acceso a datos en ${operation}`, { cause });
    this.name = "DataAccessError";
  }
}

const GENERIC_ERROR = "Ocurrió un error inesperado. Inténtalo de nuevo en unos minutos.";

/** Mensajes conocidos de Postgres/PostgREST/GoTrue que sí podemos traducir para el usuario. */
function translateKnown(error: unknown): string | null {
  const cause = error instanceof DataAccessError ? error.cause : error;
  if (!cause || typeof cause !== "object") return null;
  const code = "code" in cause ? String((cause as { code: unknown }).code) : "";
  // 42501: permiso denegado / RLS; PGRST301: JWT inválido o caducado.
  if (code === "42501") return new ForbiddenError().message;
  if (code === "PGRST301" || code === "PGRST303") return new UnauthorizedError("Tu sesión expiró. Inicia sesión de nuevo.").message;
  // PGRST116: .single() sin filas; P0002: no_data_found lanzado desde una función.
  if (code === "PGRST116" || code === "P0002") return new NotFoundError().message;
  // 22023: invalid_parameter_value; 22P02: texto con formato inválido (p. ej. uuid); 23503: FK inexistente.
  if (code === "22023" || code === "22P02" || code === "23503") return "Los datos enviados no son válidos.";
  return null;
}

/**
 * Convierte cualquier error en un `ActionResult` fallido con un mensaje seguro.
 * Los errores no previstos se registran en el servidor con su detalle completo.
 */
export function toActionError(error: unknown, context: string): ActionResult<never> {
  if (error instanceof ValidationError) {
    return { ok: false, error: error.message, fieldErrors: error.fieldErrors };
  }
  if (error instanceof DomainError) {
    return { ok: false, error: error.message };
  }
  console.error(`[${context}]`, error, error instanceof Error && error.cause ? { cause: error.cause } : "");
  return { ok: false, error: translateKnown(error) ?? GENERIC_ERROR };
}

/** Lanza `DataAccessError` si la respuesta de Supabase trae error. */
export function assertNoError(operation: string, error: unknown): void {
  if (error) throw new DataAccessError(operation, error);
}
