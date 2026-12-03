"use client";

import { useActionState } from "react";
import { CircleCheck } from "lucide-react";
import type { ActionResult } from "@/domain/types";
import { completeLessonAction } from "@/server/actions/courses";
import { Button } from "@/components/ui/button";

type Props = {
  lessonId: string;
  courseSlug: string;
  lessonSlug: string;
  completed: boolean;
};

export function CompleteLessonButton({ lessonId, courseSlug, lessonSlug, completed }: Props) {
  const [state, formAction, pending] = useActionState<ActionResult<null> | null>(
    () => completeLessonAction(lessonId, courseSlug, lessonSlug),
    null,
  );

  const done = completed || state?.ok === true;

  if (done) {
    return (
      <p role="status" className="inline-flex h-10 items-center gap-2 text-sm font-medium text-success">
        <CircleCheck className="size-4" aria-hidden="true" />
        Lección completada
      </p>
    );
  }

  return (
    <form action={formAction} className="flex flex-col gap-2">
      <Button type="submit" disabled={pending}>
        <CircleCheck aria-hidden="true" />
        {pending ? "Guardando…" : "Marcar como completada"}
      </Button>
      <p role="status" aria-live="polite" className="text-[13px] text-error empty:hidden">
        {state && !state.ok ? state.error : ""}
      </p>
    </form>
  );
}
