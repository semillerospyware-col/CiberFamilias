import type { ComponentProps } from "react";
import { cn } from "@/lib/utils";

/** Ancho máximo 1200 px con márgenes 24 / 32 / 48 px. */
export function Container({ className, ...props }: ComponentProps<"div">) {
  return <div className={cn("mx-auto w-full max-w-[1200px] px-6 md:px-8 lg:px-12", className)} {...props} />;
}
