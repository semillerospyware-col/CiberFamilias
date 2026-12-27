import "server-only";
import { rateLimit } from "@/server/cache/valkey";
import { NotFoundError, RateLimitError, UnauthorizedError, ValidationError } from "@/server/errors";
import { toRole } from "@/server/mappers/enums.mapper";
import { isStaffRole } from "@/server/mappers/profile.mapper";
import { findProfileById, updateProfileById, type ProfileChanges } from "@/server/repositories/profiles.repository";
import { getAuthContext } from "./auth";

const UPDATE_LIMIT = 10;
const UPDATE_WINDOW_SECONDS = 60;
const MISSING_PROFILE = "No encontramos tu perfil. Cierra sesión, vuelve a entrar e inténtalo de nuevo.";

/** Entrada ya validada por la Server Action (zod). */
export interface ProfileUpdate {
  fullName: string;
  grade?: 10 | 11;
  position: string | null;
  specialty: string | null;
  futureGoal: string | null;
}

/**
 * Actualiza los datos del usuario con sesión. El rol sale de la BD, nunca del formulario,
 * y decide qué campos se guardan: los que no son de ese rol se ignoran.
 */
export async function updateMyProfile(input: ProfileUpdate): Promise<void> {
  const { supabase, user } = await getAuthContext();
  if (!user) throw new UnauthorizedError("Tu sesión terminó. Inicia sesión para guardar tu perfil.");

  const limit = await rateLimit(`profile:${user.id}`, UPDATE_LIMIT, UPDATE_WINDOW_SECONDS);
  if (!limit.allowed) throw new RateLimitError("Guardaste muchas veces seguidas. Espera un minuto e inténtalo de nuevo.");

  const row = await findProfileById(supabase, user.id);
  if (!row) throw new NotFoundError(MISSING_PROFILE);
  const role = toRole(row.rol);

  const changes: ProfileChanges = { nombre_completo: input.fullName };
  if (role === "student") {
    if (!input.grade) {
      throw new ValidationError(undefined, { grade: ["Selecciona tu grado (10.° u 11.°)."] });
    }
    changes.grado = input.grade;
    changes.meta_futura = input.futureGoal;
  } else if (isStaffRole(role)) {
    changes.cargo = input.position;
    changes.especialidad = input.specialty;
  }

  if (!(await updateProfileById(supabase, user.id, changes))) throw new NotFoundError(MISSING_PROFILE);
}
