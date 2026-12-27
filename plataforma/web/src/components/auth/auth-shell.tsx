import type { ReactNode } from "react";
import { ShieldLogo } from "@/components/layout/shield-logo";
import { GridBackground, GuideFrame } from "@/components/ui/grid-background";
import { cn } from "@/lib/utils";

/** Marco común de /login y /registro. */
export function AuthShell({
  title,
  description,
  children,
  aside,
  wide = false,
}: {
  title: string;
  description: string;
  children: ReactNode;
  aside?: ReactNode;
  /** Formularios con campos en dos columnas. */
  wide?: boolean;
}) {
  return (
    <div className="relative overflow-hidden">
      <GridBackground />
      <div
        className={cn(
          "relative mx-auto flex w-full flex-col gap-5 px-4 py-4",
          wide ? "max-w-[600px]" : "max-w-[440px]",
          // Con contenido lateral, en escritorio va al lado del formulario y no debajo.
          aside && "lg:grid lg:max-w-[820px] lg:grid-cols-[minmax(0,1.2fr)_minmax(0,1fr)] lg:items-center",
        )}
      >
        <GuideFrame className="bg-background p-5">
          <div className="mb-4 flex flex-col items-center gap-1.5 text-center">
            <ShieldLogo className="size-7" />
            <h1 className="text-2xl font-semibold tracking-[-0.03em]">{title}</h1>
            <p className="text-sm text-gray-900">{description}</p>
          </div>
          {children}
        </GuideFrame>
        {aside}
      </div>
    </div>
  );
}
