import "server-only";
import type { ActivityForPlay } from "@/domain/types";
import type { ActivityRow, LessonContentRow } from "@/server/repositories/lessons.repository";

const byPosition = <T extends { position: number }>(a: T, b: T) => a.position - b.position;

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

/** Normaliza `activities.config` (jsonb libre) al formato del DTO. */
export function toActivityConfig(config: unknown): ActivityForPlay["config"] {
  if (!config || typeof config !== "object" || Array.isArray(config)) return {};
  const raw = config as Record<string, unknown>;
  const result: ActivityForPlay["config"] = {};
  if (Array.isArray(raw.words)) {
    result.words = raw.words.filter((word): word is string => typeof word === "string");
  }
  const gridSize = raw.grid_size ?? raw.gridSize;
  if (typeof gridSize === "number" && Number.isFinite(gridSize)) {
    result.gridSize = gridSize;
  }
  return result;
}

export function toActivityForPlay(row: ActivityRow): ActivityForPlay {
  return {
    id: row.id,
    type: row.type,
    title: row.title,
    instructions: row.instructions ?? "",
    passingScore: row.passing_score,
    config: toActivityConfig(row.config),
    questions: [...row.questions].sort(byPosition).map((question) => ({
      id: question.id,
      prompt: question.prompt,
      concept: question.concept ?? null,
      options: [...question.question_options].sort(byPosition).map((option) => ({
        id: option.id,
        label: option.label,
      })),
    })),
  };
}

export function toLessonContent(row: LessonContentRow, activity: ActivityRow | null): LessonContent {
  return {
    id: row.id,
    slug: row.slug,
    title: row.title,
    contentMd: row.content_md ?? "",
    videoUrl: row.video_url ?? null,
    estimatedMinutes: row.estimated_minutes ?? 0,
    activity: activity ? toActivityForPlay(activity) : null,
  };
}
