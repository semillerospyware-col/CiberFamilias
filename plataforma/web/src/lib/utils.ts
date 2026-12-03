import { clsx, type ClassValue } from "clsx";
import { twMerge } from "tailwind-merge";
import type { ActivityType, Audience, Role } from "@/domain/types";

/** Combina clases condicionales y resuelve conflictos de Tailwind. */
export function cn(...inputs: ClassValue[]): string {
  return twMerge(clsx(inputs));
}

const TIME_ZONE = "America/Bogota";

/** «45 min» o «1 h 20 min». */
export function formatMinutes(minutes: number): string {
  if (minutes < 60) return `${minutes} min`;
  const h = Math.floor(minutes / 60);
  const m = minutes % 60;
  return m === 0 ? `${h} h` : `${h} h ${m} min`;
}

/** «02:05» a partir de segundos. */
export function formatClock(totalSeconds: number): string {
  const m = Math.floor(totalSeconds / 60);
  const s = totalSeconds % 60;
  return `${String(m).padStart(2, "0")}:${String(s).padStart(2, "0")}`;
}

const dateFormatter = new Intl.DateTimeFormat("es-CO", {
  day: "numeric",
  month: "short",
  year: "numeric",
  timeZone: TIME_ZONE,
});

const dateTimeFormatter = new Intl.DateTimeFormat("es-CO", {
  day: "numeric",
  month: "short",
  hour: "2-digit",
  minute: "2-digit",
  timeZone: TIME_ZONE,
});

export function formatDate(iso: string): string {
  return dateFormatter.format(new Date(iso));
}

export function formatDateTime(iso: string): string {
  return dateTimeFormatter.format(new Date(iso));
}

/** Redondea y añade «%». Acepta 0..100. */
export function formatPercent(value: number): string {
  return `${Math.round(value)} %`;
}

/** Limita un número al rango [min, max]. */
export function clamp(value: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, value));
}

/** Días completos transcurridos desde una fecha ISO hasta `now`. */
export function daysSince(iso: string, now: number): number {
  return Math.floor((now - new Date(iso).getTime()) / 86_400_000);
}

export function pluralize(count: number, singular: string, plural: string): string {
  return `${count} ${count === 1 ? singular : plural}`;
}

export const audienceLabel: Record<Audience, string> = {
  students: "Estudiantes",
  guardians: "Padres y cuidadores",
};

export const roleLabel: Record<Role, string> = {
  student: "Estudiante",
  guardian: "Padre o cuidador",
  teacher: "Docente",
  admin: "Administrador",
};

export const activityTypeLabel: Record<ActivityType, string> = {
  quiz: "Quiz",
  true_false: "Verdadero o falso",
  word_search: "Sopa de letras",
};

export function isStaff(role: Role): boolean {
  return role === "teacher" || role === "admin";
}
