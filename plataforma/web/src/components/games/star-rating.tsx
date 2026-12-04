"use client";

import { useState, useTransition } from "react";
import { Star } from "lucide-react";
import { rateAttemptAction } from "@/server/actions/activities";
import { cn } from "@/lib/utils";

const labels = ["No me gustó", "Regular", "Bien", "Muy bien", "¡Me encantó!"];

/** Calificación de 1 a 5 estrellas (grupo de radios, accesible con flechas). */
export function StarRating({ attemptId }: { attemptId: string }) {
  const [rating, setRating] = useState<number | null>(null);
  const [hover, setHover] = useState<number | null>(null);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const [pending, startTransition] = useTransition();

  function rate(value: number) {
    setRating(value);
    startTransition(async () => {
      const result = await rateAttemptAction(attemptId, value);
      setMessage(
        result.ok ? { ok: true, text: "¡Gracias por tu calificación!" } : { ok: false, text: result.error },
      );
    });
  }

  const shown = hover ?? rating ?? 0;
  const name = `rating-${attemptId}`;

  return (
    // No se deshabilita el fieldset mientras guarda: con el teclado (flechas) cada cambio envía
    // la calificación y deshabilitarlo haría perder el foco. `calificar_intento` es idempotente.
    <fieldset className="flex flex-col gap-2" aria-busy={pending}>
      <legend className="mb-2 text-sm font-medium">¿Qué te pareció esta actividad?</legend>
      <div className="flex items-center gap-1" onMouseLeave={() => setHover(null)}>
        {[1, 2, 3, 4, 5].map((value) => (
          <label
            key={value}
            className="relative cursor-pointer rounded-md p-1 has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-offset-2 has-[:focus-visible]:outline-accent"
            onMouseEnter={() => setHover(value)}
          >
            <input
              type="radio"
              name={name}
              value={value}
              checked={rating === value}
              onChange={() => rate(value)}
              className="sr-only"
            />
            <Star
              aria-hidden="true"
              className={cn(
                "size-7 transition-colors duration-150",
                value <= shown ? "fill-warning text-warning" : "text-gray-600",
              )}
            />
            <span className="sr-only">
              {value} {value === 1 ? "estrella" : "estrellas"}: {labels[value - 1]}
            </span>
          </label>
        ))}
        <span className="ml-2 text-[13px] text-gray-900" aria-hidden="true">
          {shown > 0 ? labels[shown - 1] : ""}
        </span>
      </div>
      <p
        role="status"
        aria-live="polite"
        className={cn("text-[13px] empty:hidden", message?.ok ? "text-success" : "text-error")}
      >
        {message?.text ?? ""}
      </p>
    </fieldset>
  );
}
