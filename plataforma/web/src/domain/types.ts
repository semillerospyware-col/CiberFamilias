/**
 * DTOs compartidos entre backend (src/server) y frontend (src/app, src/components).
 * Contrato definido en plataforma/ARQUITECTURA.md §7. No dependen de Supabase ni de React.
 */

export type Role = "student" | "guardian" | "teacher" | "admin";
export type Audience = "students" | "guardians";
export type ActivityType = "quiz" | "true_false" | "word_search";

export interface Profile {
  id: string;
  email: string | null;
  fullName: string;
  role: Role;
  grade: 10 | 11 | null;
  /** Cargo en la institución (solo docentes y administradores). */
  position: string | null;
  /** Área o especialidad que enseña (solo docentes y administradores). */
  specialty: string | null;
  /** Qué quiere ser en el futuro (solo estudiantes). */
  futureGoal: string | null;
}

export interface CourseSummary {
  id: string;
  slug: string;
  title: string;
  summary: string;
  audience: Audience;
  moduleCount: number;
  lessonCount: number;
  estimatedMinutes: number;
}

export interface LessonSummary {
  id: string;
  slug: string;
  position: number;
  title: string;
  estimatedMinutes: number;
  hasActivity: boolean;
  completed: boolean;
}

export interface ModuleWithLessons {
  id: string;
  position: number;
  title: string;
  summary: string;
  lessons: LessonSummary[];
}

export interface CourseDetail extends CourseSummary {
  description: string;
  modules: ModuleWithLessons[];
  enrolled: boolean;
  completedLessons: number;
}

export interface QuestionForPlay {
  id: string;
  prompt: string;
  concept: string | null;
  options: { id: string; label: string }[];
}

export interface ActivityForPlay {
  id: string;
  type: ActivityType;
  title: string;
  instructions: string;
  passingScore: number;
  questions: QuestionForPlay[];
  /** Solo para word_search: palabras a encontrar y tamaño de la cuadrícula. */
  config: { words?: string[]; gridSize?: number };
}

export interface LessonNavItem {
  slug: string;
  title: string;
}

export interface LessonDetail {
  id: string;
  slug: string;
  title: string;
  contentMd: string;
  videoUrl: string | null;
  estimatedMinutes: number;
  course: { id: string; slug: string; title: string };
  module: { title: string; position: number };
  prev: LessonNavItem | null;
  next: LessonNavItem | null;
  activity: ActivityForPlay | null;
  completed: boolean;
  enrolled: boolean;
}

export interface SubmitAttemptInput {
  activityId: string;
  answers: { questionId: string; optionId: string }[];
  foundWords: string[];
  durationSeconds: number;
}

export interface AttemptFeedback {
  questionId: string;
  correct: boolean;
  correctOptionId: string | null;
  explanation: string | null;
}

export interface AttemptResult {
  attemptId: string;
  score: number;
  correctCount: number;
  totalCount: number;
  passed: boolean;
  feedback: AttemptFeedback[];
}

export interface CourseProgress {
  courseId: string;
  courseSlug: string;
  courseTitle: string;
  completedLessons: number;
  totalLessons: number;
  percent: number;
}

export interface RecentAttempt {
  attemptId: string;
  activityTitle: string;
  score: number;
  createdAt: string;
}

export interface MyProgress {
  courses: CourseProgress[];
  recentAttempts: RecentAttempt[];
  averageScore: number | null;
}

export interface DashboardOverview {
  students: number;
  guardians: number;
  activeLast7d: number;
  avgProgress: number;
  avgScore: number;
}

export interface ActivityStat {
  activityId: string;
  title: string;
  courseTitle: string;
  type: ActivityType;
  attempts: number;
  avgScore: number;
  avgRating: number | null;
}

export interface ConceptStat {
  concept: string;
  answers: number;
  /** 0..1 */
  errorRate: number;
}

export interface StudentProgressRow {
  userId: string;
  fullName: string;
  role: Role;
  grade: 10 | 11 | null;
  completedLessons: number;
  totalLessons: number;
  percent: number;
  lastActivityAt: string | null;
  futureGoal: string | null;
}

export interface TeacherDashboard {
  overview: DashboardOverview;
  activities: ActivityStat[];
  concepts: ConceptStat[];
  students: StudentProgressRow[];
}

export type ActionResult<T> =
  | { ok: true; data: T }
  | { ok: false; error: string; fieldErrors?: Record<string, string[]> };
