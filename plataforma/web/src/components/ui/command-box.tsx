"use client";

import { Check, Copy } from "lucide-react";
import { useEffect, useState } from "react";
import { cn } from "@/lib/utils";

type CommandBoxProps = {
  command: string;
  prompt?: string;
  className?: string;
};

/** Caja tipo terminal con botón para copiar (como `npx create-next-app@latest`). */
export function CommandBox({ command, prompt = "›", className }: CommandBoxProps) {
  const [copied, setCopied] = useState(false);

  useEffect(() => {
    if (!copied) return;
    const id = window.setTimeout(() => setCopied(false), 2000);
    return () => window.clearTimeout(id);
  }, [copied]);

  async function copy() {
    try {
      await navigator.clipboard.writeText(command);
      setCopied(true);
    } catch {
      setCopied(false);
    }
  }

  return (
    <div
      className={cn(
        "flex items-center gap-3 rounded-md border border-gray-400 bg-gray-100 py-2 pr-2 pl-4 font-mono text-sm text-gray-1000",
        className,
      )}
    >
      <span aria-hidden="true" className="text-gray-900 select-none">
        {prompt}
      </span>
      <code className="min-w-0 flex-1 overflow-x-auto py-1 whitespace-nowrap [scrollbar-width:none] [&::-webkit-scrollbar]:hidden">
        {command}
      </code>
      <button
        type="button"
        onClick={copy}
        aria-label={copied ? "Copiado" : "Copiar al portapapeles"}
        className="inline-flex size-7 shrink-0 items-center justify-center rounded-md text-gray-900 transition-colors duration-150 hover:bg-gray-300 hover:text-gray-1000"
      >
        {copied ? (
          <Check className="size-4" aria-hidden="true" />
        ) : (
          <Copy className="size-4" aria-hidden="true" />
        )}
      </button>
      <span className="sr-only" aria-live="polite">
        {copied ? "Copiado al portapapeles" : ""}
      </span>
    </div>
  );
}
