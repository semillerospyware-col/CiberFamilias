/*
 * Equipo creador de CiberFamilias (Semillero Spyware).
 * Para sumar integrantes, agrégalos a `team`: la cuadrícula del equipo se adapta sola.
 */

export type TeamArea = "Liderazgo" | "Desarrollo" | "Diseño" | "Contenidos" | "Infraestructura" | "Asesoría";

export type TeamLink = { kind: "github" | "portfolio" | "linkedin"; label: string; href: string };

export type TeamProject = { name: string; description: string; tags: string[]; href?: string };

export type TeamMember = {
  name: string;
  role: string;
  /** Título profesional, si aplica. */
  degree?: string;
  location?: string;
  area: TeamArea;
  bio: string;
  /** Temas o tecnologías en los que se enfoca, como etiquetas cortas. */
  focus: string[];
  links?: TeamLink[];
  /** Otros proyectos, fuera de CiberFamilias. */
  projects?: TeamProject[];
};

export const team: TeamMember[] = [
  {
    name: "Daniel Yesid Casallas Paez",
    role: "Desarrollador full stack",
    degree: "Ingeniero de Sistemas",
    location: "Bogotá, Colombia",
    area: "Desarrollo",
    bio: "Hoy es el único desarrollador de CiberFamilias y la lleva de punta a punta: análisis, base de datos, backend, interfaz, juegos e infraestructura. Su experiencia está en el desarrollo backend, la ingeniería de datos y la inteligencia artificial: pipelines ETL sobre millones de registros, modelos predictivos y agentes de IA que responden preguntas de negocio con datos estructurados.",
    focus: [
      "Next.js",
      "Node.js",
      "PostgreSQL",
      "Python",
      "Docker",
      "Machine learning",
      "Agentes de IA",
      "Ciberseguridad",
    ],
    links: [
      { kind: "github", label: "GitHub", href: "https://github.com/yesidcasallas" },
      { kind: "portfolio", label: "Portafolio", href: "https://www.yesidcasallas.online/" },
      { kind: "linkedin", label: "LinkedIn", href: "https://www.linkedin.com/in/yesidcasallas/" },
    ],
    projects: [
      {
        name: "Predicción de abandono de clientes",
        description:
          "Modelo de machine learning sobre más de 210.000 registros y 235 variables, con el procesamiento migrado de Pandas a PySpark.",
        tags: ["Python", "PySpark", "XGBoost"],
      },
      {
        name: "Agentes de IA para datos",
        description:
          "Agentes que responden preguntas comerciales en lenguaje natural sobre datos estructurados, con enrutamiento entre agentes especializados.",
        tags: ["Python", "Polars", "LLMs"],
      },
      {
        name: "pitagoras-ml",
        description:
          "Calculadora de triángulos rectángulos con una red neuronal y visualización de sus capas en tiempo real.",
        tags: ["Astro", "Redes neuronales"],
        href: "https://pitagoras-ml.vercel.app",
      },
    ],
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
