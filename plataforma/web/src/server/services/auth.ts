import "server-only";
import type { AuthError, User } from "@supabase/supabase-js";
import { redirect } from "next/navigation";
import { cache } from "react";
import type { Profile } from "@/domain/types";
import { rateLimit } from "@/server/cache/valkey";
import { DomainError, RateLimitError } from "@/server/errors";
import { toDbSignUpRole, toRole } from "@/server/mappers/enums.mapper";
import { isStaffRole, toFallbackProfile, toProfile } from "@/server/mappers/profile.mapper";
import { findProfileById } from "@/server/repositories/profiles.repository";
import { getClientIp, safeRedirectPath } from "@/server/request";
import { createSupabaseServerClient, type AppSupabaseClient } from "@/server/supabase/server";

export interface AuthContext {
  supabase: AppSupabaseClient;
  user: User | null;
  profile: Profile | null;
}

/**
 * Cliente de Supabase de la petición + usuario validado contra GoTrue (`getUser`,
 * nunca `getSession`, que no verifica el JWT) + perfil. Deduplicado por petición.
 * Uso interno de la capa server (servicios y acciones).
 */
export const getAuthContext = cache(async (): Promise<AuthContext> => {
  const supabase = await createSupabaseServerClient();
  const { data, error } = await supabase.auth.getUser();
  if (error || !data.user) {
    return { supabase, user: null, profile: null };
  }

  const user = data.user;
  try {
    const row = await findProfileById(supabase, user.id);
    return { supabase, user, profile: row ? toProfile(row, user.email ?? null) : toFallbackProfile(user) };
  } catch (profileError) {
    // Si falla la lectura del perfil degradamos al mínimo privilegio en lugar de romper la página.
    console.error("[auth] no se pudo leer el perfil", profileError);
    return { supabase, user, profile: toFallbackProfile(user) };
  }
});

/** Perfil del usuario con sesión, o `null`. */
export async function getCurrentUser(): Promise<Profile | null> {
  return (await getAuthContext()).profile;
}

/** Perfil del usuario con sesión; si no hay sesión redirige a `/login`. */
export async function requireUser(): Promise<Profile> {
  const profile = await getCurrentUser();
  if (!profile) redirect("/login");
  return profile;
}

/** Perfil de docente/admin; redirige a `/login` sin sesión o a `/` si no es staff. */
export async function requireStaff(): Promise<Profile> {
  const profile = await requireUser();
  if (!isStaffRole(profile.role)) redirect("/");
  return profile;
}

/**
 * Normaliza el parámetro `next` del login a una ruta interna segura (evita open redirects).
 * Devuelve `undefined` si no es válido. Lo usan la página de login y las acciones.
 */
export function sanitizeNextPath(value: string | string[] | undefined | null): string | undefined {
  const raw = Array.isArray(value) ? value[0] : value;
  if (!raw || raw.length > 500) return undefined;
  const safe = safeRedirectPath(raw, "");
  return safe || undefined;
}

/* ---------- Inicio de sesión y registro ---------- */

const WINDOW_SECONDS = 60;
const LOGIN_IP_LIMIT = 10;
const SIGNUP_IP_LIMIT = 5;
/**
 * Límite por cuenta: la IP sale de `x-forwarded-for`, que un cliente puede falsificar si no hay
 * un proxy de confianza delante, así que además se limita por correo contra fuerza bruta.
 */
const LOGIN_EMAIL_LIMIT = 10;
const LOGIN_EMAIL_WINDOW_SECONDS = 10 * 60;

/** Traduce errores de GoTrue a mensajes en español sin filtrar detalles internos. */
function authErrorMessage(error: AuthError, context: "signin" | "signup"): string {
  switch (error.code) {
    case "invalid_credentials":
      return "Correo o contraseña incorrectos.";
    case "email_not_confirmed":
      return "Debes confirmar tu correo antes de iniciar sesión.";
    case "user_already_exists":
    case "email_exists":
      return "Ya existe una cuenta con este correo.";
    case "weak_password":
      return "La contraseña es demasiado débil. Usa al menos 8 caracteres combinando letras y números.";
    case "over_request_rate_limit":
    case "over_email_send_rate_limit":
      return new RateLimitError().message;
    case "signup_disabled":
      return "El registro está deshabilitado en este momento.";
    case "email_address_invalid":
      return "Escribe un correo válido.";
    default:
      console.error(`[auth:${context}]`, error.code, error.status, error.message);
      return context === "signin"
        ? "No pudimos iniciar sesión. Inténtalo de nuevo en unos minutos."
        : "No pudimos crear tu cuenta. Inténtalo de nuevo en unos minutos.";
  }
}

async function enforceLimit(key: string, limit: number, windowSeconds: number, message: string): Promise<void> {
  const result = await rateLimit(key, limit, windowSeconds);
  if (!result.allowed) throw new RateLimitError(message);
}

/**
 * Inicia sesión con correo y contraseña (fija las cookies httpOnly de la sesión).
 * Devuelve la ruta a la que redirigir. Lanza `DomainError` con un mensaje para el usuario.
 */
export async function signInWithPassword(input: { email: string; password: string; next?: string }): Promise<string> {
  const ip = await getClientIp();
  await enforceLimit(
    `login:${ip}`,
    LOGIN_IP_LIMIT,
    WINDOW_SECONDS,
    "Demasiados intentos de inicio de sesión. Espera un minuto e inténtalo de nuevo.",
  );
  await enforceLimit(
    `login-email:${input.email}`,
    LOGIN_EMAIL_LIMIT,
    LOGIN_EMAIL_WINDOW_SECONDS,
    "Demasiados intentos de inicio de sesión para esta cuenta. Espera unos minutos e inténtalo de nuevo.",
  );

  const supabase = await createSupabaseServerClient();
  const { data, error } = await supabase.auth.signInWithPassword({
    email: input.email,
    password: input.password,
  });
  if (error || !data.user) {
    throw new DomainError(error ? authErrorMessage(error, "signin") : "Correo o contraseña incorrectos.");
  }

  const row = await findProfileById(supabase, data.user.id).catch(() => null);
  const home = row && isStaffRole(toRole(row.rol)) ? "/docente" : "/cursos";
  return safeRedirectPath(input.next, home);
}

export type SignUpOutcome = { status: "signed_in"; destination: string } | { status: "confirmation_required" };

/** Crea la cuenta (el trigger `crear_perfil_nuevo_usuario` crea el perfil con los metadatos). */
export async function signUpWithPassword(input: {
  fullName: string;
  email: string;
  password: string;
  role: "student" | "guardian";
  grade?: 10 | 11;
  next?: string;
}): Promise<SignUpOutcome> {
  const ip = await getClientIp();
  await enforceLimit(
    `signup:${ip}`,
    SIGNUP_IP_LIMIT,
    WINDOW_SECONDS,
    "Demasiados registros desde esta conexión. Espera un minuto e inténtalo de nuevo.",
  );

  const supabase = await createSupabaseServerClient();
  const { data, error } = await supabase.auth.signUp({
    email: input.email,
    password: input.password,
    options: {
      // El trigger crear_perfil_nuevo_usuario solo acepta estudiante|acudiente (cualquier otro valor → estudiante).
      data: {
        nombre_completo: input.fullName,
        rol: toDbSignUpRole(input.role),
        grado: input.role === "student" ? (input.grade ?? null) : null,
      },
    },
  });
  if (error) throw new DomainError(authErrorMessage(error, "signup"));
  // Con protección contra enumeración, GoTrue devuelve un usuario sin identidades si el correo ya existe.
  if (data.user && data.user.identities && data.user.identities.length === 0) {
    throw new DomainError("Ya existe una cuenta con este correo.");
  }
  // GoTrue exige confirmar el correo (ENABLE_EMAIL_AUTOCONFIRM=false): no hay sesión todavía.
  if (!data.session) return { status: "confirmation_required" };
  return { status: "signed_in", destination: safeRedirectPath(input.next, "/cursos") };
}

/** Cierra la sesión local (borra las cookies). Nunca lanza: registra el error y sigue. */
export async function signOut(): Promise<void> {
  try {
    const supabase = await createSupabaseServerClient();
    const { error } = await supabase.auth.signOut({ scope: "local" });
    if (error) console.error("[auth:signout]", error.code, error.message);
  } catch (error) {
    console.error("[auth:signout]", error);
  }
}
