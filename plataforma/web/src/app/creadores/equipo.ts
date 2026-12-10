/*
 * Equipo creador de CiberFamilias (Semillero Spyware).
 * Para sumar integrantes, agrégalos a `team`: la cuadrícula del equipo se adapta sola.
 */

export type TeamArea = "Liderazgo" | "Desarrollo" | "Diseño" | "Contenidos" | "Infraestructura" | "Asesoría";

export type TeamMember = {
  name: string;
  role: string;
  /** Título profesional, si aplica. */
  degree?: string;
  area: TeamArea;
  bio: string;
  /** Temas o tareas en los que se enfoca, como etiquetas cortas. */
  focus: string[];
};

export const team: TeamMember[] = [
  {
    name: "Daniel Yesid Casallas Paez",
    role: "Desarrollador",
    degree: "Ingeniero de Sistemas",
    area: "Desarrollo",
    bio: "Por ahora es el único desarrollador del proyecto: lo lleva de punta a punta, desde el análisis y los casos de uso hasta la base de datos, la interfaz, los juegos y la infraestructura.",
    focus: ["Full stack", "Next.js", "PostgreSQL", "Supabase", "Docker", "Ciberseguridad"],
  },
];

export type Milestone = { date: string; title: string; description: string };

export const milestones: Milestone[] = [
  {
    date: "2026 · fase 1",
    title: "Escuchamos a las familias",
    description:
      "Encuestas y conversaciones con estudiantes, acudientes y docentes sobre los riesgos que viven en internet.",
  },
  {
    date: "2026 · fase 2",
    title: "Análisis y diseño",
    description:
      "Requisitos, casos de uso y diagramas UML; definimos las rutas para estudiantes y para padres o cuidadores.",
  },
  {
    date: "Diciembre 2026",
    title: "MVP de cursos",
    description:
      "Primera versión con lecciones, juegos calificados en la base de datos y panel para docentes.",
  },
  {
    date: "Próximamente",
    title: "Piloto en colegios",
    description:
      "Aulas por código, más juegos (crucigrama y retos de reflejos) y reportes para las familias.",
  },
];
