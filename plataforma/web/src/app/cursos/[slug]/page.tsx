import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { connection } from "next/server";
import { Suspense } from "react";
import { ArrowRight, ChevronLeft, LogIn } from "lucide-react";
import type { CourseDetail } from "@/domain/types";
import { getCourseBySlug, getCourseMetadata } from "@/server/services/courses";
import { getSessionUser } from "@/components/layout/session";
import { AudienceBadge, CourseMeta } from "@/components/courses/course-card";
import { EnrollButton } from "@/components/courses/enroll-button";
import { Syllabus } from "@/components/courses/syllabus";
import { Markdown } from "@/components/markdown";
import { ButtonLink } from "@/components/ui/button";
import { Container } from "@/components/ui/container";
import { Progress } from "@/components/ui/progress";
import { ListSkeleton, PageHeaderSkeleton } from "@/components/skeletons";
import { LoadingRegion } from "@/components/ui/skeleton";

type Params = Promise<{ slug: string }>;

export async function generateMetadata({ params }: { params: Params }): Promise<Metadata> {
  const { slug } = await params;
  // Metadatos con datos públicos (caché Valkey): no dependen de la sesión, pero sí de datos externos sin
  // `use cache`, así que se resuelven en tiempo de petición. El contenido de la página ya es dinámico
  // (dentro de <Suspense>), por lo que el shell estático se sigue prerenderizando.
  await connection();
  const course = await getCourseMetadata(slug);
  if (!course) return { title: "Curso no encontrado" };
  return { title: course.title, description: course.description };
}

export default function CoursePage({ params }: { params: Params }) {
  return (
    <Container className="py-4">
      <Link
        href="/cursos"
        className="mb-3 inline-flex items-center gap-1 rounded-md text-[13px] text-gray-900 transition-colors hover:text-gray-1000"
      >
        <ChevronLeft className="size-4" aria-hidden="true" />
        Todos los cursos
      </Link>
      <Suspense fallback={<CourseSkeleton />}>
        <CourseView params={params} />
      </Suspense>
    </Container>
  );
}

function CourseSkeleton() {
  return (
    <LoadingRegion label="Cargando curso…">
      <div className="grid gap-6 lg:grid-cols-[minmax(0,1fr)_280px]">
        <div className="flex flex-col gap-5">
          <PageHeaderSkeleton />
          <ListSkeleton rows={6} />
        </div>
        <ListSkeleton rows={2} />
      </div>
    </LoadingRegion>
  );
}

function nextLessonSlug(course: CourseDetail): string | null {
  const lessons = course.modules.flatMap((m) => m.lessons);
  return (lessons.find((l) => !l.completed) ?? lessons[0])?.slug ?? null;
}

async function CourseView({ params }: { params: Params }) {
  const { slug } = await params;
  const [course, user] = await Promise.all([getCourseBySlug(slug), getSessionUser()]);
  if (!course) notFound();

  const percent = course.lessonCount > 0 ? (course.completedLessons / course.lessonCount) * 100 : 0;
  const continueSlug = nextLessonSlug(course);
  const finished = course.lessonCount > 0 && course.completedLessons >= course.lessonCount;

  return (
    <div className="grid items-start gap-6 lg:grid-cols-[minmax(0,1fr)_280px]">
      <div className="flex min-w-0 flex-col gap-5">
        <header className="flex flex-col gap-2">
          <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
            <h1 className="text-title text-balance">{course.title}</h1>
            <AudienceBadge audience={course.audience} />
            <CourseMeta course={course} />
          </div>
          <p className="text-sm leading-relaxed text-pretty text-gray-900">{course.summary}</p>
        </header>

        {course.description ? (
          <section aria-labelledby="descripcion" className="max-w-[90ch]">
            <h2 id="descripcion" className="sr-only">
              Descripción
            </h2>
            <Markdown source={course.description} className="gap-2 text-sm" />
          </section>
        ) : null}

        <section aria-labelledby="temario" className="flex flex-col gap-3">
          <h2 id="temario" className="text-subheading">
            Temario
          </h2>
          {course.modules.length > 0 ? (
            <Syllabus courseSlug={course.slug} modules={course.modules} />
          ) : (
            <p className="text-gray-900">Este curso aún no tiene lecciones.</p>
          )}
        </section>
      </div>

      <aside aria-label="Tu avance" className="lg:sticky lg:top-[calc(var(--header-h)+1rem)]">
        <div className="flex flex-col gap-4 rounded-xl border border-gray-400 bg-gray-100 p-4">
          <div className="flex flex-col gap-2">
            <div className="flex items-baseline justify-between">
              <h2 className="text-sm font-medium">Tu avance</h2>
              <span className="font-mono text-sm">{Math.round(percent)} %</span>
            </div>
            <Progress value={percent} label="Avance del curso" tone={finished ? "success" : "neutral"} />
            <p className="text-[13px] text-gray-900">
              {course.completedLessons} de {course.lessonCount} lecciones completadas
            </p>
          </div>

          {course.enrolled ? (
            continueSlug ? (
              <ButtonLink href={`/cursos/${course.slug}/${continueSlug}`}>
                {finished ? "Repasar el curso" : course.completedLessons > 0 ? "Continuar" : "Empezar curso"}
                <ArrowRight aria-hidden="true" />
              </ButtonLink>
            ) : null
          ) : user ? (
            <EnrollButton courseId={course.id} courseSlug={course.slug} />
          ) : (
            <div className="flex flex-col gap-3">
              <ButtonLink href={`/login?next=${encodeURIComponent(`/cursos/${course.slug}`)}`}>
                <LogIn aria-hidden="true" />
                Inicia sesión para inscribirte
              </ButtonLink>
              <p className="text-[13px] text-gray-900">
                ¿No tienes cuenta?{" "}
                <Link href="/registro" className="text-accent underline-offset-4 hover:underline">
                  Regístrate gratis
                </Link>
              </p>
            </div>
          )}

          {finished ? (
            <p className="text-sm font-medium text-success" role="status">
              ¡Completaste este curso!
            </p>
          ) : null}
        </div>
      </aside>
    </div>
  );
}
