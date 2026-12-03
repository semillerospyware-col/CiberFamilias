import { Star } from "lucide-react";
import type { ActivityStat } from "@/domain/types";
import { Badge } from "@/components/ui/badge";
import { activityTypeLabel, cn } from "@/lib/utils";

const LOW_RATING = 2.5;

const ratingFormatter = new Intl.NumberFormat("es-CO", {
  minimumFractionDigits: 1,
  maximumFractionDigits: 1,
});

/** Tabla con barras de puntaje promedio y calificación por actividad. */
export function ActivityTable({ activities }: { activities: ActivityStat[] }) {
  if (activities.length === 0) {
    return <p className="text-sm text-gray-900">Todavía no hay intentos registrados.</p>;
  }

  // Las actividades sin intentos van al final: su promedio 0 no significa que todos reprobaran.
  const sorted = [...activities].sort(
    (a, b) => Number(b.attempts > 0) - Number(a.attempts > 0) || b.avgScore - a.avgScore,
  );

  return (
    <div className="overflow-x-auto rounded-xl border border-gray-400">
      <table className="w-full min-w-[640px] text-sm">
        <caption className="sr-only">
          Puntaje promedio y calificación por actividad, de mayor a menor puntaje
        </caption>
        <thead className="bg-gray-100 text-left text-[13px] text-gray-900">
          <tr>
            <th scope="col" className="px-4 py-3 font-medium">
              Actividad
            </th>
            <th scope="col" className="px-4 py-3 font-medium">
              Tipo
            </th>
            <th scope="col" className="px-4 py-3 text-right font-medium">
              Intentos
            </th>
            <th scope="col" className="w-[28%] px-4 py-3 font-medium">
              Puntaje promedio
            </th>
            <th scope="col" className="px-4 py-3 font-medium">
              Calificación
            </th>
          </tr>
        </thead>
        <tbody className="divide-y divide-gray-400">
          {sorted.map((a) => {
            const score = Math.round(a.avgScore);
            const lowRating = a.avgRating !== null && a.avgRating < LOW_RATING;
            return (
              <tr key={a.activityId}>
                <th scope="row" className="px-4 py-3 text-left font-normal">
                  <span className="block font-medium">{a.title}</span>
                  <span className="block text-[13px] text-gray-900">{a.courseTitle}</span>
                </th>
                <td className="px-4 py-3">
                  <Badge>{activityTypeLabel[a.type]}</Badge>
                </td>
                <td className="px-4 py-3 text-right font-mono">{a.attempts}</td>
                <td className="px-4 py-3">
                  {a.attempts === 0 ? (
                    <span className="text-gray-900">Sin intentos</span>
                  ) : (
                    <div className="flex items-center gap-3">
                      <div className="h-2 flex-1 rounded-full bg-gray-300" aria-hidden="true">
                        <div
                          className={cn("h-full rounded-full", score >= 60 ? "bg-gray-1000" : "bg-warning")}
                          style={{ width: `${Math.min(100, Math.max(0, score))}%` }}
                        />
                      </div>
                      <span className="w-8 text-right font-mono">{score}</span>
                    </div>
                  )}
                </td>
                <td className="px-4 py-3 whitespace-nowrap">
                  {a.avgRating === null ? (
                    <span className="text-gray-900">Sin calificar</span>
                  ) : (
                    <span className="inline-flex items-center gap-2">
                      <span
                        className={cn("inline-flex items-center gap-1 font-mono", lowRating && "text-error")}
                      >
                        <Star
                          className={cn(
                            "size-3.5",
                            lowRating ? "fill-error text-error" : "fill-warning text-warning",
                          )}
                          aria-hidden="true"
                        />
                        {ratingFormatter.format(a.avgRating)}
                        <span className="sr-only"> de 5 estrellas</span>
                      </span>
                      {lowRating ? <Badge tone="error">Rediseñar</Badge> : null}
                    </span>
                  )}
                </td>
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}
