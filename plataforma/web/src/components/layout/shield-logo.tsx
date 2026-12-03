import { cn } from "@/lib/utils";

/** Escudo simple de CiberFamilias (decorativo). */
export function ShieldLogo({ className }: { className?: string }) {
  return (
    <svg aria-hidden="true" viewBox="0 0 24 24" fill="none" className={cn("size-5", className)}>
      <path d="M12 2.5 4 5.5v6.1c0 4.9 3.4 8.6 8 9.9 4.6-1.3 8-5 8-9.9V5.5l-8-3Z" fill="currentColor" />
      <path
        d="m8.5 12 2.4 2.4 4.6-4.8"
        stroke="var(--color-background)"
        strokeWidth="2"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  );
}
