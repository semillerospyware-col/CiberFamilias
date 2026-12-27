import { TriangleExclamationPoint } from "lucide-react";
import type { ConceptStat } from "@/domain/types";
import { cn } from "@/lib/utils";

const THRESHOLD = 0.4;

/** Barras horizontales de tasa de error por concepto con umbral del 40 %. */
export function ConceptChart({ concepts }: { concepts: ConceptStat[] }) {
  if (concepts.length === 0) {
    return (
      <p className="p-3 text-sm text-gray-900">Aún no hay respuestas suficientes para calcular falencias.</p>
    );
  }

  const sorted = [...concepts].sort((a, b) => b.errorRate - a.errorRate);
  const weak = sorted.filter((c) => c.errorRate > THRESHOLD).length;

  return (
    <>
      <div className="flex flex-wrap items-center justify-between gap-x-4 gap-y-1 border-b border-gray-400 px-3 py-1.5 text-xs text-gray-900">
        <p className="flex items-center gap-1.5">
          {weak > 0 ? (
            <>
              <TriangleExclamationPoint className="size-3.5 text-error" aria-hidden="true" />
              <span>
                <strong className="font-semibold text-gray-1000">{weak}</strong>{" "}
                {weak === 1 ? "concepto supera" : "conceptos superan"} el 40 % de error.
              </span>
            </>
          ) : (
            "Ningún concepto supera el 40 % de error."
          )}
        </p>
        <p className="flex items-center gap-1.5">
          <span className="inline-block h-3 w-px bg-gray-1000/60" aria-hidden="true" />
          Umbral de alerta: 40 %
        </p>
      </div>
      <ul className="flex flex-col py-1">
        {sorted.map((c) => {
          const pct = Math.round(c.errorRate * 100);
          const isWeak = c.errorRate > THRESHOLD;
          return (
            <li
              key={c.concept}
              className="grid grid-cols-[minmax(0,1fr)_minmax(4rem,1fr)_7.5rem] items-center gap-3 px-3 py-1 text-[13px]"
            >
              <span className="leading-tight font-medium">
                {c.concept}
                {isWeak ? <span className="font-normal text-error"> · Falencia</span> : null}
              </span>
              <div className="relative h-1.5 rounded-full bg-gray-300" aria-hidden="true">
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
              <span className="text-right font-mono text-xs whitespace-nowrap text-gray-900">
                <span className={cn(isWeak && "text-error")}>{pct} %</span>
                <span aria-hidden="true"> · {c.answers} resp.</span>
                <span className="sr-only"> de error en {c.answers} respuestas</span>
              </span>
            </li>
          );
        })}
      </ul>
    </>
  );
}
