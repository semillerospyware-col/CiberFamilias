import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { connection } from "next/server";
import { Suspense } from "react";
import { ArrowLeft, ArrowRight, ChevronRight, Clock, LogIn } from "lucide-react";
import type { LessonDetail, LessonNavItem } from "@/domain/types";
import { getLesson, getLessonMetadata } from "@/server/services/courses";
import { getSessionUser } from "@/components/layout/session";
import { CompleteLessonButton } from "@/components/courses/complete-lesson-button";
import { EnrollButton } from "@/components/courses/enroll-button";
import { LessonVideo } from "@/components/courses/lesson-video";
import { ActivityPlayer } from "@/components/games/activity-player";
import { Markdown } from "@/components/markdown";
import { ButtonLink } from "@/components/ui/button";
import { Container } from "@/components/ui/container";
import { LoadingRegion, Skeleton } from "@/components/ui/skeleton";
import { formatMinutes } from "@/lib/utils";

type Params = Promise<{ slug: string; lessonSlug: string }>;

export async function generateMetadata({ params }: { params: Params }): Promise<Metadata> {
  const { slug, lessonSlug } = await params;
  // Metadatos con datos públicos (caché Valkey): no dependen de la sesión, pero sí de datos externos sin
  // `use cache`, así que se resuelven en tiempo de petición. El contenido de la página ya es dinámico
  // (dentro de <Suspense>), por lo que el shell estático se sigue prerenderizando.
  await connection();
  const lesson = await getLessonMetadata(slug, lessonSlug);
  if (!lesson) return { title: "Lección no encontrada" };
  return { title: `${lesson.title} · ${lesson.courseTitle}` };
}

export default function LessonPage({ params }: { params: Params }) {
  return (
    <Container className="max-w-[880px] py-10 md:py-14">
      <Suspense fallback={<LessonSkeleton />}>
        <LessonView params={params} />
      </Suspense>
    </Container>
  );
}

function LessonSkeleton() {
  return (
    <LoadingRegion label="Cargando lección…">
      <div className="flex flex-col gap-8">
        <Skeleton className="h-4 w-64" />
        <div className="flex flex-col gap-3">
          <Skeleton className="h-4 w-32" />
          <Skeleton className="h-10 w-3/4" />
        </div>
        <div className="flex flex-col gap-3">
          {Array.from({ length: 6 }, (_, i) => (
            <Skeleton key={i} className="h-4 w-full" />
          ))}
          <Skeleton className="h-4 w-2/3" />
        </div>
        <Skeleton className="h-72 w-full rounded-xl" />
      </div>
    </LoadingRegion>
  );
}

async function LessonView({ params }: { params: Params }) {
  const { slug, lessonSlug } = await params;
  const [lesson, user] = await Promise.all([getLesson(slug, lessonSlug), getSessionUser()]);
  if (!lesson) notFound();

  return (
    <article className="flex flex-col gap-10">
      <nav aria-label="Migas de pan">
        <ol className="flex flex-wrap items-center gap-1 text-[13px] text-gray-900">
          <li>
            <Link href="/cursos" className="rounded-sm hover:text-gray-1000">
              Cursos
            </Link>
          </li>
          <li aria-hidden="true">
            <ChevronRight className="size-3.5" />
          </li>
          <li>
            <Link href={`/cursos/${lesson.course.slug}`} className="rounded-sm hover:text-gray-1000">
              {lesson.course.title}
            </Link>
          </li>
          <li aria-hidden="true">
            <ChevronRight className="size-3.5" />
          </li>
          <li aria-current="page" className="text-gray-1000">
            {lesson.title}
          </li>
        </ol>
      </nav>

      <header className="flex flex-col gap-3">
        <p className="font-mono text-[13px] text-gray-900">
          Módulo {lesson.module.position} · {lesson.module.title}
        </p>
        <h1 className="text-heading text-balance">{lesson.title}</h1>
        <p className="flex items-center gap-1.5 text-[13px] text-gray-900">
          <Clock className="size-3.5" aria-hidden="true" />
          {formatMinutes(lesson.estimatedMinutes)} de lectura
        </p>
      </header>

      {lesson.videoUrl ? <LessonVideo url={lesson.videoUrl} title={lesson.title} /> : null}

      <Markdown source={lesson.contentMd} />

      {lesson.activity ? <ActivityPlayer activity={lesson.activity} /> : null}

      <LessonFooter lesson={lesson} loggedIn={user !== null} />

      <LessonNav courseSlug={lesson.course.slug} prev={lesson.prev} next={lesson.next} />
    </article>
  );
}

function LessonFooter({ lesson, loggedIn }: { lesson: LessonDetail; loggedIn: boolean }) {
  return (
    <div className="flex flex-col gap-4 rounded-xl border border-gray-400 p-6 sm:flex-row sm:items-center sm:justify-between">
      {lesson.enrolled ? (
        <>
          <p className="text-sm text-gray-900">
            {lesson.completed
              ? "Ya completaste esta lección."
              : "¿Terminaste de leer y jugar? Guarda tu avance."}
          </p>
          <CompleteLessonButton
            key={lesson.id}
            lessonId={lesson.id}
            courseSlug={lesson.course.slug}
            lessonSlug={lesson.slug}
            completed={lesson.completed}
          />
        </>
      ) : loggedIn ? (
        <>
          <p className="text-sm text-gray-900">Inscríbete en el curso para guardar tu avance.</p>
          <EnrollButton courseId={lesson.course.id} courseSlug={lesson.course.slug} />
        </>
      ) : (
        <>
          <p className="text-sm text-gray-900">Inicia sesión para guardar tu avance y tus puntajes.</p>
          <ButtonLink
            href={`/login?next=${encodeURIComponent(`/cursos/${lesson.course.slug}/${lesson.slug}`)}`}
          >
            <LogIn aria-hidden="true" />
            Entrar
          </ButtonLink>
        </>
      )}
    </div>
  );
}

function LessonNav({
  courseSlug,
  prev,
  next,
}: {
  courseSlug: string;
  prev: LessonNavItem | null;
  next: LessonNavItem | null;
}) {
  if (!prev && !next) return null;
  const linkClasses =
    "group flex flex-col gap-1 rounded-xl border border-gray-400 p-4 transition-colors duration-200 hover:border-gray-500 hover:bg-gray-100";
  return (
    <nav aria-label="Lecciones" className="grid gap-3 sm:grid-cols-2">
      {prev ? (
        <Link href={`/cursos/${courseSlug}/${prev.slug}`} className={linkClasses} rel="prev">
          <span className="flex items-center gap-1 text-[13px] text-gray-900">
            <ArrowLeft className="size-3.5" aria-hidden="true" />
            Anterior
          </span>
          <span className="text-sm font-medium">{prev.title}</span>
        </Link>
      ) : (
        <span className="hidden sm:block" />
      )}
      {next ? (
        <Link
          href={`/cursos/${courseSlug}/${next.slug}`}
          className={`${linkClasses} sm:items-end sm:text-right`}
          rel="next"
        >
          <span className="flex items-center gap-1 text-[13px] text-gray-900">
            Siguiente
            <ArrowRight className="size-3.5" aria-hidden="true" />
          </span>
          <span className="text-sm font-medium">{next.title}</span>
        </Link>
      ) : null}
    </nav>
  );
}
