import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

type PanelProps = {
  /** Id del título; nombra la zona con desplazamiento. */
  id: string;
  title: string;
  description?: ReactNode;
  className?: string;
  children: ReactNode;
};

/**
 * Panel compacto con título fijo y contenido con desplazamiento propio. En escritorio ocupa el alto que le
 * dé su contenedor; en móvil limita su alto para no alargar la página.
 */
export function Panel({ id, title, description, className, children }: PanelProps) {
  return (
    <div
      className={cn(
        "flex min-h-0 min-w-0 flex-col overflow-hidden rounded-xl border border-gray-400 bg-background",
        className,
      )}
    >
      <div className="flex shrink-0 flex-wrap items-baseline justify-between gap-x-4 gap-y-0.5 border-b border-gray-400 px-3 py-2">
        <h2 id={id} className="text-sm font-semibold tracking-[-0.01em]">
          {title}
        </h2>
        {description ? <p className="text-xs text-gray-900">{description}</p> : null}
      </div>
      {/* `relative`: contiene los textos sr-only (absolutos) para que no alarguen la página.
          `tabIndex`: permite desplazarse con el teclado. */}
      <div
        role="region"
        aria-labelledby={id}
        tabIndex={0}
        className="relative max-h-[26rem] min-h-0 flex-1 overflow-auto [scrollbar-width:thin] focus-visible:-outline-offset-2 lg:max-h-none"
      >
        {children}
      </div>
    </div>
  );
}

/** Clases de una cabecera de tabla que permanece visible al desplazarse dentro de un `Panel`. */
export const stickyHeadClasses =
  "sticky top-0 z-10 bg-gray-100 text-left text-xs text-gray-900 shadow-[inset_0_-1px_0_var(--ds-gray-400)]";
