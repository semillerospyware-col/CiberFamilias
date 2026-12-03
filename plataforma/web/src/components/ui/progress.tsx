import { clamp, cn } from "@/lib/utils";

type ProgressProps = {
  /** 0..100 */
  value: number;
  label: string;
  tone?: "neutral" | "success" | "error" | "accent";
  className?: string;
  size?: "sm" | "md";
};

const tones = {
  neutral: "bg-gray-1000",
  success: "bg-success",
  error: "bg-error",
  accent: "bg-accent",
};

/** Barra de progreso accesible (role="progressbar"). */
export function Progress({ value, label, tone = "neutral", className, size = "md" }: ProgressProps) {
  const pct = clamp(Math.round(value), 0, 100);
  return (
    <div
      role="progressbar"
      aria-label={label}
      aria-valuemin={0}
      aria-valuemax={100}
      aria-valuenow={pct}
      aria-valuetext={`${pct} %`}
      className={cn(
        "w-full overflow-hidden rounded-full bg-gray-300",
        size === "sm" ? "h-1.5" : "h-2",
        className,
      )}
    >
      <div
        className={cn("h-full rounded-full transition-[width] duration-500 ease-out", tones[tone])}
        style={{ width: `${pct}%` }}
      />
    </div>
  );
}
