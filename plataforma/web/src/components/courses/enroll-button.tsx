"use client";

import { useActionState } from "react";
import type { ActionResult } from "@/domain/types";
import { enrollAction } from "@/server/actions/courses";
import { Button } from "@/components/ui/button";

type Props = { courseId: string; courseSlug: string; label?: string };

export function EnrollButton({ courseId, courseSlug, label = "Inscribirme" }: Props) {
  const [state, formAction, pending] = useActionState<ActionResult<null> | null>(
    () => enrollAction(courseId, courseSlug),
    null,
  );

  return (
    <form action={formAction} className="flex flex-col gap-2">
      <Button type="submit" disabled={pending} aria-describedby={`enroll-msg-${courseId}`}>
        {pending ? "Inscribiendo…" : label}
      </Button>
      <p
        id={`enroll-msg-${courseId}`}
        role="status"
        aria-live="polite"
        className="text-[13px] text-error empty:hidden"
      >
        {state && !state.ok ? state.error : ""}
      </p>
    </form>
  );
}
