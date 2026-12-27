import type { Metadata } from "next";
import {
  ArrowRight,
  ArrowUpRight,
  Boxes,
  Briefcase,
  Database,
  Eye,
  Gamepad2,
  GitBranch,
  Globe,
  GraduationCap,
  HeartHandshake,
  Layers,
  Lock,
  MapPin,
  Palette,
  Server,
  Zap,
} from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { ButtonLink, buttonClasses } from "@/components/ui/button";
import { Card, CardDescription, CardTitle } from "@/components/ui/card";
import { Container } from "@/components/ui/container";
import { GridBackground, GuideFrame } from "@/components/ui/grid-background";
import { milestones, team, type TeamLink, type TeamMember } from "./equipo";

export const metadata: Metadata = {
  title: "Creadores",
  description: "Conoce a quién está detrás de CiberFamilias, el proyecto del Semillero Spyware.",
};

const REPO_URL = "https://github.com/semillerospyware-col/CiberFamilias";

/** Página estática: no lee sesión ni datos, así que se prerenderiza completa. */
export default function CreatorsPage() {
  return (
    <>
      <Hero />
      <MissionSection />
      <TeamSection />
      <MilestonesSection />
      <StackSection />
      <JoinCta />
    </>
  );
}

/* ---------- Hero ---------- */

function Hero() {
  return (
    <section aria-labelledby="hero-title" className="relative overflow-hidden border-b border-gray-400">
      <GridBackground />
      <Container className="relative py-6 md:py-8">
        <GuideFrame className="bg-background/60 px-5 py-8 backdrop-blur-[1px] sm:px-8 md:px-12 md:py-9">
          <div className="mx-auto flex max-w-4xl flex-col items-center text-center">
            <p className="mb-4 inline-flex h-8 items-center gap-2 rounded-full border border-gray-400 bg-gray-100 px-3 font-mono text-[13px] text-gray-900">
              <span className="size-1.5 rounded-full bg-accent" aria-hidden="true" />
              Semillero Spyware
            </p>
            <h1 id="hero-title" className="text-hero text-balance">
              Quién está detrás de CiberFamilias
            </h1>
            <p className="mt-4 max-w-2xl text-base leading-relaxed text-pretty text-gray-900 md:text-lg">
              CiberFamilias es un proyecto del Semillero Spyware, investigado, diseñado y programado desde
              cero con una idea: la seguridad en internet se aprende mejor en familia.
            </p>
            <div className="mt-6 flex w-full flex-col items-center justify-center gap-3 sm:w-auto sm:flex-row">
              <ButtonLink href="#equipo" size="lg" className="w-full sm:w-auto">
                {team.length === 1 ? "Conoce al creador" : "Conoce al equipo"}
              </ButtonLink>
              <ButtonLink href="/cursos" size="lg" variant="secondary" className="w-full sm:w-auto">
                Ver los cursos
              </ButtonLink>
            </div>
          </div>

          <dl className="mx-auto mt-6 grid max-w-2xl grid-cols-3 divide-x divide-gray-400 rounded-xl border border-gray-400 bg-background">
            <Stat value={team.length} label={team.length === 1 ? "desarrollador" : "integrantes"} />
            <Stat value={2} label="rutas de aprendizaje" />
            <Stat value={3} label="tipos de juego" />
          </dl>
        </GuideFrame>
      </Container>
    </section>
  );
}

function Stat({ value, label }: { value: number; label: string }) {
  return (
    <div className="flex flex-col items-center gap-1 px-2 py-3 sm:px-4">
      <dt className="order-2 text-center text-[13px] text-gray-900">{label}</dt>
      <dd className="order-1 font-mono text-2xl font-semibold tracking-tight text-gray-1000 sm:text-3xl">
        {value}
      </dd>
    </div>
  );
}

/* ---------- Encabezado de sección ---------- */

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
    <div className="flex max-w-3xl flex-col gap-2">
      <p className="font-mono text-[13px] tracking-wide text-gray-900 uppercase">{eyebrow}</p>
      <h2 id={id} className="text-heading text-balance">
        {title}
      </h2>
      <p className="text-base leading-relaxed text-pretty text-gray-900">{description}</p>
    </div>
  );
}

/* ---------- Misión y principios ---------- */

const principles = [
  {
    icon: Lock,
    title: "Privacidad primero",
    description:
      "Pedimos solo los datos necesarios y la sesión vive en cookies protegidas. Enseñamos lo que practicamos.",
  },
  {
    icon: Gamepad2,
    title: "Aprender jugando",
    description:
      "Lecciones de pocos minutos con un reto al final: quices, verdadero o falso y sopas de letras.",
  },
  {
    icon: HeartHandshake,
    title: "En familia",
    description:
      "Una ruta para estudiantes y otra para padres o cuidadores, para que la conversación siga en casa.",
  },
  {
    icon: Eye,
    title: "Datos para el aula",
    description: "El docente ve dónde se sacan más puntos y qué conceptos cuestan, sin adivinar.",
  },
];

function MissionSection() {
  return (
    <section aria-labelledby="mision-title" className="py-10 md:py-12">
      <Container className="grid gap-6 lg:grid-cols-[1fr_1.4fr] lg:gap-10">
        <SectionHeading
          id="mision-title"
          eyebrow="Por qué existe"
          title="Informar antes de que pase algo"
          description="Los estudiantes de grado 10.° y 11.° pasan buena parte del día en redes, y muchas familias no saben cómo acompañarlos. CiberFamilias nace para que unos y otros reconozcan los riesgos y sepan qué hacer, con un lenguaje cercano y sin alarmismo."
        />
        <ul className="grid gap-3 sm:grid-cols-2">
          {principles.map(({ icon: Icon, title, description }) => (
            <li key={title}>
              <Card className="h-full p-4">
                <span className="mb-2 flex size-8 items-center justify-center rounded-md border border-gray-400 bg-gray-100 text-gray-1000">
                  <Icon className="size-4" aria-hidden="true" />
                </span>
                <CardTitle className="text-base">{title}</CardTitle>
                <CardDescription className="mt-1">{description}</CardDescription>
              </Card>
            </li>
          ))}
        </ul>
      </Container>
    </section>
  );
}

/* ---------- Equipo ---------- */

function initials(name: string): string {
  const parts = name.trim().split(/\s+/);
  // Con dos nombres y dos apellidos («Daniel Yesid Casallas Paez») se usa el primer apellido: DC.
  const surname = parts.length >= 4 ? parts.at(-2) : parts.length > 1 ? parts.at(-1) : "";
  return ((parts[0]?.[0] ?? "") + (surname?.[0] ?? "")).toUpperCase();
}

function TeamSection() {
  return (
    <section
      id="equipo"
      aria-labelledby="equipo-title"
      className="scroll-mt-20 border-y border-gray-400 bg-background-2 py-10 md:py-12"
    >
      <Container className="flex flex-col gap-6">
        <SectionHeading
          id="equipo-title"
          eyebrow="El equipo"
          title={team.length === 1 ? "Quién lo hace posible" : "Quiénes lo hacen posible"}
          description={
            team.length === 1
              ? "Por ahora, una sola persona se encarga de todo: investigación, contenidos, base de datos, interfaz e infraestructura."
              : "Cada integrante aporta desde su área: investigación, contenidos, diseño, desarrollo e infraestructura."
          }
        />
        {team.length === 1 ? (
          <FeaturedMember member={team[0]} />
        ) : (
          <ul className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
            {team.map((member) => (
              <li key={member.name}>
                <MemberCard member={member} />
              </li>
            ))}
          </ul>
        )}
      </Container>
    </section>
  );
}

const linkIcons: Record<TeamLink["kind"], typeof Globe> = {
  github: GitBranch,
  portfolio: Globe,
  linkedin: Briefcase,
};

const NEW_TAB = { target: "_blank", rel: "noopener noreferrer" } as const;

function FocusTags({ member }: { member: TeamMember }) {
  return (
    <ul aria-label={`Enfoque de ${member.name}`} className="flex flex-wrap gap-1.5">
      {member.focus.map((topic) => (
        <li
          key={topic}
          className="rounded-md border border-gray-400 px-2 py-0.5 font-mono text-[12px] text-gray-900"
        >
          {topic}
        </li>
      ))}
    </ul>
  );
}

/** Perfil amplio para cuando el equipo es de una sola persona. */
function FeaturedMember({ member }: { member: TeamMember }) {
  return (
    <article
      aria-labelledby="perfil-nombre"
      className="grid overflow-hidden rounded-xl border border-gray-400 bg-background md:grid-cols-[320px_1fr]"
    >
      <div className="flex flex-col gap-4 border-b border-gray-400 p-5 md:border-r md:border-b-0">
        <span
          aria-hidden="true"
          className="flex size-16 items-center justify-center rounded-full border border-gray-400 bg-gray-200 font-mono text-lg font-medium text-gray-1000"
        >
          {initials(member.name)}
        </span>
        <div className="flex flex-col gap-2">
          <h3
            id="perfil-nombre"
            className="text-xl font-semibold tracking-[-0.02em] text-balance text-gray-1000"
          >
            {member.name}
          </h3>
          <p className="text-gray-900">{member.role}</p>
          <Badge className="self-start">{member.area}</Badge>
        </div>
        <dl className="flex flex-col gap-2 text-sm text-gray-900">
          {member.degree ? (
            <div className="flex items-center gap-2">
              <dt className="sr-only">Título</dt>
              <GraduationCap className="size-4 shrink-0" aria-hidden="true" />
              <dd>{member.degree}</dd>
            </div>
          ) : null}
          {member.location ? (
            <div className="flex items-center gap-2">
              <dt className="sr-only">Ubicación</dt>
              <MapPin className="size-4 shrink-0" aria-hidden="true" />
              <dd>{member.location}</dd>
            </div>
          ) : null}
        </dl>
        {member.links?.length ? (
          <ul aria-label={`Enlaces de ${member.name}`} className="flex flex-wrap gap-2">
            {member.links.map((link) => {
              const Icon = linkIcons[link.kind];
              return (
                <li key={link.href}>
                  <a href={link.href} {...NEW_TAB} className={buttonClasses("secondary", "sm")}>
                    <Icon aria-hidden="true" />
                    {link.label}
                    <span className="sr-only"> (se abre en una pestaña nueva)</span>
                  </a>
                </li>
              );
            })}
          </ul>
        ) : null}
      </div>

      <div className="flex flex-col gap-5 p-5">
        <p className="text-base leading-relaxed text-pretty text-gray-1000/90">{member.bio}</p>
        <div className="flex flex-col gap-3">
          <h4 className="font-mono text-[13px] tracking-wide text-gray-900 uppercase">Enfoque</h4>
          <FocusTags member={member} />
        </div>
        {member.projects?.length ? (
          <div className="flex flex-col gap-3">
            <h4 className="font-mono text-[13px] tracking-wide text-gray-900 uppercase">Otros proyectos</h4>
            <ul className="grid gap-px overflow-hidden rounded-xl border border-gray-400 bg-gray-400 xl:grid-cols-3">
              {member.projects.map((project) => (
                <li key={project.name} className="flex flex-col gap-1.5 bg-background p-3">
                  {project.href ? (
                    <a
                      href={project.href}
                      {...NEW_TAB}
                      className="inline-flex items-center gap-1 self-start font-medium text-gray-1000 underline-offset-4 hover:underline"
                    >
                      {project.name}
                      <ArrowUpRight className="size-3.5" aria-hidden="true" />
                      <span className="sr-only"> (se abre en una pestaña nueva)</span>
                    </a>
                  ) : (
                    <p className="font-medium text-gray-1000">{project.name}</p>
                  )}
                  <p className="text-sm leading-relaxed text-gray-900">{project.description}</p>
                  <p className="font-mono text-[12px] text-gray-900">{project.tags.join(" · ")}</p>
                </li>
              ))}
            </ul>
          </div>
        ) : null}
      </div>
    </article>
  );
}

function MemberCard({ member }: { member: TeamMember }) {
  return (
    <Card interactive className="flex h-full flex-col gap-4">
      <div className="flex items-start gap-4">
        <span
          aria-hidden="true"
          className="flex size-12 shrink-0 items-center justify-center rounded-full border border-gray-400 bg-gray-200 font-mono text-sm font-medium text-gray-1000"
        >
          {initials(member.name)}
        </span>
        <div className="min-w-0 flex-1">
          <CardTitle className="text-base">{member.name}</CardTitle>
          <p className="mt-0.5 text-sm text-gray-900">{member.role}</p>
          {member.degree ? (
            <p className="mt-0.5 font-mono text-[12px] text-gray-900">{member.degree}</p>
          ) : null}
        </div>
        <Badge>{member.area}</Badge>
      </div>
      <CardDescription className="flex-1">{member.bio}</CardDescription>
      <FocusTags member={member} />
    </Card>
  );
}

/* ---------- Hitos ---------- */

function MilestonesSection() {
  return (
    <section aria-labelledby="hitos-title" className="py-10 md:py-12">
      <Container className="grid gap-6 lg:grid-cols-[1fr_1.4fr] lg:gap-10">
        <SectionHeading
          id="hitos-title"
          eyebrow="Recorrido"
          title="Del aula a la plataforma"
          description="Empezamos escuchando a las familias y avanzamos por fases cortas, probando cada idea antes de construirla."
        />
        <ol className="relative flex flex-col gap-4 border-l border-gray-400 pl-8">
          {milestones.map((milestone, index) => {
            const upcoming = index === milestones.length - 1;
            return (
              <li key={milestone.title} className="relative">
                <span
                  aria-hidden="true"
                  className={
                    upcoming
                      ? "absolute top-1.5 -left-[37px] size-[9px] rounded-full border border-gray-600 bg-background"
                      : "absolute top-1.5 -left-[37px] size-[9px] rounded-full bg-gray-1000"
                  }
                />
                <p className="font-mono text-[13px] text-gray-900">{milestone.date}</p>
                <h3 className="mt-1 text-lg font-semibold tracking-[-0.02em] text-gray-1000">
                  {milestone.title}
                </h3>
                <p className="mt-1 max-w-lg text-sm leading-relaxed text-gray-900">{milestone.description}</p>
              </li>
            );
          })}
        </ol>
      </Container>
    </section>
  );
}

/* ---------- Tecnología ---------- */

const stack = [
  {
    icon: Layers,
    name: "Next.js 16",
    description: "Interfaz y Server Actions; la sesión nunca toca el navegador.",
  },
  {
    icon: Database,
    name: "PostgreSQL 17",
    description: "Modelo relacional con seguridad por fila y calificación en SQL.",
  },
  {
    icon: Server,
    name: "Supabase",
    description: "Autenticación y API REST autohospedadas, sin depender de la nube.",
  },
  { icon: Zap, name: "Valkey 8", description: "Caché del catálogo y límite de peticiones contra abusos." },
  { icon: Boxes, name: "Docker Compose", description: "Todo el entorno se levanta con un solo comando." },
  {
    icon: Palette,
    name: "Figma",
    description: "Diseño de pantallas y del sistema visual inspirado en Geist.",
  },
];

function StackSection() {
  return (
    <section aria-labelledby="stack-title" className="border-t border-gray-400 py-10 md:py-12">
      <Container className="flex flex-col gap-6">
        <SectionHeading
          id="stack-title"
          eyebrow="Cómo lo construimos"
          title="Herramientas abiertas y buenas prácticas"
          description="Tecnologías abiertas que se pueden estudiar, mantener y desplegar en un colegio."
        />
        <ul className="grid grid-cols-1 gap-px overflow-hidden rounded-xl border border-gray-400 bg-gray-400 sm:grid-cols-2 lg:grid-cols-3">
          {stack.map(({ icon: Icon, name, description }) => (
            <li key={name} className="flex gap-3 bg-background p-4">
              <Icon className="mt-0.5 size-5 shrink-0 text-gray-1000" aria-hidden="true" />
              <div>
                <p className="font-medium text-gray-1000">{name}</p>
                <p className="mt-1 text-sm leading-relaxed text-gray-900">{description}</p>
              </div>
            </li>
          ))}
        </ul>
      </Container>
    </section>
  );
}

/* ---------- Llamado final ---------- */

function JoinCta() {
  return (
    <section
      aria-labelledby="sumate-title"
      className="relative overflow-hidden border-t border-gray-400 py-12"
    >
      <GridBackground />
      <Container className="relative flex flex-col items-center gap-4 text-center">
        <h2 id="sumate-title" className="text-heading text-balance">
          ¿Quieres sumarte al semillero?
        </h2>
        <p className="max-w-lg text-pretty text-gray-900">
          Buscamos estudiantes, docentes y familias que quieran probar la plataforma, escribir contenidos o
          programar con nosotros.
        </p>
        <div className="flex flex-col gap-3 sm:flex-row">
          <ButtonLink href={REPO_URL} target="_blank" rel="noopener noreferrer" size="lg">
            <GitBranch aria-hidden="true" />
            Ver el código
            <span className="sr-only"> (se abre en una pestaña nueva)</span>
          </ButtonLink>
          <ButtonLink href="/registro" size="lg" variant="secondary">
            Probar la plataforma
            <ArrowRight aria-hidden="true" />
          </ButtonLink>
        </div>
      </Container>
    </section>
  );
}
