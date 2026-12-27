"use client";

import { useEffect, useMemo, useRef, useState, useTransition, type KeyboardEvent } from "react";
import { Check, Flag, Timer } from "lucide-react";
import type { ActivityForPlay, AttemptResult } from "@/domain/types";
import { submitAttemptAction } from "@/server/actions/activities";
import { Button } from "@/components/ui/button";
import { cn, formatClock } from "@/lib/utils";
import { ResultSummary } from "./result-summary";
import { buildWordSearch, lineBetween, sameCells, type Cell } from "./word-search-grid";

type Props = { activity: ActivityForPlay };

const key = (r: number, c: number) => `${r}:${c}`;

/** Segundos transcurridos (mínimo 1) desde una marca de tiempo. */
function secondsSince(start: number): number {
  return Math.max(1, Math.round((Date.now() - start) / 1000));
}

/** Sopa de letras: clic (o Enter) en la primera y la última letra de cada palabra. */
export function WordSearchGame({ activity }: Props) {
  const { words, gridSize } = activity.config;
  const grid = useMemo(() => buildWordSearch(words ?? [], gridSize ?? 12), [words, gridSize]);

  const [found, setFound] = useState<string[]>([]);
  const [anchor, setAnchor] = useState<Cell | null>(null);
  const [hover, setHover] = useState<Cell | null>(null);
  const [focus, setFocus] = useState<Cell>([0, 0]);
  const [announce, setAnnounce] = useState("");
  const [elapsed, setElapsed] = useState(0);
  const [running, setRunning] = useState(true);
  const [result, setResult] = useState<AttemptResult | null>(null);
  const [duration, setDuration] = useState(0);
  const [error, setError] = useState<string | null>(null);
  const [pending, startTransition] = useTransition();
  const startRef = useRef(0);
  const elapsedAtStart = useRef(0);
  const cellRefs = useRef(new Map<string, HTMLButtonElement>());

  // Temporizador
  useEffect(() => {
    if (!running) return;
    startRef.current = Date.now() - elapsedAtStart.current * 1000;
    const id = window.setInterval(() => {
      setElapsed(Math.floor((Date.now() - startRef.current) / 1000));
    }, 1000);
    return () => window.clearInterval(id);
  }, [running]);

  const foundCells = useMemo(() => {
    const set = new Set<string>();
    for (const p of grid.placements) {
      if (found.includes(p.word)) for (const [r, c] of p.cells) set.add(key(r, c));
    }
    return set;
  }, [found, grid.placements]);

  const preview = useMemo(() => {
    if (!anchor) return new Set<string>();
    const target = hover ?? anchor;
    const line = lineBetween(anchor, target) ?? [anchor];
    return new Set(line.map(([r, c]) => key(r, c)));
  }, [anchor, hover]);

  function submit(foundWords: string[]) {
    setError(null);
    setRunning(false);
    const seconds = secondsSince(startRef.current);
    startTransition(async () => {
      const res = await submitAttemptAction({
        activityId: activity.id,
        answers: [],
        foundWords,
        durationSeconds: seconds,
      });
      if (res.ok) {
        setDuration(seconds);
        setResult(res.data);
      } else {
        setError(res.error);
        elapsedAtStart.current = seconds;
        setRunning(true);
      }
    });
  }

  function activate(cell: Cell) {
    if (!running || pending) return;
    if (!anchor) {
      setAnchor(cell);
      setAnnounce(`Inicio en fila ${cell[0] + 1}, columna ${cell[1] + 1}. Elige la última letra.`);
      return;
    }
    if (anchor[0] === cell[0] && anchor[1] === cell[1]) {
      setAnchor(null);
      setAnnounce("Selección cancelada.");
      return;
    }
    const line = lineBetween(anchor, cell);
    setAnchor(null);
    setHover(null);
    if (!line) {
      setAnnounce("Las letras deben estar en línea recta.");
      return;
    }
    const reversed = [...line].reverse();
    const match = grid.placements.find(
      (p) => !found.includes(p.word) && (sameCells(p.cells, line) || sameCells(p.cells, reversed)),
    );
    if (!match) {
      setAnnounce("Esa selección no es una de las palabras.");
      return;
    }
    const next = [...found, match.word];
    setFound(next);
    const remaining = grid.placements.length - next.length;
    setAnnounce(
      remaining === 0
        ? `¡Encontraste ${match.normalized}! Completaste la sopa de letras.`
        : `¡Encontraste ${match.normalized}! Faltan ${remaining}.`,
    );
    if (remaining === 0) submit(next);
  }

  function moveFocus(r: number, c: number) {
    const nr = Math.min(grid.size - 1, Math.max(0, r));
    const nc = Math.min(grid.size - 1, Math.max(0, c));
    setFocus([nr, nc]);
    if (anchor) setHover([nr, nc]);
    cellRefs.current.get(key(nr, nc))?.focus();
  }

  function onKeyDown(e: KeyboardEvent<HTMLButtonElement>, r: number, c: number) {
    const moves: Record<string, [number, number]> = {
      ArrowUp: [r - 1, c],
      ArrowDown: [r + 1, c],
      ArrowLeft: [r, c - 1],
      ArrowRight: [r, c + 1],
      Home: [r, 0],
      End: [r, grid.size - 1],
    };
    const m = moves[e.key];
    if (m) {
      e.preventDefault();
      moveFocus(m[0], m[1]);
    } else if (e.key === "Escape" && anchor) {
      e.preventDefault();
      setAnchor(null);
      setHover(null);
      setAnnounce("Selección cancelada.");
    }
  }

  function retry() {
    setResult(null);
    setFound([]);
    setAnchor(null);
    setHover(null);
    setError(null);
    setElapsed(0);
    elapsedAtStart.current = 0;
    setRunning(true);
  }

  if (grid.placements.length === 0) {
    return <p className="text-gray-900">Esta sopa de letras todavía no tiene palabras.</p>;
  }

  if (result) {
    return (
      <ResultSummary
        result={result}
        passingScore={activity.passingScore}
        durationSeconds={duration}
        onRetry={retry}
      >
        <div className="flex flex-col gap-3">
          <h4 className="text-sm font-medium">Palabras</h4>
          <ul className="flex flex-wrap gap-2">
            {grid.placements.map((p) => {
              const ok = found.includes(p.word);
              return (
                <li
                  key={p.word}
                  className={cn(
                    "inline-flex h-7 items-center gap-1 rounded-full border px-3 font-mono text-xs",
                    ok ? "border-success/40 text-success" : "border-gray-400 text-gray-900",
                  )}
                >
                  {ok ? <Check className="size-3" aria-hidden="true" /> : null}
                  {p.normalized}
                  <span className="sr-only">{ok ? " (encontrada)" : " (no encontrada)"}</span>
                </li>
              );
            })}
          </ul>
        </div>
      </ResultSummary>
    );
  }

  return (
    <div className="flex flex-col gap-4">
      <div className="flex flex-wrap items-center justify-between gap-3 text-[13px] text-gray-900">
        <span className="inline-flex items-center gap-1.5 font-mono">
          <Timer className="size-4" aria-hidden="true" />
          <span className="sr-only">Tiempo transcurrido: </span>
          <span>{formatClock(elapsed)}</span>
        </span>
        <span>
          {found.length} de {grid.placements.length} palabras
        </span>
      </div>

      <div className="grid gap-4 @lg:grid-cols-[minmax(0,1fr)_10rem]">
        <div
          role="grid"
          aria-label={`Sopa de letras de ${grid.size} por ${grid.size}. Usa las flechas para moverte y Enter para elegir la primera y la última letra.`}
          className="mx-auto grid w-full touch-manipulation self-start select-none gap-px overflow-hidden rounded-xl border border-gray-400 bg-gray-400"
          style={{
            gridTemplateColumns: `repeat(${grid.size}, minmax(0, 1fr))`,
            // También se limita por el alto visible, para jugar sin desplazarse en un portátil.
            maxWidth: `min(${grid.size * 2.75}rem, max(${grid.size * 1.5}rem, 100dvh - 22rem))`,
          }}
          onMouseLeave={() => anchor && setHover(null)}
        >
          {grid.letters.map((row, r) => (
            <div role="row" key={r} className="contents">
              {row.map((letter, c) => {
                const k = key(r, c);
                const isAnchor = anchor !== null && anchor[0] === r && anchor[1] === c;
                const isFound = foundCells.has(k);
                const inPreview = preview.has(k);
                const tabbable = focus[0] === r && focus[1] === c;
                return (
                  <div role="gridcell" key={k} className="contents">
                    <button
                      type="button"
                      ref={(el) => {
                        if (el) cellRefs.current.set(k, el);
                        else cellRefs.current.delete(k);
                      }}
                      tabIndex={tabbable ? 0 : -1}
                      aria-label={`${letter}, fila ${r + 1}, columna ${c + 1}${isFound ? ", parte de una palabra encontrada" : ""}`}
                      aria-pressed={isAnchor}
                      onClick={() => {
                        setFocus([r, c]);
                        activate([r, c]);
                      }}
                      onKeyDown={(e) => onKeyDown(e, r, c)}
                      onMouseEnter={() => anchor && setHover([r, c])}
                      onFocus={() => anchor && setHover([r, c])}
                      className={cn(
                        "flex aspect-square items-center justify-center font-mono text-[13px] font-medium transition-colors duration-100 focus-visible:z-10 focus-visible:-outline-offset-2 sm:text-base",
                        isAnchor
                          ? "bg-gray-1000 text-background"
                          : inPreview
                            ? "bg-gray-300 text-gray-1000"
                            : isFound
                              ? "bg-success/15 text-success"
                              : "bg-background text-gray-1000 hover:bg-gray-200",
                      )}
                    >
                      {letter}
                    </button>
                  </div>
                );
              })}
            </div>
          ))}
        </div>

        <div className="flex flex-col gap-2">
          <h4 className="text-sm font-medium">Palabras por encontrar</h4>
          <ul className="flex flex-wrap gap-x-3 gap-y-1.5 @lg:flex-col">
            {grid.placements.map((p) => {
              const ok = found.includes(p.word);
              return (
                <li
                  key={p.word}
                  className={cn(
                    "inline-flex items-center gap-2 font-mono text-[13px]",
                    ok ? "text-gray-900 line-through decoration-success decoration-2" : "text-gray-1000",
                  )}
                >
                  <span
                    aria-hidden="true"
                    className={cn(
                      "flex size-4 items-center justify-center rounded-full border",
                      ok ? "border-success bg-success text-background" : "border-gray-500",
                    )}
                  >
                    {ok ? <Check className="size-2.5" strokeWidth={3} /> : null}
                  </span>
                  {p.normalized}
                  <span className="sr-only">{ok ? " (encontrada)" : ""}</span>
                </li>
              );
            })}
          </ul>
          <p className="text-xs leading-snug text-gray-900">
            Haz clic en la primera y en la última letra. Las palabras pueden ir en horizontal, vertical o
            diagonal.
          </p>
        </div>
      </div>

      <p className="sr-only" aria-live="polite">
        {announce}
      </p>

      <div className="flex flex-wrap items-center justify-end gap-3 border-t border-gray-400 pt-3">
        <Button onClick={() => submit(found)} disabled={pending}>
          <Flag aria-hidden="true" />
          {pending ? "Enviando…" : "Terminar"}
        </Button>
      </div>
      <p role="alert" className="text-sm text-error empty:hidden">
        {error ?? ""}
      </p>
    </div>
  );
}
