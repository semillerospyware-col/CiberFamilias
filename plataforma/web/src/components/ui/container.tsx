import type { ComponentProps } from "react";
import { cn } from "@/lib/utils";

/** Ancho máximo 1440 px con márgenes 16 / 24 / 32 px: aprovecha el ancho de un portátil. */
export function Container({ className, ...props }: ComponentProps<"div">) {
  return <div className={cn("mx-auto w-full max-w-[1440px] px-4 md:px-6 lg:px-8", className)} {...props} />;
}
