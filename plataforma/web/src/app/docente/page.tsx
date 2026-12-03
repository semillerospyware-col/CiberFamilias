import type { Metadata } from "next";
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
import { PageHeader } from "@/components/page-header";
import { ListSkeleton, PageHeaderSkeleton } from "@/components/skeletons";
import { LoadingRegion, Skeleton } from "@/components/ui/skeleton";

export const metadata: Metadata = { title: "Dashboard docente" };

export default function TeacherDashboardPage() {
  return (
    <Container className="py-12 md:py-16">
      <Suspense fallback={<DashboardSkeleton />}>
        <DashboardView />
      </Suspense>
    </Container>
  );
}

function DashboardSkeleton() {
  return (
    <LoadingRegion label="Cargando dashboard…">
      <div className="flex flex-col gap-10">
        <PageHeaderSkeleton />
        <div className="grid grid-cols-2 gap-4 lg:grid-cols-5">
          {Array.from({ length: 5 }, (_, i) => (
            <Skeleton key={i} className="h-24" />
          ))}
        </div>
        <ListSkeleton rows={5} />
      </div>
    </LoadingRegion>
  );
}

function Section({
  id,
  title,
  description,
  children,
}: {
  id: string;
  title: string;
  description: string;
  children: React.ReactNode;
}) {
  return (
    <section aria-labelledby={id} className="flex flex-col gap-5">
      <div className="flex flex-col gap-1">
        <h2 id={id} className="text-subheading">
          {title}
        </h2>
        <p className="text-sm text-gray-900">{description}</p>
      </div>
      {children}
    </section>
  );
}

async function DashboardView() {
  await connection();
  const user = await requireStaff();
  const { overview, activities, concepts, students } = await getDashboard();

  return (
    <div className="flex flex-col gap-14">
      <PageHeader
        eyebrow="Dashboard docente"
        title="Seguimiento del curso"
        description={`Hola, ${user.fullName}. Aquí ves el avance, los puntajes y las falencias de tus estudiantes y sus familias.`}
      />

      <section aria-label="Indicadores clave">
        <dl className="grid grid-cols-2 gap-px overflow-hidden rounded-xl border border-gray-400 bg-gray-400 lg:grid-cols-5">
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
            value={`${Math.round(overview.avgProgress)} %`}
          />
          <StatCard
            icon={ChartColumn}
            label="Puntaje promedio"
            value={`${Math.round(overview.avgScore)}`}
            hint="Sobre 100"
          />
        </dl>
      </section>

      <div className="grid gap-14 xl:grid-cols-[3fr_2fr]">
        <Section
          id="por-actividad"
          title="Puntaje y calificación por actividad"
          description="Dónde se sacan más puntos y qué juegos les gustan más. Calificaciones menores a 2,5 estrellas se marcan para rediseño."
        >
          <ActivityTable activities={activities} />
        </Section>

        <Section
          id="falencias"
          title="Falencias por concepto"
          description="Tasa de error por concepto en todas las preguntas respondidas."
        >
          <ConceptChart concepts={concepts} />
        </Section>
      </div>

      <Section
        id="por-estudiante"
        title="Progreso por estudiante"
        description="Lecciones completadas sobre el total de los cursos inscritos y días desde la última actividad."
      >
        <Suspense fallback={<ListSkeleton rows={5} />}>
          <StudentTable students={students} />
        </Suspense>
      </Section>
    </div>
  );
}
