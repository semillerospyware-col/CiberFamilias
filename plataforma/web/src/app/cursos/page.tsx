import type { Metadata } from "next";
import { connection } from "next/server";
import { Suspense } from "react";
import type { Audience } from "@/domain/types";
import { listCourses } from "@/server/services/courses";
import { CourseCard } from "@/components/courses/course-card";
import { Container } from "@/components/ui/container";
import { PageHeader } from "@/components/page-header";
import { CardGridSkeleton } from "@/components/skeletons";
import { audienceLabel } from "@/lib/utils";

export const metadata: Metadata = {
  title: "Cursos",
  description: "Catálogo de cursos de ciberseguridad para estudiantes y para padres o cuidadores.",
};

export default function CoursesPage() {
  return (
    <Container className="flex flex-col gap-12 py-12 md:py-16">
      <PageHeader
        eyebrow="Catálogo"
        title="Cursos"
        description="Lecciones cortas con una actividad al final. Elige la ruta que corresponde a tu rol y avanza a tu ritmo."
      />
      <Suspense fallback={<CardGridSkeleton count={4} />}>
        <CourseCatalog />
      </Suspense>
    </Container>
  );
}

async function CourseCatalog() {
  await connection();
  const courses = await listCourses();

  if (courses.length === 0) {
    return (
      <p className="rounded-xl border border-dashed border-gray-400 p-10 text-center text-gray-900">
        Todavía no hay cursos publicados. Vuelve pronto.
      </p>
    );
  }

  const audiences: Audience[] = ["students", "guardians"];

  return (
    <div className="flex flex-col gap-14">
      {audiences.map((audience) => {
        const list = courses.filter((c) => c.audience === audience);
        if (list.length === 0) return null;
        return (
          <section key={audience} aria-labelledby={`ruta-${audience}`} className="flex flex-col gap-5">
            <div className="flex items-baseline justify-between gap-4 border-b border-gray-400 pb-3">
              <h2 id={`ruta-${audience}`} className="text-subheading">
                Ruta {audienceLabel[audience].toLowerCase()}
              </h2>
              <span className="font-mono text-xs text-gray-900">
                {list.length} {list.length === 1 ? "curso" : "cursos"}
              </span>
            </div>
            <ul className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
              {list.map((course) => (
                <li key={course.id}>
                  <CourseCard course={course} />
                </li>
              ))}
            </ul>
          </section>
        );
      })}
    </div>
  );
}
