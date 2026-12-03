import Link from "next/link";
import { Check, Gamepad2 } from "lucide-react";
import type { ModuleWithLessons } from "@/domain/types";
import { cn, formatMinutes } from "@/lib/utils";

type SyllabusProps = {
  courseSlug: string;
  modules: ModuleWithLessons[];
  currentLessonSlug?: string;
  compact?: boolean;
};

/** Temario por módulos con estado de cada lección. */
export function Syllabus({ courseSlug, modules, currentLessonSlug, compact = false }: SyllabusProps) {
  return (
    <ol className="flex flex-col gap-6">
      {modules.map((mod) => {
        const done = mod.lessons.filter((l) => l.completed).length;
        return (
          <li key={mod.id} className="flex flex-col gap-3">
            <div className="flex items-baseline justify-between gap-4">
              <h3 className={cn("font-semibold tracking-[-0.01em]", compact ? "text-sm" : "text-base")}>
                <span className="mr-2 font-mono text-xs font-normal text-gray-900">
                  {String(mod.position).padStart(2, "0")}
                </span>
                {mod.title}
              </h3>
              <span className="shrink-0 font-mono text-xs text-gray-900">
                {done}/{mod.lessons.length}
              </span>
            </div>
            {!compact && mod.summary ? <p className="text-sm text-gray-900">{mod.summary}</p> : null}
            <ol className="flex flex-col divide-y divide-gray-400 overflow-hidden rounded-xl border border-gray-400">
              {mod.lessons.map((lesson) => {
                const current = lesson.slug === currentLessonSlug;
                return (
                  <li key={lesson.id}>
                    <Link
                      href={`/cursos/${courseSlug}/${lesson.slug}`}
                      aria-current={current ? "page" : undefined}
                      className={cn(
                        "flex items-center gap-3 px-4 py-3 text-sm transition-colors duration-150 hover:bg-gray-100 focus-visible:-outline-offset-2",
                        current && "bg-gray-200 hover:bg-gray-200",
                      )}
                    >
                      <span
                        className={cn(
                          "flex size-5 shrink-0 items-center justify-center rounded-full border",
                          lesson.completed
                            ? "border-success bg-success text-background"
                            : "border-gray-500 text-transparent",
                        )}
                      >
                        <Check className="size-3" strokeWidth={3} aria-hidden="true" />
                      </span>
                      <span className="min-w-0 flex-1">
                        <span
                          className={cn(
                            "block truncate",
                            current ? "font-medium text-gray-1000" : "text-gray-1000",
                          )}
                        >
                          {lesson.title}
                        </span>
                        <span className="sr-only">{lesson.completed ? " (completada)" : " (pendiente)"}</span>
                      </span>
                      {lesson.hasActivity ? (
                        <Gamepad2
                          className="size-4 shrink-0 text-gray-900"
                          aria-label="Incluye actividad"
                          role="img"
                        />
                      ) : null}
                      {!compact ? (
                        <span className="w-14 shrink-0 text-right font-mono text-xs text-gray-900">
                          {formatMinutes(lesson.estimatedMinutes)}
                        </span>
                      ) : null}
                    </Link>
                  </li>
                );
              })}
            </ol>
          </li>
        );
      })}
    </ol>
  );
}
