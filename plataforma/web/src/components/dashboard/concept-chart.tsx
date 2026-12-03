import { TriangleExclamationPoint } from "lucide-react";
import type { ConceptStat } from "@/domain/types";
import { Badge } from "@/components/ui/badge";
import { cn } from "@/lib/utils";

const THRESHOLD = 0.4;

/** Barras horizontales de tasa de error por concepto con umbral del 40 %. */
export function ConceptChart({ concepts }: { concepts: ConceptStat[] }) {
  if (concepts.length === 0) {
    return (
      <p className="text-sm text-gray-900">Aún no hay respuestas suficientes para calcular falencias.</p>
    );
  }

  const sorted = [...concepts].sort((a, b) => b.errorRate - a.errorRate);
  const weak = sorted.filter((c) => c.errorRate > THRESHOLD).length;

  return (
    <div className="flex flex-col gap-5">
      <p className="flex items-center gap-2 text-sm text-gray-900">
        {weak > 0 ? (
          <>
            <TriangleExclamationPoint className="size-4 text-error" aria-hidden="true" />
            <span>
              <strong className="font-semibold text-gray-1000">{weak}</strong>{" "}
              {weak === 1 ? "concepto supera" : "conceptos superan"} el 40 % de error.
            </span>
          </>
        ) : (
          "Ningún concepto supera el 40 % de error."
        )}
      </p>
      <ul className="flex flex-col gap-4">
        {sorted.map((c) => {
          const pct = Math.round(c.errorRate * 100);
          const isWeak = c.errorRate > THRESHOLD;
          return (
            <li key={c.concept} className="flex flex-col gap-1.5">
              <div className="flex items-center justify-between gap-3 text-sm">
                <span className="flex min-w-0 items-center gap-2">
                  <span className="truncate font-medium">{c.concept}</span>
                  {isWeak ? <Badge tone="error">Falencia</Badge> : null}
                </span>
                <span className="shrink-0 font-mono text-[13px] text-gray-900">
                  <span className={cn(isWeak && "text-error")}>{pct} %</span>
                  <span className="hidden sm:inline"> · {c.answers} resp.</span>
                  <span className="sr-only"> de error en {c.answers} respuestas</span>
                </span>
              </div>
              <div className="relative h-2 rounded-full bg-gray-300" aria-hidden="true">
                <div
                  className={cn("h-full rounded-full", isWeak ? "bg-error" : "bg-gray-700")}
                  style={{ width: `${Math.min(100, pct)}%` }}
                />
                {/* Marca del umbral del 40 % */}
                <div
                  className="absolute -top-1 -bottom-1 w-px bg-gray-1000/60"
                  style={{ left: `${THRESHOLD * 100}%` }}
                />
              </div>
            </li>
          );
        })}
      </ul>
      <p className="flex items-center gap-2 text-xs text-gray-900">
        <span className="inline-block h-3 w-px bg-gray-1000/60" aria-hidden="true" />
        Umbral de alerta: 40 %
      </p>
    </div>
  );
}
