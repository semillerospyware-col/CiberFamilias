import "server-only";
import type { ActivityForPlay } from "@/domain/types";
import type { ActivityRow, LessonContentRow } from "@/server/repositories/lessons.repository";
import { toActivityType } from "./enums.mapper";

const byPosicion = <T extends { posicion: number }>(a: T, b: T) => a.posicion - b.posicion;

/** Contenido cacheable de una lección (igual para todos los usuarios). */
export interface LessonContent {
  id: string;
  slug: string;
  title: string;
  contentMd: string;
  videoUrl: string | null;
  estimatedMinutes: number;
  activity: ActivityForPlay | null;
}

/** Normaliza `actividades.configuracion` (jsonb libre) al formato del DTO. */
export function toActivityConfig(config: unknown): ActivityForPlay["config"] {
  if (!config || typeof config !== "object" || Array.isArray(config)) return {};
  const raw = config as Record<string, unknown>;
  const result: ActivityForPlay["config"] = {};
  if (Array.isArray(raw.palabras)) {
    result.words = raw.palabras.filter((word): word is string => typeof word === "string");
  }
  const gridSize = raw.tamano_cuadricula ?? raw.gridSize;
  if (typeof gridSize === "number" && Number.isFinite(gridSize)) {
    result.gridSize = gridSize;
  }
  return result;
}

export function toActivityForPlay(row: ActivityRow): ActivityForPlay {
  return {
    id: row.id,
    type: toActivityType(row.tipo),
    title: row.titulo,
    instructions: row.instrucciones ?? "",
    passingScore: row.puntaje_aprobacion,
    config: toActivityConfig(row.configuracion),
    questions: [...row.preguntas].sort(byPosicion).map((question) => ({
      id: question.id,
      prompt: question.enunciado,
      concept: question.concepto ?? null,
      options: [...question.opciones_pregunta].sort(byPosicion).map((option) => ({
        id: option.id,
        label: option.texto,
      })),
    })),
  };
}

export function toLessonContent(row: LessonContentRow, activity: ActivityRow | null): LessonContent {
  return {
    id: row.id,
    slug: row.slug,
    title: row.titulo,
    contentMd: row.contenido_md ?? "",
    videoUrl: row.url_video ?? null,
    estimatedMinutes: row.minutos_estimados ?? 0,
    activity: activity ? toActivityForPlay(activity) : null,
  };
}
