import { cn } from "@/lib/utils";

/** Cruz «+» de 12 px hecha con dos líneas de 1 px. */
export function Cross({ className }: { className?: string }) {
  return (
    <svg
      aria-hidden="true"
      width="13"
      height="13"
      viewBox="0 0 13 13"
      className={cn("pointer-events-none absolute text-gray-600", className)}
    >
      <path d="M6.5 0v13M0 6.5h13" stroke="currentColor" strokeWidth="1" />
    </svg>
  );
}

/**
 * Cuadrícula de guías discontinuas de fondo (decorativa).
 * Se coloca dentro de un contenedor con `position: relative`.
 */
export function GridBackground({ className }: { className?: string }) {
  return <div aria-hidden="true" className={cn("bg-guides", className)} />;
}

/**
 * Marco con borde de 1 px y cruces en las esquinas, como el hero de nextjs.org.
 */
export function GuideFrame({ children, className }: { children: React.ReactNode; className?: string }) {
  return (
    <div className={cn("relative border border-gray-400", className)}>
      <Cross className="-top-[7px] -left-[7px]" />
      <Cross className="-top-[7px] -right-[7px]" />
      <Cross className="-bottom-[7px] -left-[7px]" />
      <Cross className="-right-[7px] -bottom-[7px]" />
      {children}
    </div>
  );
}
