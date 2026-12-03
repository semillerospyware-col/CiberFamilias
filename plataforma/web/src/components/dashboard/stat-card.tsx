import type { LucideIcon } from "lucide-react";

export function StatCard({
  icon: Icon,
  label,
  value,
  hint,
}: {
  icon: LucideIcon;
  label: string;
  value: string;
  hint?: string;
}) {
  return (
    <div className="flex flex-col gap-2 bg-background p-5">
      <dt className="flex items-center gap-2 text-[13px] text-gray-900">
        <Icon className="size-4 shrink-0" aria-hidden="true" />
        {label}
      </dt>
      <dd className="flex flex-col gap-1">
        <span className="font-mono text-3xl font-semibold tracking-tight">{value}</span>
        {hint ? <span className="text-xs text-gray-900">{hint}</span> : null}
      </dd>
    </div>
  );
}
