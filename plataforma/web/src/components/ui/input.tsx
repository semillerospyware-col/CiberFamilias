import type { ComponentProps } from "react";
import { cn } from "@/lib/utils";

const fieldClasses =
  "h-10 w-full rounded-md border border-gray-400 bg-background px-3 text-sm text-gray-1000 transition-colors duration-150 placeholder:text-gray-700 hover:border-gray-500 focus-visible:border-gray-600 focus-visible:outline-2 focus-visible:outline-offset-0 focus-visible:outline-accent aria-invalid:border-error disabled:opacity-50";

export function Input({ className, ...props }: ComponentProps<"input">) {
  return <input className={cn(fieldClasses, className)} {...props} />;
}

export function Select({ className, ...props }: ComponentProps<"select">) {
  return <select className={cn(fieldClasses, "appearance-auto pr-2", className)} {...props} />;
}

/** Mensaje de error de un campo, enlazado con aria-describedby. */
export function FieldError({ id, messages }: { id: string; messages?: string[] }) {
  if (!messages || messages.length === 0) return null;
  return (
    <p id={id} className="text-[13px] text-error">
      {messages.join(" ")}
    </p>
  );
}
