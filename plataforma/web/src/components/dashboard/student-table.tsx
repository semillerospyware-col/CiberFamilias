import { connection } from "next/server";
import type { StudentProgressRow } from "@/domain/types";
import { stickyHeadClasses } from "@/components/ui/panel";
import { Progress } from "@/components/ui/progress";
import { cn, daysSince, roleLabel } from "@/lib/utils";

const INACTIVE_DAYS = 7;

/** Marca de tiempo de la petición (se llama tras `connection()`). */
function requestTime(): number {
  return Date.now();
}

function lastActivityText(days: number): string {
  if (days <= 0) return "Hoy";
  if (days === 1) return "Ayer";
  return `hace ${days} días`;
}

/** Tabla de progreso por estudiante con alerta de inactividad (> 7 días). */
export async function StudentTable({ students }: { students: StudentProgressRow[] }) {
  // La fecha actual depende de la petición.
  await connection();
  const now = requestTime();

  if (students.length === 0) {
    return <p className="p-3 text-sm text-gray-900">Todavía no hay estudiantes ni familias registradas.</p>;
  }

  const rows = students.map((s) => {
    const days = s.lastActivityAt ? daysSince(s.lastActivityAt, now) : null;
    return { ...s, days, inactive: days === null || days > INACTIVE_DAYS };
  });
  const inactiveCount = rows.filter((r) => r.inactive).length;

  return (
    <>
      <p className="border-b border-gray-400 px-3 py-1.5 text-xs text-gray-900">
        <strong className="font-semibold text-gray-1000">{inactiveCount}</strong> de {rows.length}{" "}
        {inactiveCount === 1 ? "persona lleva" : "personas llevan"} más de {INACTIVE_DAYS} días sin actividad.
      </p>
      <table className="w-full min-w-[416px] text-[13px]">
        <caption className="sr-only">Progreso por estudiante y familia</caption>
        <thead className={stickyHeadClasses}>
          <tr>
            <th scope="col" className="px-3 py-1.5 font-medium">
              Nombre
            </th>
            <th scope="col" className="px-3 py-1.5 font-medium">
              Rol y grado
            </th>
            <th scope="col" className="w-[28%] px-3 py-1.5 font-medium">
              Progreso
            </th>
            <th scope="col" className="px-3 py-1.5 font-medium">
              Última actividad
            </th>
          </tr>
        </thead>
        <tbody className="divide-y divide-gray-400">
          {rows.map((s) => (
            <tr key={s.userId} className={cn(s.inactive && "bg-warning/5")}>
              <th scope="row" className="px-3 py-1.5 text-left leading-tight font-medium">
                {s.fullName}
                {s.futureGoal ? (
                  <span className="block text-xs font-normal wrap-break-word text-gray-900">Quiere ser: {s.futureGoal}</span>
                ) : null}
              </th>
              <td className="px-3 py-1.5 leading-tight whitespace-nowrap text-gray-900">
                {roleLabel[s.role]}
                {s.grade ? ` · ${s.grade}.°` : ""}
              </td>
              <td className="px-3 py-1.5">
                <div className="flex items-center gap-2">
                  <Progress
                    value={s.percent}
                    label={`Progreso de ${s.fullName}`}
                    size="sm"
                    tone={s.percent >= 100 ? "success" : "neutral"}
                    className="min-w-8"
                  />
                  <span className="shrink-0 text-right font-mono text-xs whitespace-nowrap text-gray-900">
                    {Math.round(s.percent)} % · {s.completedLessons}/{s.totalLessons}
                  </span>
                </div>
              </td>
              {/* El color y la palabra «Inactivo» van juntos: la alerta no depende solo del color. */}
              <td
                className={cn(
                  "px-3 py-1.5 leading-tight whitespace-nowrap",
                  s.inactive ? "text-warning" : "text-gray-900",
                )}
              >
                {s.inactive ? "Inactivo · " : ""}
                {s.days === null ? "nunca" : lastActivityText(s.days)}
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </>
  );
}
