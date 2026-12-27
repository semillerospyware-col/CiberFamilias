// Sin "use client" a propósito: este módulo NO es una frontera cliente. Solo lo importan
// componentes cliente (quiz-game, word-search-game), así que ya se ejecuta en el cliente y
// `onRetry` (una función) nunca cruza la frontera servidor → cliente. No importarlo desde
// un Server Component: usa hooks.
import { useEffect, useRef, type ReactNode } from "react";
import { CircleCheck, CircleX, RotateCcw } from "lucide-react";
import type { AttemptResult } from "@/domain/types";
import { Button } from "@/components/ui/button";
import { Progress } from "@/components/ui/progress";
import { cn, formatClock } from "@/lib/utils";
import { StarRating } from "./star-rating";

type Props = {
  result: AttemptResult;
  passingScore: number;
  durationSeconds: number;
  onRetry: () => void;
  children?: ReactNode;
};

/** Pantalla de resultado común a todos los juegos. */
export function ResultSummary({ result, passingScore, durationSeconds, onRetry, children }: Props) {
  const headingRef = useRef<HTMLHeadingElement>(null);

  // Lleva el foco al resultado para lectores de pantalla y teclado.
  useEffect(() => {
    headingRef.current?.focus();
  }, []);

  return (
    <div className="flex flex-col gap-5">
      <div aria-live="polite" className="flex flex-col gap-3">
        <div className="flex flex-wrap items-center gap-3">
          {result.passed ? (
            <CircleCheck className="size-6 text-success" aria-hidden="true" />
          ) : (
            <CircleX className="size-6 text-error" aria-hidden="true" />
          )}
          <h3 ref={headingRef} tabIndex={-1} className="text-subheading focus:outline-none">
            {result.passed ? "¡Aprobaste!" : "Aún no apruebas"}
          </h3>
        </div>

        <div className="grid grid-cols-3 gap-px overflow-hidden rounded-xl border border-gray-400 bg-gray-400">
          <Stat
            label="Puntaje"
            value={`${result.score}`}
            suffix="/100"
            highlight={result.passed ? "success" : "error"}
          />
          <Stat label="Aciertos" value={`${result.correctCount}`} suffix={`/${result.totalCount}`} />
          <Stat label="Tiempo" value={formatClock(durationSeconds)} />
        </div>

        <div className="flex flex-col gap-2">
          <Progress
            value={result.score}
            label="Puntaje obtenido"
            tone={result.passed ? "success" : "error"}
          />
          <p className="text-[13px] text-gray-900">
            Necesitas {passingScore} puntos para aprobar.{" "}
            {result.passed ? "¡Buen trabajo!" : "Revisa la retroalimentación y vuelve a intentarlo."}
          </p>
        </div>
      </div>

      {children}

      <div className="flex flex-col gap-4 border-t border-gray-400 pt-4 sm:flex-row sm:items-end sm:justify-between">
        <StarRating attemptId={result.attemptId} />
        <Button variant="secondary" onClick={onRetry}>
          <RotateCcw aria-hidden="true" />
          Reintentar
        </Button>
      </div>
    </div>
  );
}

function Stat({
  label,
  value,
  suffix,
  highlight,
}: {
  label: string;
  value: string;
  suffix?: string;
  highlight?: "success" | "error";
}) {
  return (
    <div className="flex flex-col gap-0.5 bg-background px-3 py-2">
      <span className="text-[13px] text-gray-900">{label}</span>
      <span
        className={cn(
          "font-mono text-xl font-semibold tracking-tight",
          highlight === "success" && "text-success",
          highlight === "error" && "text-error",
        )}
      >
        {value}
        {suffix ? <span className="text-sm font-normal text-gray-900">{suffix}</span> : null}
      </span>
    </div>
  );
}
