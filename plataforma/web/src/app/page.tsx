import Link from "next/link";
import { connection } from "next/server";
import { unstable_rethrow } from "next/navigation";
import { Suspense } from "react";
import {
  ArrowRight,
  ChartColumn,
  CircleCheck,
  GraduationCap,
  ListChecks,
  RotateCcw,
  Search,
  Star,
  ToggleLeft,
  TriangleExclamationPoint,
  Users,
} from "lucide-react";
import type { Audience, CourseSummary } from "@/domain/types";
import { listCourses } from "@/server/services/courses";
import { ButtonLink } from "@/components/ui/button";
import { CommandBox } from "@/components/ui/command-box";
import { Container } from "@/components/ui/container";
import { Cross, GridBackground, GuideFrame } from "@/components/ui/grid-background";
import { Skeleton } from "@/components/ui/skeleton";
import { formatMinutes, pluralize } from "@/lib/utils";

export default function HomePage() {
  return (
    <>
      <Hero />
      <RoutesSection />
      <GamesSection />
      <TeachersSection />
      <FinalCta />
    </>
  );
}

/* ---------- Hero ---------- */

function Hero() {
  return (
    <section aria-labelledby="hero-title" className="relative overflow-hidden border-b border-gray-400">
      <GridBackground />
      <Container className="relative py-12 md:py-28">
        <GuideFrame className="bg-background/60 px-5 py-12 backdrop-blur-[1px] sm:px-8 md:px-12 md:py-20">
          <div className="mx-auto flex max-w-3xl flex-col items-center text-center">
            <Link
              href="/cursos"
              className="mb-8 inline-flex h-8 items-center gap-2 rounded-full border border-gray-400 bg-gray-100 px-3 text-[13px] font-medium text-gray-900 transition-colors hover:border-gray-500 hover:text-gray-1000"
            >
              <span className="size-1.5 rounded-full bg-success" aria-hidden="true" />
              Grados 10.° y 11.°<span className="hidden sm:inline"> y sus familias</span>
              <ArrowRight className="size-3.5" aria-hidden="true" />
            </Link>
            <h1 id="hero-title" className="text-hero text-balance">
              Aprende a protegerte en internet, en familia
            </h1>
            <p className="mt-6 max-w-xl text-base leading-relaxed text-pretty text-gray-900 md:text-lg">
              Cursos cortos y juegos de ciberseguridad para estudiantes y sus padres o cuidadores. Detecta el
              phishing, cuida tus contraseñas y acompaña a tu familia en la red.
            </p>
            <div className="mt-10 flex w-full flex-col items-center justify-center gap-3 sm:w-auto sm:flex-row">
              <ButtonLink href="/registro" size="lg" className="w-full sm:w-auto">
                Empezar
              </ButtonLink>
              <ButtonLink href="/cursos" size="lg" variant="secondary" className="w-full sm:w-auto">
                Ver cursos
              </ButtonLink>
            </div>
            <div className="mt-8 w-full max-w-md">
              <CommandBox command="activa --verificacion-en-dos-pasos" />
              <p className="mt-2 text-[13px] text-gray-900">
                Consejo del día: cópialo y compártelo con tu familia.
              </p>
            </div>
          </div>
        </GuideFrame>
      </Container>
    </section>
  );
}

/* ---------- Rutas ---------- */

const routes: Record<Audience, { title: string; description: string; icon: typeof Users }> = {
  students: {
    title: "Estudiantes",
    description:
      "Identidad digital, contraseñas, phishing y redes sociales, con retos cortos al final de cada lección.",
    icon: GraduationCap,
  },
  guardians: {
    title: "Padres y cuidadores",
    description: "Acompañamiento, control parental y señales de alerta para conversar de seguridad en casa.",
    icon: Users,
  },
};

function SectionHeading({
  id,
  eyebrow,
  title,
  description,
}: {
  id: string;
  eyebrow: string;
  title: string;
  description: string;
}) {
  return (
    <div className="flex max-w-2xl flex-col gap-3">
      <p className="font-mono text-[13px] tracking-wide text-gray-900 uppercase">{eyebrow}</p>
      <h2 id={id} className="text-heading text-balance">
        {title}
      </h2>
      <p className="text-base leading-relaxed text-pretty text-gray-900">{description}</p>
    </div>
  );
}

function RoutesSection() {
  return (
    <section aria-labelledby="rutas-title" className="py-24 md:py-32">
      <Container className="flex flex-col gap-12">
        <SectionHeading
          id="rutas-title"
          eyebrow="Dos rutas"
          title="Un camino para cada integrante de la familia"
          description="Cada ruta tiene sus propios cursos, pensados para su edad y su rol. Juntos cierran la brecha digital en casa."
        />
        <Suspense fallback={<RoutesSkeleton />}>
          <RoutesGrid />
        </Suspense>
      </Container>
    </section>
  );
}

async function RoutesGrid() {
  // El catálogo viene de la BD (con caché Valkey): nunca se hornea en el build.
  await connection();
  let courses: CourseSummary[] = [];
  try {
    courses = await listCourses();
  } catch (error) {
    // Deja pasar los errores internos de Next (redirect, prerender…).
    unstable_rethrow(error);
    // La portada no debe romperse si falla el catálogo: se registra y se muestra vacío.
    console.error("[home] no se pudo cargar el catálogo", error);
    courses = [];
  }

  return (
    <div className="grid gap-4 md:grid-cols-2">
      {(Object.keys(routes) as Audience[]).map((audience) => {
        const route = routes[audience];
        const Icon = route.icon;
        const list = courses.filter((c) => c.audience === audience);
        const lessons = list.reduce((acc, c) => acc + c.lessonCount, 0);
        const minutes = list.reduce((acc, c) => acc + c.estimatedMinutes, 0);
        return (
          <article
            key={audience}
            className="flex flex-col gap-6 rounded-xl border border-gray-400 p-6 md:p-8"
          >
            <div className="flex items-center gap-3">
              <span className="flex size-10 items-center justify-center rounded-md border border-gray-400 bg-gray-100">
                <Icon className="size-5" aria-hidden="true" />
              </span>
              <h3 className="text-subheading">{route.title}</h3>
            </div>
            <p className="text-sm leading-relaxed text-gray-900">{route.description}</p>
            {list.length > 0 ? (
              <>
                <ul className="flex flex-col divide-y divide-gray-400 rounded-md border border-gray-400">
                  {list.map((course) => (
                    <li key={course.id}>
                      <Link
                        href={`/cursos/${course.slug}`}
                        className="flex items-center justify-between gap-4 px-4 py-3 text-sm transition-colors hover:bg-gray-100"
                      >
                        <span className="font-medium text-gray-1000">{course.title}</span>
                        <span className="shrink-0 font-mono text-xs text-gray-900">
                          {formatMinutes(course.estimatedMinutes)}
                        </span>
                      </Link>
                    </li>
                  ))}
                </ul>
                <p className="font-mono text-xs text-gray-900">
                  {pluralize(list.length, "curso", "cursos")} · {pluralize(lessons, "lección", "lecciones")} ·{" "}
                  {formatMinutes(minutes)}
                </p>
              </>
            ) : (
              <p className="rounded-md border border-dashed border-gray-400 px-4 py-3 text-sm text-gray-900">
                Muy pronto publicaremos los cursos de esta ruta.
              </p>
            )}
            <ButtonLink href="/cursos" variant="secondary" className="mt-auto self-start">
              Explorar ruta
              <ArrowRight aria-hidden="true" />
            </ButtonLink>
          </article>
        );
      })}
    </div>
  );
}

function RoutesSkeleton() {
  return (
    <div className="grid gap-4 md:grid-cols-2" role="status" aria-label="Cargando rutas">
      {[0, 1].map((i) => (
        <div key={i} className="flex flex-col gap-4 rounded-xl border border-gray-400 p-6 md:p-8">
          <Skeleton className="h-10 w-48" />
          <Skeleton className="h-4 w-full" />
          <Skeleton className="h-28 w-full" />
        </div>
      ))}
    </div>
  );
}

/* ---------- Juegos ---------- */

const games = [
  {
    icon: ListChecks,
    title: "Quiz",
    description: "Preguntas de opción múltiple, una a la vez, con la explicación de cada respuesta.",
  },
  {
    icon: ToggleLeft,
    title: "Verdadero o falso",
    description: "Desmiente mitos de internet en segundos y descubre por qué son falsos.",
  },
  {
    icon: Search,
    title: "Sopa de letras",
    description: "Encuentra los términos clave contra reloj en horizontal, vertical y diagonal.",
  },
  {
    icon: CircleCheck,
    title: "Retroalimentación inmediata",
    description: "Al terminar ves qué acertaste, qué no y el concepto que debes repasar.",
  },
  {
    icon: RotateCcw,
    title: "Reintentos ilimitados",
    description: "Vuelve a jugar cuantas veces quieras; cada intento suma a tu progreso.",
  },
  {
    icon: Star,
    title: "Califica cada juego",
    description: "De 1 a 5 estrellas: tu opinión ayuda a mejorar las actividades.",
  },
];

function GamesSection() {
  return (
    <section
      aria-labelledby="juegos-title"
      className="border-y border-gray-400 bg-background-2 py-24 md:py-32"
    >
      <Container className="flex flex-col gap-12">
        <SectionHeading
          id="juegos-title"
          eyebrow="Aprende jugando"
          title="Partidas de 2 a 5 minutos al final de cada lección"
          description="Cada lección termina con una actividad corta. La calificación ocurre en el servidor, así que nadie puede hacer trampa."
        />
        <div className="relative">
          <Cross className="-top-[7px] -left-[7px]" />
          <Cross className="-right-[7px] -bottom-[7px]" />
          <ul className="grid overflow-hidden border border-gray-400 sm:grid-cols-2 lg:grid-cols-3">
            {games.map((game) => (
              <li
                key={game.title}
                className="-mt-px -ml-px flex flex-col gap-3 border-t border-l border-gray-400 bg-background p-6 md:p-8"
              >
                <game.icon className="size-5 text-gray-1000" aria-hidden="true" />
                <h3 className="font-semibold tracking-[-0.01em]">{game.title}</h3>
                <p className="text-sm leading-relaxed text-gray-900">{game.description}</p>
              </li>
            ))}
          </ul>
        </div>
      </Container>
    </section>
  );
}

/* ---------- Docentes ---------- */

const previewBars = [
  { label: "Contraseñas seguras", value: 86 },
  { label: "Detecta el phishing", value: 72 },
  { label: "Huella digital", value: 64 },
];

const previewConcepts = [
  { label: "Enlaces acortados", value: 52, weak: true },
  { label: "Doble factor", value: 31, weak: false },
  { label: "Privacidad en redes", value: 18, weak: false },
];

function TeachersSection() {
  return (
    <section aria-labelledby="docentes-title" className="py-24 md:py-32">
      <Container className="grid items-center gap-12 lg:grid-cols-2">
        <div className="flex flex-col gap-6">
          <SectionHeading
            id="docentes-title"
            eyebrow="Para docentes"
            title="Ve quién avanza y qué conceptos cuestan más"
            description="Un dashboard con el avance de cada estudiante, el puntaje y la calificación de cada actividad y las falencias por concepto."
          />
          <ul className="flex flex-col gap-3 text-sm text-gray-900">
            <li className="flex items-start gap-3">
              <ChartColumn className="mt-0.5 size-4 shrink-0 text-gray-1000" aria-hidden="true" />
              Puntaje promedio y estrellas por actividad.
            </li>
            <li className="flex items-start gap-3">
              <TriangleExclamationPoint
                className="mt-0.5 size-4 shrink-0 text-gray-1000"
                aria-hidden="true"
              />
              Alerta cuando un concepto supera el 40 % de error.
            </li>
            <li className="flex items-start gap-3">
              <Users className="mt-0.5 size-4 shrink-0 text-gray-1000" aria-hidden="true" />
              Estudiantes inactivos por más de 7 días resaltados.
            </li>
          </ul>
          <ButtonLink href="/docente" variant="secondary" className="self-start">
            Ir al dashboard docente
            <ArrowRight aria-hidden="true" />
          </ButtonLink>
        </div>

        {/* Vista previa ilustrativa (datos de ejemplo) */}
        <figure className="rounded-xl border border-gray-400 bg-gray-100 p-2">
          <div className="rounded-lg border border-gray-400 bg-background p-6">
            <div className="grid grid-cols-3 gap-3">
              {[
                ["Estudiantes", "128"],
                ["Activos 7 d", "94"],
                ["Puntaje", "78"],
              ].map(([label, value]) => (
                <div key={label} className="rounded-md border border-gray-400 p-3">
                  <p className="text-[11px] text-gray-900">{label}</p>
                  <p className="mt-1 text-xl font-semibold tracking-[-0.02em]">{value}</p>
                </div>
              ))}
            </div>
            <p className="mt-6 text-xs font-medium text-gray-900">Puntaje promedio por actividad</p>
            <ul className="mt-3 flex flex-col gap-2">
              {previewBars.map((bar) => (
                <li key={bar.label} className="grid grid-cols-[1fr_2fr] items-center gap-3 text-xs">
                  <span className="truncate text-gray-900">{bar.label}</span>
                  <span className="h-2 rounded-full bg-gray-300">
                    <span
                      className="block h-full rounded-full bg-gray-1000"
                      style={{ width: `${bar.value}%` }}
                    />
                  </span>
                </li>
              ))}
            </ul>
            <p className="mt-6 text-xs font-medium text-gray-900">Tasa de error por concepto</p>
            <ul className="mt-3 flex flex-col gap-2">
              {previewConcepts.map((bar) => (
                <li key={bar.label} className="grid grid-cols-[1fr_2fr] items-center gap-3 text-xs">
                  <span className="truncate text-gray-900">{bar.label}</span>
                  <span className="h-2 rounded-full bg-gray-300">
                    <span
                      className={
                        bar.weak
                          ? "block h-full rounded-full bg-error"
                          : "block h-full rounded-full bg-gray-600"
                      }
                      style={{ width: `${bar.value}%` }}
                    />
                  </span>
                </li>
              ))}
            </ul>
          </div>
          <figcaption className="px-2 pt-2 pb-1 text-xs text-gray-900">
            Vista previa con datos de ejemplo.
          </figcaption>
        </figure>
      </Container>
    </section>
  );
}

/* ---------- CTA final ---------- */

function FinalCta() {
  return (
    <section aria-labelledby="cta-title" className="relative overflow-hidden border-t border-gray-400 py-24">
      <GridBackground />
      <Container className="relative flex flex-col items-center gap-6 text-center">
        <h2 id="cta-title" className="text-heading text-balance">
          Empieza hoy, en menos de cinco minutos
        </h2>
        <p className="max-w-lg text-gray-900">
          Crea tu cuenta gratis, elige tu ruta y completa tu primera lección.
        </p>
        <div className="flex flex-col gap-3 sm:flex-row">
          <ButtonLink href="/registro" size="lg">
            Crear cuenta
          </ButtonLink>
          <ButtonLink href="/login" size="lg" variant="secondary">
            Ya tengo cuenta
          </ButtonLink>
        </div>
      </Container>
    </section>
  );
}
