import type { LucideIcon } from "lucide-react";

/** Indicador en una línea: etiqueta a la izquierda y valor a la derecha. Va dentro de un `<dl>`. */
export function StatCard({
  icon: Icon,
  label,
  value,
  suffix,
  hint,
}: {
  icon: LucideIcon;
  label: string;
  value: string;
  suffix?: string;
  /** Aclaración que no cabe en la tarjeta (tooltip y lectores de pantalla). */
  hint?: string;
}) {
  return (
    <div className="flex items-center justify-between gap-3 bg-background px-3 py-2" title={hint}>
      <dt className="flex min-w-0 items-center gap-2 text-[13px] leading-tight text-gray-900">
        <Icon className="size-4 shrink-0" aria-hidden="true" />
        {label}
        {hint ? <span className="sr-only"> ({hint})</span> : null}
      </dt>
      <dd className="shrink-0 font-mono text-xl font-semibold tracking-tight">
        {value}
        {suffix ? <span className="text-xs font-normal text-gray-900">{suffix}</span> : null}
      </dd>
    </div>
  );
}
