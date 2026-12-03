import "server-only";
import { z } from "zod";

/**
 * Variables de entorno del servidor (ARQUITECTURA.md §4), validadas con zod.
 * Se validan de forma perezosa (al primer uso) para no romper `next build`
 * cuando el entorno de compilación no tiene todas las variables.
 */
const schema = z.object({
  NEXT_PUBLIC_SUPABASE_URL: z.url({ error: "NEXT_PUBLIC_SUPABASE_URL debe ser una URL válida" }),
  NEXT_PUBLIC_SUPABASE_ANON_KEY: z
    .string({ error: "NEXT_PUBLIC_SUPABASE_ANON_KEY es obligatoria" })
    .min(1, "NEXT_PUBLIC_SUPABASE_ANON_KEY es obligatoria"),
  // URL que usa el servidor de Next para hablar con Kong (en Docker: http://kong:8000).
  SUPABASE_INTERNAL_URL: z.url().optional(),
  SUPABASE_SERVICE_ROLE_KEY: z.string().min(1).optional(),
  VALKEY_URL: z.string().min(1).default("redis://localhost:6379"),
  APP_URL: z.url().default("http://localhost:3000"),
  NODE_ENV: z.enum(["development", "production", "test"]).default("development"),
});

export interface ServerEnv {
  NEXT_PUBLIC_SUPABASE_URL: string;
  NEXT_PUBLIC_SUPABASE_ANON_KEY: string;
  /** Siempre definida: cae a NEXT_PUBLIC_SUPABASE_URL si no se configuró. */
  SUPABASE_INTERNAL_URL: string;
  SUPABASE_SERVICE_ROLE_KEY: string | undefined;
  VALKEY_URL: string;
  APP_URL: string;
  NODE_ENV: "development" | "production" | "test";
}

let cached: ServerEnv | null = null;

/** Trata cadenas vacías como "no definida" (habitual en archivos .env). */
function readRaw(): Record<string, string | undefined> {
  const keys = Object.keys(schema.shape) as (keyof typeof schema.shape)[];
  const raw: Record<string, string | undefined> = {};
  for (const key of keys) {
    const value = process.env[key];
    raw[key] = value === undefined || value.trim() === "" ? undefined : value.trim();
  }
  return raw;
}

export function getEnv(): ServerEnv {
  if (cached) return cached;
  const parsed = schema.safeParse(readRaw());
  if (!parsed.success) {
    const details = parsed.error.issues
      .map((issue) => `  - ${issue.path.join(".") || "(raíz)"}: ${issue.message}`)
      .join("\n");
    throw new Error(
      `Configuración inválida de variables de entorno (ver plataforma/ARQUITECTURA.md §4):\n${details}`,
    );
  }
  const data = parsed.data;
  cached = {
    ...data,
    SUPABASE_INTERNAL_URL: (data.SUPABASE_INTERNAL_URL ?? data.NEXT_PUBLIC_SUPABASE_URL).replace(/\/+$/, ""),
    SUPABASE_SERVICE_ROLE_KEY: data.SUPABASE_SERVICE_ROLE_KEY,
  };
  return cached;
}
