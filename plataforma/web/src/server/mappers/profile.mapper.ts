import "server-only";
import type { Profile, Role } from "@/domain/types";
import type { ProfileRow } from "@/server/repositories/profiles.repository";
import { toRole } from "./enums.mapper";

export function toGrade(value: number | string | null | undefined): 10 | 11 | null {
  const grade = Number(value);
  return grade === 10 || grade === 11 ? grade : null;
}

export function toProfile(row: ProfileRow, email: string | null): Profile {
  return {
    id: row.id,
    email,
    fullName: row.nombre_completo,
    role: toRole(row.rol),
    grade: toGrade(row.grado),
    position: row.cargo,
    specialty: row.especialidad,
    futureGoal: row.meta_futura,
  };
}

/**
 * Perfil de respaldo si el trigger `crear_perfil_nuevo_usuario` aún no creó la fila.
 * El rol SIEMPRE es `student` (mínimo privilegio): nunca se confía en los metadatos.
 */
export function toFallbackProfile(
  user: { id: string; email?: string | null; user_metadata?: Record<string, unknown> },
): Profile {
  const meta = user.user_metadata ?? {};
  const fullName =
    typeof meta.nombre_completo === "string" && meta.nombre_completo.trim() ? meta.nombre_completo.trim() : "";
  return {
    id: user.id,
    email: user.email ?? null,
    fullName: fullName || (user.email?.split("@")[0] ?? "Usuario"),
    role: "student" satisfies Role,
    grade: toGrade(meta.grado as number | string | null | undefined),
    position: null,
    specialty: null,
    futureGoal: null,
  };
}

export const STAFF_ROLES: readonly Role[] = ["teacher", "admin"];

export function isStaffRole(role: Role): boolean {
  return STAFF_ROLES.includes(role);
}
