import { CirclePlay } from "lucide-react";

/** Convierte enlaces de YouTube/Vimeo en URL de inserción; null si no se reconoce. */
function toEmbedUrl(raw: string): string | null {
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    return null;
  }
  if (url.protocol !== "https:") return null;
  const host = url.hostname.replace(/^www\./, "");

  if (host === "youtube.com" || host === "m.youtube.com" || host === "youtube-nocookie.com") {
    const id = url.pathname.startsWith("/embed/") ? url.pathname.split("/")[2] : url.searchParams.get("v");
    return id && /^[\w-]{6,20}$/.test(id) ? `https://www.youtube-nocookie.com/embed/${id}` : null;
  }
  if (host === "youtu.be") {
    const id = url.pathname.slice(1);
    return /^[\w-]{6,20}$/.test(id) ? `https://www.youtube-nocookie.com/embed/${id}` : null;
  }
  if (host === "vimeo.com") {
    const id = url.pathname.split("/").filter(Boolean)[0];
    return id && /^\d+$/.test(id) ? `https://player.vimeo.com/video/${id}` : null;
  }
  if (host === "player.vimeo.com") return url.toString();
  return null;
}

export function LessonVideo({ url, title }: { url: string; title: string }) {
  const embed = toEmbedUrl(url);
  const safeLink = /^https?:\/\//i.test(url) ? url : null;

  if (embed) {
    return (
      <div className="overflow-hidden rounded-xl border border-gray-400 bg-gray-100">
        <iframe
          src={embed}
          title={`Video: ${title}`}
          loading="lazy"
          allow="accelerometer; clipboard-write; encrypted-media; gyroscope; picture-in-picture; fullscreen"
          referrerPolicy="strict-origin-when-cross-origin"
          allowFullScreen
          className="aspect-video w-full"
        />
      </div>
    );
  }

  if (!safeLink) return null;

  return (
    <a
      href={safeLink}
      target="_blank"
      rel="noopener noreferrer"
      className="flex items-center gap-3 rounded-xl border border-gray-400 p-4 text-sm transition-colors hover:border-gray-500 hover:bg-gray-100"
    >
      <CirclePlay className="size-5 shrink-0" aria-hidden="true" />
      <span>
        Ver el video de la lección <span className="sr-only">(se abre en una pestaña nueva)</span>
      </span>
    </a>
  );
}
