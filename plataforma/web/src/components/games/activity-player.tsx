import { Gamepad2 } from "lucide-react";
import type { ActivityForPlay } from "@/domain/types";
import { Badge } from "@/components/ui/badge";
import { activityTypeLabel, cn } from "@/lib/utils";
import { QuizGame } from "./quiz-game";
import { WordSearchGame } from "./word-search-game";

/** Contenedor común de las actividades; elige el juego según el tipo. */
export function ActivityPlayer({ activity, className }: { activity: ActivityForPlay; className?: string }) {
  return (
    <section
      aria-labelledby={`actividad-${activity.id}`}
      className={cn(
        "@container relative flex flex-col gap-3 rounded-xl border border-gray-400 bg-background-2 p-4 [scrollbar-width:thin]",
        className,
      )}
    >
      <header className="flex flex-col gap-1.5">
        <div className="flex flex-wrap items-center gap-2">
          <h2 id={`actividad-${activity.id}`} className="text-subheading mr-auto">
            {activity.title}
          </h2>
          <Badge>
            <Gamepad2 aria-hidden="true" />
            Actividad
          </Badge>
          <Badge tone="accent">{activityTypeLabel[activity.type]}</Badge>
          <span className="font-mono text-xs text-gray-900">Aprueba con {activity.passingScore}/100</span>
        </div>
        {activity.instructions ? (
          <p className="text-[13px] leading-snug text-gray-900">{activity.instructions}</p>
        ) : null}
      </header>
      {activity.type === "word_search" ? (
        <WordSearchGame key={activity.id} activity={activity} />
      ) : (
        <QuizGame key={activity.id} activity={activity} />
      )}
    </section>
  );
}
