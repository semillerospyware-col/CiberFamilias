import "server-only";
import type { ActivityType, Audience, Role } from "@/domain/types";
import type { Enums } from "@/server/supabase/database.types";

const ROLE_FROM_DB: Record<Enums<"rol_usuario">, Role> = {
  estudiante: "student",
  acudiente: "guardian",
  docente: "teacher",
  administrador: "admin",
};

const ROLE_TO_DB: Record<Role, Enums<"rol_usuario">> = {
  student: "estudiante",
  guardian: "acudiente",
  teacher: "docente",
  admin: "administrador",
};

const AUDIENCE_FROM_DB: Record<Enums<"audiencia_curso">, Audience> = {
  estudiantes: "students",
  acudientes: "guardians",
};

const AUDIENCE_TO_DB: Record<Audience, Enums<"audiencia_curso">> = {
  students: "estudiantes",
  guardians: "acudientes",
};

const ACTIVITY_TYPE_FROM_DB: Record<Enums<"tipo_actividad">, ActivityType> = {
  cuestionario: "quiz",
  verdadero_falso: "true_false",
  sopa_letras: "word_search",
};

const ACTIVITY_TYPE_TO_DB: Record<ActivityType, Enums<"tipo_actividad">> = {
  quiz: "cuestionario",
  true_false: "verdadero_falso",
  word_search: "sopa_letras",
};

export function toRole(role: Enums<"rol_usuario">): Role {
  return ROLE_FROM_DB[role];
}

export function toDbRole(role: Role): Enums<"rol_usuario"> {
  return ROLE_TO_DB[role];
}

export function toDbSignUpRole(role: "student" | "guardian"): "estudiante" | "acudiente" {
  return role === "guardian" ? "acudiente" : "estudiante";
}

export function toAudience(audience: Enums<"audiencia_curso">): Audience {
  return AUDIENCE_FROM_DB[audience];
}

export function toDbAudience(audience: Audience): Enums<"audiencia_curso"> {
  return AUDIENCE_TO_DB[audience];
}

export function toActivityType(type: Enums<"tipo_actividad">): ActivityType {
  return ACTIVITY_TYPE_FROM_DB[type];
}

export function toDbActivityType(type: ActivityType): Enums<"tipo_actividad"> {
  return ACTIVITY_TYPE_TO_DB[type];
}
