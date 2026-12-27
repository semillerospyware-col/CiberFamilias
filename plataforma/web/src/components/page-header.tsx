import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

type PageHeaderProps = {
  eyebrow?: string;
  title: string;
  description?: ReactNode;
  actions?: ReactNode;
  className?: string;
};

/** Encabezado de vista en una sola línea en escritorio: título, descripción y etiqueta a la derecha. */
export function PageHeader({ eyebrow, title, description, actions, className }: PageHeaderProps) {
  return (
    <div className={cn("flex flex-col gap-1 lg:flex-row lg:items-baseline lg:gap-4", className)}>
      <h1 className="text-title shrink-0">{title}</h1>
      {description ? <div className="min-w-0 text-sm text-pretty text-gray-900">{description}</div> : null}
      {eyebrow ? (
        <p className="font-mono text-xs tracking-wide text-gray-900 uppercase lg:ml-auto lg:shrink-0">
          {eyebrow}
        </p>
      ) : null}
      {actions ? <div className="flex shrink-0 flex-wrap gap-3">{actions}</div> : null}
    </div>
  );
}
