import "server-only";
import { cache } from "react";
import { getCurrentUser } from "@/server/services/auth";

/** Usuario actual deduplicado por petición (varios componentes lo leen). */
export const getSessionUser = cache(getCurrentUser);
