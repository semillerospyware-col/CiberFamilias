import type { Metadata } from "next";
import Link from "next/link";
import { connection } from "next/server";
import { Suspense } from "react";
import { Activity, ChartColumn, GraduationCap, TrendingUp, Users } from "lucide-react";
import { requireStaff } from "@/server/services/auth";
import { getDashboard } from "@/server/services/dashboard";
import { ActivityTable } from "@/components/dashboard/activity-table";
import { ConceptChart } from "@/components/dashboard/concept-chart";
import { StatCard } from "@/components/dashboard/stat-card";
import { StudentTable } from "@/components/dashboard/student-table";
import { Container } from "@/components/ui/container";
import { Panel } from "@/components/ui/panel";
import { PageHeader } from "@/components/page-header";
import { ListSkeleton, PageHeaderSkeleton } from "@/components/skeletons";
import { LoadingRegion, Skeleton } from "@/components/ui/skeleton";

export const metadata: Metadata = { title: "Dashboard docente" };

/** En escritorio todo el panel cabe en la pantalla: cada bloque se desplaza por dentro. */
export default function TeacherDashboardPage() {
  return (
    <Container className="flex flex-col py-3 lg:h-app lg:min-h-[500px]">
      <Suspense fallback={<DashboardSkeleton />}>
        <DashboardView />
      </Suspense>
    </Container>
  );
}

function DashboardSkeleton() {
  return (
    <LoadingRegion label="Cargando dashboard…">
      <div className="flex flex-col gap-3">
        <PageHeaderSkeleton />
        <div className="grid grid-cols-2 gap-px sm:grid-cols-3 lg:grid-cols-5">
          {Array.from({ length: 5 }, (_, i) => (
            <Skeleton key={i} className="h-11" />
          ))}
        </div>
        <div className="grid gap-3 lg:grid-cols-[1.15fr_1fr]">
          <ListSkeleton rows={6} />
          <ListSkeleton rows={6} />
        </div>
      </div>
    </LoadingRegion>
  );
}

async function DashboardView() {
  await connection();
  const user = await requireStaff();
  const jobTitle = [user.position, user.specialty].filter(Boolean).join(" · ");
  const { overview, activities, concepts, students } = await getDashboard();

  return (
    <div className="flex min-h-0 flex-1 flex-col gap-3">
      <PageHeader
        eyebrow="Dashboard docente"
        title="Seguimiento del curso"
        description={
          jobTitle ? (
            `${user.fullName} · ${jobTitle}`
          ) : (
            <>
              Hola, {user.fullName}.{" "}
              <Link href="/perfil" className="font-medium text-gray-1000 underline underline-offset-4">
                Agrega tu cargo y especialidad
              </Link>
            </>
          )
        }
      />

      <section aria-label="Indicadores clave" className="shrink-0">
        <dl className="grid grid-cols-1 gap-px overflow-hidden rounded-xl border border-gray-400 bg-gray-400 sm:grid-cols-2 lg:grid-cols-5 sm:max-lg:[&>:last-child]:col-span-2">
          <StatCard icon={GraduationCap} label="Estudiantes" value={String(overview.students)} />
          <StatCard icon={Users} label="Padres y cuidadores" value={String(overview.guardians)} />
          <StatCard
            icon={Activity}
            label="Activos (7 días)"
            value={String(overview.activeLast7d)}
            hint="Con al menos una partida o lección"
          />
          <StatCard
            icon={TrendingUp}
            label="Avance promedio"
            value={`${Math.round(overview.avgProgress)}`}
            suffix=" %"
          />
          <StatCard
            icon={ChartColumn}
            label="Puntaje promedio"
            value={`${Math.round(overview.avgScore)}`}
            suffix="/100"
          />
        </dl>
      </section>

      <div className="grid gap-3 lg:min-h-0 lg:flex-1 lg:grid-cols-[1.15fr_1fr] lg:grid-rows-[minmax(0,1fr)]">
        <Panel
          id="por-actividad"
          title="Puntaje y calificación por actividad"
          description="Menos de 2,5 estrellas: para rediseñar"
        >
          <ActivityTable activities={activities} />
        </Panel>

        <div className="flex min-h-0 min-w-0 flex-col gap-3">
          <Panel
            id="por-estudiante"
            title="Progreso por estudiante"
            description="Lecciones completadas de los cursos inscritos"
            className="lg:flex-[2]"
          >
            <Suspense fallback={<ListSkeleton rows={5} />}>
              <StudentTable students={students} />
            </Suspense>
          </Panel>

          {/* Sin respuestas todavía, el panel se encoge y le deja el alto a los estudiantes. */}
          <Panel
            id="falencias"
            title="Falencias por concepto"
            description="Tasa de error en las preguntas respondidas"
            className={concepts.length > 0 ? "lg:flex-1" : "lg:shrink-0"}
          >
            <ConceptChart concepts={concepts} />
          </Panel>
        </div>
      </div>
    </div>
  );
}
