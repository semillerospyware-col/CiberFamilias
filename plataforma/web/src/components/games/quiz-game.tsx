"use client";

import { useEffect, useRef, useState, useTransition } from "react";
import { ArrowLeft, ArrowRight, Check, CircleCheck, CircleX } from "lucide-react";
import type { ActivityForPlay, AttemptResult } from "@/domain/types";
import { submitAttemptAction } from "@/server/actions/activities";
import { Button } from "@/components/ui/button";
import { Progress } from "@/components/ui/progress";
import { cn } from "@/lib/utils";
import { ResultSummary } from "./result-summary";

type Props = { activity: ActivityForPlay };

const now = () => Date.now();

/** Quiz y Verdadero o falso: una pregunta a la vez, calificación en el servidor. */
export function QuizGame({ activity }: Props) {
  const questions = activity.questions;
  const isTrueFalse = activity.type === "true_false";

  const [index, setIndex] = useState(0);
  const [answers, setAnswers] = useState<Record<string, string>>({});
  const [result, setResult] = useState<AttemptResult | null>(null);
  const [duration, setDuration] = useState(0);
  const [error, setError] = useState<string | null>(null);
  const [pending, startTransition] = useTransition();
  const startRef = useRef(0);
  const questionHeadingRef = useRef<HTMLLegendElement>(null);
  const movedRef = useRef(false);

  useEffect(() => {
    startRef.current = now();
  }, []);

  // Al cambiar de pregunta (por acción del usuario) mueve el foco a la nueva.
  useEffect(() => {
    if (movedRef.current) questionHeadingRef.current?.focus();
  }, [index]);

  if (questions.length === 0) {
    return <p className="text-gray-900">Esta actividad todavía no tiene preguntas.</p>;
  }

  const question = questions[index];
  const isLast = index === questions.length - 1;
  const answeredCount = questions.filter((q) => answers[q.id]).length;
  const allAnswered = answeredCount === questions.length;

  function go(next: number) {
    movedRef.current = true;
    setIndex(next);
  }

  function submit() {
    setError(null);
    const seconds = Math.max(1, Math.round((now() - startRef.current) / 1000));
    startTransition(async () => {
      const res = await submitAttemptAction({
        activityId: activity.id,
        answers: questions
          .filter((q) => answers[q.id])
          .map((q) => ({ questionId: q.id, optionId: answers[q.id] })),
        foundWords: [],
        durationSeconds: seconds,
      });
      if (res.ok) {
        setDuration(seconds);
        setResult(res.data);
      } else {
        setError(res.error);
      }
    });
  }

  function retry() {
    setResult(null);
    setAnswers({});
    setError(null);
    movedRef.current = true;
    setIndex(0);
    startRef.current = now();
  }

  if (result) {
    const byId = new Map(result.feedback.map((f) => [f.questionId, f]));
    return (
      <ResultSummary
        result={result}
        passingScore={activity.passingScore}
        durationSeconds={duration}
        onRetry={retry}
      >
        <section aria-labelledby={`fb-${activity.id}`} className="flex flex-col gap-3">
          <h4 id={`fb-${activity.id}`} className="text-sm font-medium">
            Retroalimentación por pregunta
          </h4>
          <ol className="flex flex-col gap-2">
            {questions.map((q, i) => {
              const fb = byId.get(q.id);
              const chosen = q.options.find((o) => o.id === answers[q.id]);
              const correctOpt = q.options.find((o) => o.id === fb?.correctOptionId);
              const correct = fb?.correct ?? false;
              return (
                <li
                  key={q.id}
                  className={cn(
                    "flex flex-col gap-1.5 rounded-xl border p-3",
                    correct ? "border-success/40" : "border-error/40",
                  )}
                >
                  <div className="flex items-start gap-3">
                    {correct ? (
                      <CircleCheck className="mt-0.5 size-4 shrink-0 text-success" aria-hidden="true" />
                    ) : (
                      <CircleX className="mt-0.5 size-4 shrink-0 text-error" aria-hidden="true" />
                    )}
                    <p className="text-sm font-medium">
                      <span className="sr-only">{correct ? "Correcta. " : "Incorrecta. "}</span>
                      <span className="mr-1 font-mono text-gray-900">{i + 1}.</span>
                      {q.prompt}
                    </p>
                  </div>
                  <div className="flex flex-col gap-1 pl-7 text-[13px]">
                    <p className="text-gray-900">
                      Tu respuesta: <span className="text-gray-1000">{chosen?.label ?? "Sin responder"}</span>
                    </p>
                    {!correct && correctOpt ? (
                      <p className="text-gray-900">
                        Respuesta correcta: <span className="text-success">{correctOpt.label}</span>
                      </p>
                    ) : null}
                    {fb?.explanation ? (
                      <p className="mt-1 leading-relaxed text-gray-1000/90">{fb.explanation}</p>
                    ) : null}
                    {q.concept ? (
                      <p className="font-mono text-xs text-gray-900">Concepto: {q.concept}</p>
                    ) : null}
                  </div>
                </li>
              );
            })}
          </ol>
        </section>
      </ResultSummary>
    );
  }

  return (
    <div className="flex flex-col gap-4">
      <div className="flex flex-col gap-2">
        <div className="flex items-center justify-between text-[13px] text-gray-900">
          <span>
            Pregunta {index + 1} de {questions.length}
          </span>
          <span>
            {answeredCount}/{questions.length} respondidas
          </span>
        </div>
        <Progress value={(answeredCount / questions.length) * 100} label="Preguntas respondidas" size="sm" />
      </div>

      <fieldset key={question.id} className="flex flex-col">
        <legend
          ref={questionHeadingRef}
          tabIndex={-1}
          className="mb-3 text-base leading-snug font-medium text-balance focus:outline-none"
        >
          {question.prompt}
        </legend>
        <div className={cn("grid gap-2", isTrueFalse && "@xs:grid-cols-2")}>
          {question.options.map((option, i) => {
            const selected = answers[question.id] === option.id;
            return (
              <label
                key={option.id}
                className={cn(
                  "flex cursor-pointer items-center gap-3 rounded-xl border px-3 py-2.5 text-sm transition-colors duration-150 has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-offset-2 has-[:focus-visible]:outline-accent",
                  selected
                    ? "border-gray-1000 bg-gray-200"
                    : "border-gray-400 hover:border-gray-500 hover:bg-gray-100",
                  isTrueFalse && "justify-center py-4 text-base font-medium",
                )}
              >
                <input
                  type="radio"
                  name={`q-${question.id}`}
                  value={option.id}
                  checked={selected}
                  onChange={() => setAnswers((prev) => ({ ...prev, [question.id]: option.id }))}
                  className="sr-only"
                />
                {!isTrueFalse ? (
                  <span
                    aria-hidden="true"
                    className={cn(
                      "flex size-6 shrink-0 items-center justify-center rounded-md border font-mono text-xs",
                      selected
                        ? "border-gray-1000 bg-gray-1000 text-background"
                        : "border-gray-500 text-gray-900",
                    )}
                  >
                    {selected ? <Check className="size-3.5" strokeWidth={3} /> : String.fromCharCode(65 + i)}
                  </span>
                ) : null}
                <span>{option.label}</span>
              </label>
            );
          })}
        </div>
      </fieldset>

      <div className="flex flex-wrap items-center justify-between gap-3 border-t border-gray-400 pt-4">
        <Button variant="ghost" onClick={() => go(index - 1)} disabled={index === 0 || pending}>
          <ArrowLeft aria-hidden="true" />
          Anterior
        </Button>
        {isLast ? (
          <Button onClick={submit} disabled={!allAnswered || pending}>
            {pending ? "Comprobando…" : "Comprobar respuestas"}
          </Button>
        ) : (
          <Button onClick={() => go(index + 1)} disabled={!answers[question.id]}>
            Siguiente
            <ArrowRight aria-hidden="true" />
          </Button>
        )}
      </div>
      {isLast && !allAnswered ? (
        <p className="-mt-2 text-right text-[13px] text-gray-900">
          Responde todas las preguntas para comprobar.
        </p>
      ) : null}
      <p role="alert" className="text-sm text-error empty:hidden">
        {error ?? ""}
      </p>
    </div>
  );
}
