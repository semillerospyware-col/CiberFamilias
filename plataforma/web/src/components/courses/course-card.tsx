import Link from "next/link";
import { ArrowRight, BookOpen, Clock, GraduationCap, Layers, Users } from "lucide-react";
import type { CourseSummary } from "@/domain/types";
import { Badge } from "@/components/ui/badge";
import { audienceLabel, formatMinutes, pluralize } from "@/lib/utils";

export function AudienceBadge({ audience }: { audience: CourseSummary["audience"] }) {
  return (
    <Badge tone={audience === "students" ? "accent" : "neutral"}>
      {audience === "students" ? <GraduationCap aria-hidden="true" /> : <Users aria-hidden="true" />}
      {audienceLabel[audience]}
    </Badge>
  );
}

export function CourseMeta({ course }: { course: CourseSummary }) {
  return (
    <ul className="flex flex-wrap gap-x-4 gap-y-1 text-[13px] text-gray-900">
      <li className="flex items-center gap-1.5">
        <Layers className="size-3.5" aria-hidden="true" />
        {pluralize(course.moduleCount, "módulo", "módulos")}
      </li>
      <li className="flex items-center gap-1.5">
        <BookOpen className="size-3.5" aria-hidden="true" />
        {pluralize(course.lessonCount, "lección", "lecciones")}
      </li>
      <li className="flex items-center gap-1.5">
        <Clock className="size-3.5" aria-hidden="true" />
        {formatMinutes(course.estimatedMinutes)}
      </li>
    </ul>
  );
}

/** Tarjeta de curso; toda la tarjeta es un enlace. */
export function CourseCard({ course }: { course: CourseSummary }) {
  return (
    <article className="group relative flex h-full flex-col gap-3 rounded-xl border border-gray-400 bg-background p-4 transition-colors duration-200 hover:border-gray-500 hover:bg-gray-100 has-[a:focus-visible]:border-gray-500">
      <div className="flex">
        <AudienceBadge audience={course.audience} />
      </div>
      <div className="flex flex-1 flex-col gap-1">
        <h3 className="text-lg font-semibold tracking-[-0.02em] text-gray-1000">
          <Link
            href={`/cursos/${course.slug}`}
            className="rounded-sm after:absolute after:inset-0 after:rounded-xl focus-visible:outline-none"
          >
            {course.title}
          </Link>
        </h3>
        <p className="text-sm leading-relaxed text-gray-900">{course.summary}</p>
      </div>
      <div className="flex items-end justify-between gap-4">
        <CourseMeta course={course} />
        <ArrowRight
          className="size-4 shrink-0 text-gray-900 transition-transform duration-200 group-hover:translate-x-0.5 group-hover:text-gray-1000"
          aria-hidden="true"
        />
      </div>
    </article>
  );
}
