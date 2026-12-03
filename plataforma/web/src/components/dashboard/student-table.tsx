import { connection } from "next/server";
import type { StudentProgressRow } from "@/domain/types";
import { Badge } from "@/components/ui/badge";
import { Progress } from "@/components/ui/progress";
import { cn, daysSince, roleLabel } from "@/lib/utils";

const INACTIVE_DAYS = 7;

/** Marca de tiempo de la petición (se llama tras `connection()`). */
function requestTime(): number {
  return Date.now();
}

function lastActivityText(days: number | null): string {
  if (days === null) return "Sin actividad";
  if (days <= 0) return "Hoy";
  if (days === 1) return "Ayer";
  return `Hace ${days} días`;
}

/** Tabla de progreso por estudiante con alerta de inactividad (> 7 días). */
export async function StudentTable({ students }: { students: StudentProgressRow[] }) {
  // La fecha actual depende de la petición.
  await connection();
  const now = requestTime();

  if (students.length === 0) {
    return <p className="text-sm text-gray-900">Todavía no hay estudiantes ni familias registradas.</p>;
  }

  const rows = students.map((s) => {
    const days = s.lastActivityAt ? daysSince(s.lastActivityAt, now) : null;
    return { ...s, days, inactive: days === null || days > INACTIVE_DAYS };
  });
  const inactiveCount = rows.filter((r) => r.inactive).length;

  return (
    <div className="flex flex-col gap-4">
      <p className="text-sm text-gray-900">
        <strong className="font-semibold text-gray-1000">{inactiveCount}</strong> de {rows.length}{" "}
        {inactiveCount === 1 ? "persona lleva" : "personas llevan"} más de {INACTIVE_DAYS} días sin actividad.
      </p>
      <div className="overflow-x-auto rounded-xl border border-gray-400">
        <table className="w-full min-w-[680px] text-sm">
          <caption className="sr-only">Progreso por estudiante y familia</caption>
          <thead className="bg-gray-100 text-left text-[13px] text-gray-900">
            <tr>
              <th scope="col" className="px-4 py-3 font-medium">
                Nombre
              </th>
              <th scope="col" className="px-4 py-3 font-medium">
                Rol
              </th>
              <th scope="col" className="px-4 py-3 font-medium">
                Grado
              </th>
              <th scope="col" className="w-[26%] px-4 py-3 font-medium">
                Progreso
              </th>
              <th scope="col" className="px-4 py-3 font-medium">
                Última actividad
              </th>
            </tr>
          </thead>
          <tbody className="divide-y divide-gray-400">
            {rows.map((s) => (
              <tr key={s.userId} className={cn(s.inactive && "bg-warning/5")}>
                <th scope="row" className="px-4 py-3 text-left font-medium">
                  {s.fullName}
                </th>
                <td className="px-4 py-3 text-gray-900">{roleLabel[s.role]}</td>
                <td className="px-4 py-3 font-mono text-gray-900">{s.grade ? `${s.grade}.°` : "—"}</td>
                <td className="px-4 py-3">
                  <div className="flex items-center gap-3">
                    <Progress
                      value={s.percent}
                      label={`Progreso de ${s.fullName}`}
                      size="sm"
                      tone={s.percent >= 100 ? "success" : "neutral"}
                    />
                    <span className="w-24 shrink-0 text-right font-mono text-[13px] text-gray-900">
                      {Math.round(s.percent)} % · {s.completedLessons}/{s.totalLessons}
                    </span>
                  </div>
                </td>
                <td className="px-4 py-3 whitespace-nowrap">
                  <span className="inline-flex items-center gap-2">
                    <span className={cn(s.inactive ? "text-warning" : "text-gray-900")}>
                      {lastActivityText(s.days)}
                    </span>
                    {s.inactive ? <Badge tone="warning">Inactivo</Badge> : null}
                  </span>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}
