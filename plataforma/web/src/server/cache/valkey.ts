import "server-only";
import Valkey from "iovalkey";
import { getEnv } from "@/server/env";

/**
 * Cliente Valkey (caché y rate limiting). Valkey es OPCIONAL para la app:
 * si no responde, la caché degrada a leer de la BD y el rate limit deja pasar (fail-open).
 */

const KEY_PREFIX = "cf:";
/** Tiempo máximo que esperamos a Valkey por operación antes de degradar. */
const OP_TIMEOUT_MS = 400;

const globalForValkey = globalThis as unknown as {
  __cfValkey?: Valkey;
  __cfValkeyLastErrorLog?: number;
};

function getClient(): Valkey {
  if (globalForValkey.__cfValkey) return globalForValkey.__cfValkey;

  const client = new Valkey(getEnv().VALKEY_URL, {
    lazyConnect: true,
    connectTimeout: 1_000,
    commandTimeout: OP_TIMEOUT_MS,
    maxRetriesPerRequest: 1,
    // Reintenta la conexión en segundo plano con backoff (máx. 5 s).
    retryStrategy: (times) => Math.min(times * 250, 5_000),
  });

  client.on("error", (error: Error) => {
    // Evita inundar los logs cuando Valkey está caído: como mucho un mensaje cada 30 s.
    const now = Date.now();
    if (!globalForValkey.__cfValkeyLastErrorLog || now - globalForValkey.__cfValkeyLastErrorLog > 30_000) {
      globalForValkey.__cfValkeyLastErrorLog = now;
      console.warn(`[valkey] sin conexión, se degrada sin caché: ${error.message}`);
    }
  });

  // Se guarda en globalThis para sobrevivir al hot reload en desarrollo.
  globalForValkey.__cfValkey = client;
  return client;
}

/**
 * Devuelve el cliente si merece la pena intentar la operación. Si Valkey está
 * reconectando (caído), devuelve null para no añadir latencia a cada petición.
 */
function usableClient(): Valkey | null {
  let client: Valkey;
  try {
    client = getClient();
  } catch (error) {
    console.warn("[valkey] no se pudo crear el cliente:", error);
    return null;
  }
  switch (client.status) {
    case "ready":
    case "connecting":
    case "connect":
      return client;
    case "wait":
      // Conexión perezosa: el primer uso la inicia.
      client.connect().catch(() => {});
      return client;
    default:
      // reconnecting | close | end
      return null;
  }
}

async function withTimeout<T>(operation: Promise<T>, ms = OP_TIMEOUT_MS): Promise<T> {
  let timer: ReturnType<typeof setTimeout> | undefined;
  const timeout = new Promise<never>((_, reject) => {
    timer = setTimeout(() => reject(new Error(`Valkey no respondió en ${ms} ms`)), ms);
  });
  try {
    return await Promise.race([operation, timeout]);
  } finally {
    clearTimeout(timer);
  }
}

function prefixed(key: string): string {
  return key.startsWith(KEY_PREFIX) ? key : `${KEY_PREFIX}${key}`;
}

/**
 * Cache-aside con TTL. Si Valkey falla en lectura o escritura se llama al loader
 * directamente (degradación elegante). Los errores del loader sí se propagan.
 * No se cachean `null`/`undefined`.
 */
export async function cacheAside<T>(key: string, ttlSeconds: number, loader: () => Promise<T>): Promise<T> {
  const fullKey = prefixed(key);
  const client = usableClient();

  if (client) {
    try {
      const hit = await withTimeout(client.get(fullKey));
      if (hit !== null) return JSON.parse(hit) as T;
    } catch (error) {
      console.warn(`[valkey] lectura fallida de ${fullKey}:`, (error as Error).message);
    }
  }

  const value = await loader();

  if (client && value !== null && value !== undefined) {
    try {
      await withTimeout(client.set(fullKey, JSON.stringify(value), "EX", ttlSeconds));
    } catch (error) {
      console.warn(`[valkey] escritura fallida de ${fullKey}:`, (error as Error).message);
    }
  }

  return value;
}

/** Borra claves de la caché. Ignora errores (la entrada expirará por TTL). */
export async function invalidate(keys: string | string[]): Promise<void> {
  const list = (Array.isArray(keys) ? keys : [keys]).map(prefixed);
  if (list.length === 0) return;
  const client = usableClient();
  if (!client) return;
  try {
    await withTimeout(client.del(...list));
  } catch (error) {
    console.warn("[valkey] invalidación fallida:", (error as Error).message);
  }
}

export interface RateLimitResult {
  allowed: boolean;
  /** Número de usos en la ventana actual (0 si Valkey no respondió). */
  count: number;
  limit: number;
}

/**
 * Rate limit de ventana fija: INCR + EXPIRE (NX) en una transacción.
 *
 * FAIL-OPEN (decisión documentada): si Valkey no responde, la acción SE PERMITE.
 * Preferimos no bloquear a estudiantes por una caída de la caché; la BD sigue
 * protegida por RLS y las RPC validan los datos.
 */
export async function rateLimit(key: string, limit: number, windowSeconds: number): Promise<RateLimitResult> {
  const fullKey = prefixed(`rl:${key}`);
  const client = usableClient();
  if (!client) return { allowed: true, count: 0, limit };

  try {
    const results = await withTimeout(client.multi().incr(fullKey).expire(fullKey, windowSeconds, "NX").exec());
    const incr = results?.[0];
    if (!incr || incr[0]) throw incr?.[0] ?? new Error("Respuesta vacía de Valkey");
    const count = Number(incr[1]);
    return { allowed: count <= limit, count, limit };
  } catch (error) {
    console.warn(`[valkey] rate limit no disponible para ${fullKey} (se permite):`, (error as Error).message);
    return { allowed: true, count: 0, limit };
  }
}

/** `true` si Valkey responde PONG a tiempo. */
export async function pingValkey(): Promise<boolean> {
  let client: Valkey;
  try {
    client = getClient();
  } catch {
    return false;
  }
  try {
    if (client.status === "wait") {
      await withTimeout(client.connect(), 1_000);
    } else if (client.status !== "ready" && client.status !== "connecting" && client.status !== "connect") {
      return false;
    }
    return (await withTimeout(client.ping(), 1_000)) === "PONG";
  } catch {
    return false;
  }
}
