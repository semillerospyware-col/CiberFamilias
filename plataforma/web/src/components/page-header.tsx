import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

type PageHeaderProps = {
  eyebrow?: string;
  title: string;
  description?: ReactNode;
  actions?: ReactNode;
  className?: string;
};

export function PageHeader({ eyebrow, title, description, actions, className }: PageHeaderProps) {
  return (
    <div className={cn("flex flex-col gap-6 md:flex-row md:items-end md:justify-between", className)}>
      <div className="flex max-w-2xl flex-col gap-3">
        {eyebrow ? (
          <p className="font-mono text-[13px] tracking-wide text-gray-900 uppercase">{eyebrow}</p>
        ) : null}
        <h1 className="text-heading text-balance">{title}</h1>
        {description ? (
          <div className="text-base leading-relaxed text-pretty text-gray-900">{description}</div>
        ) : null}
      </div>
      {actions ? <div className="flex shrink-0 flex-wrap gap-3">{actions}</div> : null}
    </div>
  );
}
