import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

/*
 * Renderizador Markdown mínimo y seguro: construye elementos de React
 * (nunca HTML crudo). Soporta ##/### (y # como h2), párrafos, listas
 * con «-»/«*» y «1.», citas «>», **negrita**, *cursiva*, `código` y
 * enlaces [texto](https://…) solo con http(s) o rutas internas.
 */

type Block =
  | { kind: "heading"; level: 2 | 3; text: string }
  | { kind: "paragraph"; text: string }
  | { kind: "ul"; items: string[] }
  | { kind: "ol"; items: string[]; start: number }
  | { kind: "quote"; text: string }
  | { kind: "code"; text: string };

const UL_RE = /^\s*[-*+]\s+(.*)$/;
const OL_RE = /^\s*(\d+)[.)]\s+(.*)$/;
const HEADING_RE = /^(#{1,6})\s+(.*?)\s*#*\s*$/;

export function parseBlocks(source: string): Block[] {
  const lines = source.replace(/\r\n?/g, "\n").split("\n");
  const blocks: Block[] = [];
  let i = 0;

  while (i < lines.length) {
    const line = lines[i];

    if (line.trim() === "") {
      i++;
      continue;
    }

    // Bloque de código con ```
    if (line.trim().startsWith("```")) {
      const buf: string[] = [];
      i++;
      while (i < lines.length && !lines[i].trim().startsWith("```")) {
        buf.push(lines[i]);
        i++;
      }
      i++; // cierre
      blocks.push({ kind: "code", text: buf.join("\n") });
      continue;
    }

    const heading = HEADING_RE.exec(line);
    if (heading) {
      const level = heading[1].length <= 2 ? 2 : 3;
      blocks.push({ kind: "heading", level, text: heading[2] });
      i++;
      continue;
    }

    if (UL_RE.test(line)) {
      const items: string[] = [];
      while (i < lines.length && UL_RE.test(lines[i])) {
        items.push(UL_RE.exec(lines[i])![1]);
        i++;
      }
      blocks.push({ kind: "ul", items });
      continue;
    }

    const ol = OL_RE.exec(line);
    if (ol) {
      const items: string[] = [];
      const start = Number(ol[1]) || 1;
      while (i < lines.length && OL_RE.test(lines[i])) {
        items.push(OL_RE.exec(lines[i])![2]);
        i++;
      }
      blocks.push({ kind: "ol", items, start });
      continue;
    }

    if (line.trimStart().startsWith(">")) {
      const buf: string[] = [];
      while (i < lines.length && lines[i].trimStart().startsWith(">")) {
        buf.push(lines[i].trimStart().replace(/^>\s?/, ""));
        i++;
      }
      blocks.push({ kind: "quote", text: buf.join(" ") });
      continue;
    }

    // Párrafo: líneas consecutivas hasta línea vacía u otro bloque
    const buf: string[] = [];
    while (
      i < lines.length &&
      lines[i].trim() !== "" &&
      !HEADING_RE.test(lines[i]) &&
      !UL_RE.test(lines[i]) &&
      !OL_RE.test(lines[i]) &&
      !lines[i].trimStart().startsWith(">") &&
      !lines[i].trim().startsWith("```")
    ) {
      buf.push(lines[i].trim());
      i++;
    }
    blocks.push({ kind: "paragraph", text: buf.join(" ") });
  }

  return blocks;
}

function safeHref(url: string): string | null {
  const trimmed = url.trim();
  if (trimmed.startsWith("/") && !trimmed.startsWith("//")) return trimmed;
  try {
    const parsed = new URL(trimmed);
    return parsed.protocol === "https:" || parsed.protocol === "http:" ? parsed.toString() : null;
  } catch {
    return null;
  }
}

// Orden de alternativas: código, enlace, negrita, cursiva.
const INLINE_RE =
  /`([^`]+)`|\[([^\]]+)\]\(([^)\s]+)\)|\*\*(.+?)\*\*|__(.+?)__|\*([^*\s][^*]*?)\*|_([^_\s][^_]*?)_/g;

export function renderInline(text: string, keyPrefix = "i"): ReactNode[] {
  const out: ReactNode[] = [];
  let last = 0;
  let n = 0;

  // matchAll clona la expresión: cada llamada (también las recursivas de negrita/cursiva/enlace) lleva su propio
  // lastIndex. Compartir el `lastIndex` del RegExp global entre niveles reiniciaba el bucle externo → bucle infinito.
  for (const m of text.matchAll(INLINE_RE)) {
    if (m.index > last) out.push(text.slice(last, m.index));
    const key = `${keyPrefix}-${n++}`;
    const [, code, linkText, linkUrl, bold1, bold2, em1, em2] = m;

    if (code !== undefined) {
      out.push(
        <code
          key={key}
          className="rounded border border-gray-400 bg-gray-100 px-1 py-0.5 font-mono text-[0.875em]"
        >
          {code}
        </code>,
      );
    } else if (linkText !== undefined && linkUrl !== undefined) {
      const href = safeHref(linkUrl);
      const children = renderInline(linkText, key);
      if (href) {
        const external = !href.startsWith("/");
        out.push(
          <a
            key={key}
            href={href}
            className="text-accent underline underline-offset-4 hover:no-underline"
            {...(external ? { target: "_blank", rel: "noopener noreferrer" } : {})}
          >
            {children}
          </a>,
        );
      } else {
        out.push(<span key={key}>{children}</span>);
      }
    } else if (bold1 !== undefined || bold2 !== undefined) {
      out.push(
        <strong key={key} className="font-semibold text-gray-1000">
          {renderInline(bold1 ?? bold2 ?? "", key)}
        </strong>,
      );
    } else if (em1 !== undefined || em2 !== undefined) {
      out.push(<em key={key}>{renderInline(em1 ?? em2 ?? "", key)}</em>);
    }
    last = m.index + m[0].length;
  }

  if (last < text.length) out.push(text.slice(last));
  return out;
}

export function Markdown({ source, className }: { source: string; className?: string }) {
  const blocks = parseBlocks(source);

  return (
    <div className={cn("flex flex-col gap-3 text-[15px] leading-relaxed text-gray-1000", className)}>
      {blocks.map((block, idx) => {
        const key = `b${idx}`;
        switch (block.kind) {
          case "heading":
            return block.level === 2 ? (
              <h2 key={key} className="mt-3 text-lg font-semibold tracking-[-0.02em] first:mt-0">
                {renderInline(block.text, key)}
              </h2>
            ) : (
              <h3 key={key} className="mt-2 text-base font-semibold tracking-[-0.01em] first:mt-0">
                {renderInline(block.text, key)}
              </h3>
            );
          case "paragraph":
            return (
              <p key={key} className="text-pretty text-gray-1000/90">
                {renderInline(block.text, key)}
              </p>
            );
          case "ul":
            return (
              <ul key={key} className="flex list-disc flex-col gap-1 pl-5 marker:text-gray-700">
                {block.items.map((item, j) => (
                  <li key={j}>{renderInline(item, `${key}-${j}`)}</li>
                ))}
              </ul>
            );
          case "ol":
            return (
              <ol
                key={key}
                start={block.start}
                className="flex list-decimal flex-col gap-1 pl-5 marker:font-mono marker:text-sm marker:text-gray-900"
              >
                {block.items.map((item, j) => (
                  <li key={j}>{renderInline(item, `${key}-${j}`)}</li>
                ))}
              </ol>
            );
          case "quote":
            return (
              <blockquote key={key} className="border-l-2 border-gray-500 pl-4 text-gray-900">
                {renderInline(block.text, key)}
              </blockquote>
            );
          case "code":
            return (
              <pre
                key={key}
                className="overflow-x-auto rounded-lg border border-gray-400 bg-gray-100 p-3 font-mono text-[13px] leading-6"
              >
                <code>{block.text}</code>
              </pre>
            );
        }
      })}
    </div>
  );
}
