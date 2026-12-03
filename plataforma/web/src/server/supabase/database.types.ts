/**
 * Tipos de la base de datos escritos a mano según plataforma/ARQUITECTURA.md §6.
 * Formato compatible con `supabase gen types typescript` para usarse con
 * `createClient<Database>` / `createServerClient<Database>`.
 *
 * Si cambia el esquema (supabase/migrations), actualiza este archivo.
 */

export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[];

type UserRole = "student" | "guardian" | "teacher" | "admin";
type CourseAudience = "students" | "guardians";
type ActivityType = "quiz" | "true_false" | "word_search";

export type Database = {
  __InternalSupabase: {
    PostgrestVersion: "12";
  };
  public: {
    Tables: {
      profiles: {
        Row: {
          id: string;
          full_name: string;
          role: UserRole;
          grade: number | null;
          created_at: string;
          updated_at: string;
        };
        Insert: {
          id: string;
          full_name: string;
          role?: UserRole;
          grade?: number | null;
          created_at?: string;
          updated_at?: string;
        };
        Update: {
          id?: string;
          full_name?: string;
          role?: UserRole;
          grade?: number | null;
          created_at?: string;
          updated_at?: string;
        };
        Relationships: [];
      };
      classrooms: {
        Row: {
          id: string;
          name: string;
          code: string;
          teacher_id: string;
          created_at: string;
        };
        Insert: {
          id?: string;
          name: string;
          code: string;
          teacher_id: string;
          created_at?: string;
        };
        Update: {
          id?: string;
          name?: string;
          code?: string;
          teacher_id?: string;
          created_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "classrooms_teacher_id_fkey";
            columns: ["teacher_id"];
            isOneToOne: false;
            referencedRelation: "profiles";
            referencedColumns: ["id"];
          },
        ];
      };
      classroom_members: {
        Row: {
          classroom_id: string;
          user_id: string;
          joined_at: string;
        };
        Insert: {
          classroom_id: string;
          user_id: string;
          joined_at?: string;
        };
        Update: {
          classroom_id?: string;
          user_id?: string;
          joined_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "classroom_members_classroom_id_fkey";
            columns: ["classroom_id"];
            isOneToOne: false;
            referencedRelation: "classrooms";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "classroom_members_user_id_fkey";
            columns: ["user_id"];
            isOneToOne: false;
            referencedRelation: "profiles";
            referencedColumns: ["id"];
          },
        ];
      };
      courses: {
        Row: {
          id: string;
          slug: string;
          title: string;
          summary: string;
          description: string;
          audience: CourseAudience;
          position: number;
          is_published: boolean;
          created_by: string | null;
          created_at: string;
          updated_at: string;
        };
        Insert: {
          id?: string;
          slug: string;
          title: string;
          summary: string;
          description: string;
          audience: CourseAudience;
          position?: number;
          is_published?: boolean;
          created_by?: string | null;
          created_at?: string;
          updated_at?: string;
        };
        Update: {
          id?: string;
          slug?: string;
          title?: string;
          summary?: string;
          description?: string;
          audience?: CourseAudience;
          position?: number;
          is_published?: boolean;
          created_by?: string | null;
          created_at?: string;
          updated_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "courses_created_by_fkey";
            columns: ["created_by"];
            isOneToOne: false;
            referencedRelation: "profiles";
            referencedColumns: ["id"];
          },
        ];
      };
      modules: {
        Row: {
          id: string;
          course_id: string;
          position: number;
          title: string;
          summary: string;
          created_at: string;
        };
        Insert: {
          id?: string;
          course_id: string;
          position: number;
          title: string;
          summary: string;
          created_at?: string;
        };
        Update: {
          id?: string;
          course_id?: string;
          position?: number;
          title?: string;
          summary?: string;
          created_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "modules_course_id_fkey";
            columns: ["course_id"];
            isOneToOne: false;
            referencedRelation: "courses";
            referencedColumns: ["id"];
          },
        ];
      };
      lessons: {
        Row: {
          id: string;
          module_id: string;
          position: number;
          slug: string;
          title: string;
          content_md: string;
          video_url: string | null;
          estimated_minutes: number;
          created_at: string;
        };
        Insert: {
          id?: string;
          module_id: string;
          position: number;
          slug: string;
          title: string;
          content_md: string;
          video_url?: string | null;
          estimated_minutes?: number;
          created_at?: string;
        };
        Update: {
          id?: string;
          module_id?: string;
          position?: number;
          slug?: string;
          title?: string;
          content_md?: string;
          video_url?: string | null;
          estimated_minutes?: number;
          created_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "lessons_module_id_fkey";
            columns: ["module_id"];
            isOneToOne: false;
            referencedRelation: "modules";
            referencedColumns: ["id"];
          },
        ];
      };
      activities: {
        Row: {
          id: string;
          lesson_id: string;
          type: ActivityType;
          title: string;
          instructions: string;
          config: Json;
          passing_score: number;
          position: number;
          created_at: string;
        };
        Insert: {
          id?: string;
          lesson_id: string;
          type: ActivityType;
          title: string;
          instructions: string;
          config?: Json;
          passing_score?: number;
          position?: number;
          created_at?: string;
        };
        Update: {
          id?: string;
          lesson_id?: string;
          type?: ActivityType;
          title?: string;
          instructions?: string;
          config?: Json;
          passing_score?: number;
          position?: number;
          created_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "activities_lesson_id_fkey";
            columns: ["lesson_id"];
            isOneToOne: false;
            referencedRelation: "lessons";
            referencedColumns: ["id"];
          },
        ];
      };
      questions: {
        Row: {
          id: string;
          activity_id: string;
          position: number;
          prompt: string;
          explanation: string | null;
          concept: string | null;
          created_at: string;
        };
        Insert: {
          id?: string;
          activity_id: string;
          position: number;
          prompt: string;
          explanation?: string | null;
          concept?: string | null;
          created_at?: string;
        };
        Update: {
          id?: string;
          activity_id?: string;
          position?: number;
          prompt?: string;
          explanation?: string | null;
          concept?: string | null;
          created_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "questions_activity_id_fkey";
            columns: ["activity_id"];
            isOneToOne: false;
            referencedRelation: "activities";
            referencedColumns: ["id"];
          },
        ];
      };
      question_options: {
        Row: {
          id: string;
          question_id: string;
          position: number;
          label: string;
          /** NO legible por anon/authenticated (privilegios por columna). No seleccionar. */
          is_correct: boolean;
          created_at: string;
        };
        Insert: {
          id?: string;
          question_id: string;
          position: number;
          label: string;
          is_correct?: boolean;
          created_at?: string;
        };
        Update: {
          id?: string;
          question_id?: string;
          position?: number;
          label?: string;
          is_correct?: boolean;
          created_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "question_options_question_id_fkey";
            columns: ["question_id"];
            isOneToOne: false;
            referencedRelation: "questions";
            referencedColumns: ["id"];
          },
        ];
      };
      enrollments: {
        Row: {
          user_id: string;
          course_id: string;
          enrolled_at: string;
          completed_at: string | null;
        };
        Insert: {
          user_id: string;
          course_id: string;
          enrolled_at?: string;
          completed_at?: string | null;
        };
        Update: {
          user_id?: string;
          course_id?: string;
          enrolled_at?: string;
          completed_at?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "enrollments_user_id_fkey";
            columns: ["user_id"];
            isOneToOne: false;
            referencedRelation: "profiles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "enrollments_course_id_fkey";
            columns: ["course_id"];
            isOneToOne: false;
            referencedRelation: "courses";
            referencedColumns: ["id"];
          },
        ];
      };
      lesson_progress: {
        Row: {
          user_id: string;
          lesson_id: string;
          completed_at: string;
        };
        Insert: {
          user_id: string;
          lesson_id: string;
          completed_at?: string;
        };
        Update: {
          user_id?: string;
          lesson_id?: string;
          completed_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "lesson_progress_user_id_fkey";
            columns: ["user_id"];
            isOneToOne: false;
            referencedRelation: "profiles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "lesson_progress_lesson_id_fkey";
            columns: ["lesson_id"];
            isOneToOne: false;
            referencedRelation: "lessons";
            referencedColumns: ["id"];
          },
        ];
      };
      activity_attempts: {
        Row: {
          id: string;
          user_id: string;
          activity_id: string;
          score: number;
          correct_count: number;
          total_count: number;
          duration_seconds: number;
          rating: number | null;
          created_at: string;
        };
        Insert: {
          id?: string;
          user_id: string;
          activity_id: string;
          score: number;
          correct_count: number;
          total_count: number;
          duration_seconds?: number;
          rating?: number | null;
          created_at?: string;
        };
        Update: {
          id?: string;
          user_id?: string;
          activity_id?: string;
          score?: number;
          correct_count?: number;
          total_count?: number;
          duration_seconds?: number;
          rating?: number | null;
          created_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "activity_attempts_user_id_fkey";
            columns: ["user_id"];
            isOneToOne: false;
            referencedRelation: "profiles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "activity_attempts_activity_id_fkey";
            columns: ["activity_id"];
            isOneToOne: false;
            referencedRelation: "activities";
            referencedColumns: ["id"];
          },
        ];
      };
      attempt_answers: {
        Row: {
          attempt_id: string;
          question_id: string;
          option_id: string | null;
          is_correct: boolean;
        };
        Insert: {
          attempt_id: string;
          question_id: string;
          option_id?: string | null;
          is_correct: boolean;
        };
        Update: {
          attempt_id?: string;
          question_id?: string;
          option_id?: string | null;
          is_correct?: boolean;
        };
        Relationships: [
          {
            foreignKeyName: "attempt_answers_attempt_id_fkey";
            columns: ["attempt_id"];
            isOneToOne: false;
            referencedRelation: "activity_attempts";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "attempt_answers_question_id_fkey";
            columns: ["question_id"];
            isOneToOne: false;
            referencedRelation: "questions";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "attempt_answers_option_id_fkey";
            columns: ["option_id"];
            isOneToOne: false;
            referencedRelation: "question_options";
            referencedColumns: ["id"];
          },
        ];
      };
    };
    Views: {
      my_course_progress: {
        Row: {
          course_id: string;
          completed_lessons: number;
          total_lessons: number;
          percent: number;
        };
        Relationships: [
          {
            foreignKeyName: "enrollments_course_id_fkey";
            columns: ["course_id"];
            isOneToOne: false;
            referencedRelation: "courses";
            referencedColumns: ["id"];
          },
        ];
      };
    };
    Functions: {
      is_staff: {
        Args: Record<PropertyKey, never>;
        Returns: boolean;
      };
      submit_activity_attempt: {
        Args: {
          p_activity_id: string;
          p_answers: Json;
          p_duration_seconds: number;
        };
        Returns: Json;
      };
      rate_attempt: {
        Args: {
          p_attempt_id: string;
          p_rating: number;
        };
        Returns: undefined;
      };
      dashboard_overview: {
        Args: Record<PropertyKey, never>;
        Returns: {
          students: number;
          guardians: number;
          active_last_7d: number;
          avg_progress: number | null;
          avg_score: number | null;
        }[];
      };
      dashboard_activity_stats: {
        Args: Record<PropertyKey, never>;
        Returns: {
          activity_id: string;
          title: string;
          course_title: string;
          type: ActivityType;
          attempts: number;
          avg_score: number | null;
          avg_rating: number | null;
        }[];
      };
      dashboard_concept_stats: {
        Args: Record<PropertyKey, never>;
        Returns: {
          concept: string;
          answers: number;
          error_rate: number | null;
        }[];
      };
      dashboard_student_progress: {
        Args: Record<PropertyKey, never>;
        Returns: {
          user_id: string;
          full_name: string;
          role: UserRole;
          grade: number | null;
          completed_lessons: number;
          total_lessons: number;
          percent: number | null;
          last_activity_at: string | null;
        }[];
      };
    };
    Enums: {
      user_role: UserRole;
      course_audience: CourseAudience;
      activity_type: ActivityType;
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
};

type PublicSchema = Database["public"];

export type Tables<T extends keyof PublicSchema["Tables"]> = PublicSchema["Tables"][T]["Row"];
export type TablesInsert<T extends keyof PublicSchema["Tables"]> = PublicSchema["Tables"][T]["Insert"];
export type Views<T extends keyof PublicSchema["Views"]> = PublicSchema["Views"][T]["Row"];
export type Enums<T extends keyof PublicSchema["Enums"]> = PublicSchema["Enums"][T];
export type FunctionReturns<T extends keyof PublicSchema["Functions"]> = PublicSchema["Functions"][T]["Returns"];
