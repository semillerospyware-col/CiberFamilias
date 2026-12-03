import "server-only";
import type { Profile, Role } from "@/domain/types";
import type { ProfileRow } from "@/server/repositories/profiles.repository";

export function toGrade(value: number | string | null | undefined): 10 | 11 | null {
  const grade = Number(value);
  return grade === 10 || grade === 11 ? grade : null;
}

export function toProfile(row: ProfileRow, email: string | null): Profile {
  return {
    id: row.id,
    email,
    fullName: row.full_name,
    role: row.role,
    grade: toGrade(row.grade),
  };
}

/**
 * Perfil de respaldo si el trigger `handle_new_user` aún no creó la fila.
 * El rol SIEMPRE es `student` (mínimo privilegio): nunca se confía en los metadatos.
 */
export function toFallbackProfile(
  user: { id: string; email?: string | null; user_metadata?: Record<string, unknown> },
): Profile {
  const meta = user.user_metadata ?? {};
  const fullName = typeof meta.full_name === "string" && meta.full_name.trim() ? meta.full_name.trim() : "";
  return {
    id: user.id,
    email: user.email ?? null,
    fullName: fullName || (user.email?.split("@")[0] ?? "Usuario"),
    role: "student" satisfies Role,
    grade: toGrade(meta.grade as number | string | null | undefined),
  };
}

export const STAFF_ROLES: readonly Role[] = ["teacher", "admin"];

export function isStaffRole(role: Role): boolean {
  return STAFF_ROLES.includes(role);
}
