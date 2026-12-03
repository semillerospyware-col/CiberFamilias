import type { ComponentProps } from "react";
import { cn } from "@/lib/utils";

export function Skeleton({ className, ...props }: ComponentProps<"div">) {
  return (
    <div aria-hidden="true" className={cn("animate-skeleton rounded-md bg-gray-200", className)} {...props} />
  );
}

/** Bloque genérico de carga con texto solo para lectores de pantalla. */
export function LoadingRegion({
  label = "Cargando…",
  children,
}: {
  label?: string;
  children: React.ReactNode;
}) {
  return (
    <div role="status" aria-live="polite">
      <span className="sr-only">{label}</span>
      {children}
    </div>
  );
}
