import type { Metadata } from "next";
import { connection } from "next/server";
import Link from "next/link";
import { Suspense } from "react";
import { ArrowRight, BookOpen, Gamepad2, Trophy } from "lucide-react";
import { requireUser } from "@/server/services/auth";
import { getMyProgress } from "@/server/services/progress";
import { StatCard } from "@/components/dashboard/stat-card";
import { Badge } from "@/components/ui/badge";
import { ButtonLink } from "@/components/ui/button";
import { Container } from "@/components/ui/container";
import { Progress } from "@/components/ui/progress";
import { PageHeader } from "@/components/page-header";
import { CardGridSkeleton, ListSkeleton, PageHeaderSkeleton } from "@/components/skeletons";
import { LoadingRegion } from "@/components/ui/skeleton";
import { formatDateTime, roleLabel } from "@/lib/utils";

export const metadata: Metadata = { title: "Mi progreso" };

export default function MyProgressPage() {
  return (
    <Container className="py-5">
      <Suspense fallback={<ProgressSkeleton />}>
        <ProgressView />
      </Suspense>
    </Container>
  );
}

function ProgressSkeleton() {
  return (
    <LoadingRegion label="Cargando tu progreso…">
      <div className="flex flex-col gap-4">
        <PageHeaderSkeleton />
        <CardGridSkeleton count={2} />
        <ListSkeleton rows={4} />
      </div>
    </LoadingRegion>
  );
}

async function ProgressView() {
  await connection();
  const user = await requireUser();
  const progress = await getMyProgress();

  const totalCompleted = progress.courses.reduce((acc, c) => acc + c.completedLessons, 0);
  const finishedCourses = progress.courses.filter(
    (c) => c.totalLessons > 0 && c.completedLessons >= c.totalLessons,
  ).length;

  return (
    <div className="flex flex-col gap-4">
      <PageHeader
        eyebrow={roleLabel[user.role] + (user.grade ? ` · Grado ${user.grade}.°` : "")}
        title={`Hola, ${user.fullName.split(" ")[0] ?? user.fullName}`}
        description={
          <>
            Este es tu avance en los cursos y tus últimos intentos en las actividades.
            {user.role === "student" && !user.futureGoal ? (
              <>
                {" "}
                <Link href="/perfil" className="font-medium text-gray-1000 underline underline-offset-4">
                  Cuéntanos qué quieres ser
                </Link>
              </>
            ) : null}
          </>
        }
      />

      <dl className="grid grid-cols-1 gap-px overflow-hidden rounded-xl border border-gray-400 bg-gray-400 sm:grid-cols-3">
        <StatCard icon={BookOpen} label="Lecciones completadas" value={String(totalCompleted)} />
        <StatCard
          icon={Trophy}
          label="Cursos terminados"
          value={`${finishedCourses}/${progress.courses.length}`}
        />
        <StatCard
          icon={Gamepad2}
          label="Puntaje promedio"
          value={progress.averageScore === null ? "—" : `${Math.round(progress.averageScore)}`}
          suffix={progress.averageScore === null ? undefined : "/100"}
        />
      </dl>

      <div className="grid items-start gap-5 lg:grid-cols-2">
        <section aria-labelledby="mis-cursos" className="flex min-w-0 flex-col gap-3">
          <h2 id="mis-cursos" className="text-subheading">
            Mis cursos
          </h2>
          {progress.courses.length === 0 ? (
            <div className="flex flex-col items-start gap-4 rounded-xl border border-dashed border-gray-400 p-5">
              <p className="text-gray-900">Aún no te has inscrito en ningún curso.</p>
              <ButtonLink href="/cursos">
                Explorar cursos
                <ArrowRight aria-hidden="true" />
              </ButtonLink>
            </div>
          ) : (
            <ul className="grid gap-3">
              {progress.courses.map((course) => {
                const done = course.totalLessons > 0 && course.completedLessons >= course.totalLessons;
                return (
                  <li key={course.courseId}>
                    <Link
                      href={`/cursos/${course.courseSlug}`}
                      className="flex h-full flex-col gap-3 rounded-xl border border-gray-400 p-4 transition-colors duration-200 hover:border-gray-500 hover:bg-gray-100"
                    >
                      <div className="flex items-start justify-between gap-3">
                        <h3 className="font-semibold tracking-[-0.01em]">{course.courseTitle}</h3>
                        {done ? <Badge tone="success">Completado</Badge> : null}
                      </div>
                      <div className="mt-auto flex flex-col gap-2">
                        <Progress
                          value={course.percent}
                          label={`Avance en ${course.courseTitle}`}
                          tone={done ? "success" : "neutral"}
                        />
                        <div className="flex justify-between text-[13px] text-gray-900">
                          <span>
                            {course.completedLessons} de {course.totalLessons} lecciones
                          </span>
                          <span className="font-mono">{Math.round(course.percent)} %</span>
                        </div>
                      </div>
                    </Link>
                  </li>
                );
              })}
            </ul>
          )}
        </section>

        <section aria-labelledby="intentos" className="flex min-w-0 flex-col gap-3">
          <h2 id="intentos" className="text-subheading">
            Últimos intentos
          </h2>
          {progress.recentAttempts.length === 0 ? (
            <p className="rounded-xl border border-dashed border-gray-400 p-5 text-sm text-gray-900">
              Todavía no has jugado ninguna actividad. Las encontrarás al final de cada lección.
            </p>
          ) : (
            <div className="overflow-x-auto rounded-xl border border-gray-400">
              <table className="w-full min-w-[440px] text-[13px]">
                <caption className="sr-only">Tus últimos intentos en actividades</caption>
                <thead className="bg-gray-100 text-left text-xs text-gray-900">
                  <tr>
                    <th scope="col" className="px-3 py-1.5 font-medium">
                      Actividad
                    </th>
                    <th scope="col" className="px-3 py-1.5 font-medium">
                      Fecha
                    </th>
                    <th scope="col" className="w-40 px-3 py-1.5 text-right font-medium">
                      Puntaje
                    </th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-400">
                  {progress.recentAttempts.map((a) => (
                    <tr key={a.attemptId}>
                      <td className="px-3 py-1.5 font-medium">{a.activityTitle}</td>
                      <td className="px-3 py-1.5 whitespace-nowrap text-gray-900">
                        {formatDateTime(a.createdAt)}
                      </td>
                      <td className="px-3 py-1.5">
                        <div className="flex items-center justify-end gap-3">
                          <Progress value={a.score} label={`Puntaje ${a.score}`} size="sm" className="w-16" />
                          <span className="w-8 text-right font-mono">{a.score}</span>
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>
      </div>
    </div>
  );
}
