/**
 * Tipos de la base de datos escritos a mano según plataforma/ARQUITECTURA.md §6.
 * Formato compatible con `supabase gen types typescript` para usarse con
 * `createClient<Database>` / `createServerClient<Database>`.
 *
 * Si cambia el esquema (supabase/migrations), actualiza este archivo.
 */

export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[];

type RolUsuario = "estudiante" | "acudiente" | "docente" | "administrador";
type AudienciaCurso = "estudiantes" | "acudientes";
type TipoActividad = "cuestionario" | "verdadero_falso" | "sopa_letras";

export type Database = {
  __InternalSupabase: {
    PostgrestVersion: "12";
  };
  public: {
    Tables: {
      actividades: {
        Row: {
          id: string;
          leccion_id: string;
          tipo: TipoActividad;
          titulo: string;
          instrucciones: string;
          configuracion: Json;
          puntaje_aprobacion: number;
          posicion: number;
          creado_en: string;
        };
        Insert: {
          id?: string;
          leccion_id: string;
          tipo: TipoActividad;
          titulo: string;
          instrucciones?: string;
          configuracion?: Json;
          puntaje_aprobacion?: number;
          posicion?: number;
          creado_en?: string;
        };
        Update: {
          id?: string;
          leccion_id?: string;
          tipo?: TipoActividad;
          titulo?: string;
          instrucciones?: string;
          configuracion?: Json;
          puntaje_aprobacion?: number;
          posicion?: number;
          creado_en?: string;
        };
        Relationships: [
          {
            foreignKeyName: "fk_actividades_leccion_id";
            columns: ["leccion_id"];
            isOneToOne: false;
            referencedRelation: "lecciones";
            referencedColumns: ["id"];
          },
        ];
      };
      aulas: {
        Row: {
          id: string;
          nombre: string;
          codigo: string;
          docente_id: string;
          creado_en: string;
        };
        Insert: {
          id?: string;
          nombre: string;
          codigo?: string;
          docente_id: string;
          creado_en?: string;
        };
        Update: {
          id?: string;
          nombre?: string;
          codigo?: string;
          docente_id?: string;
          creado_en?: string;
        };
        Relationships: [
          {
            foreignKeyName: "fk_aulas_docente_id";
            columns: ["docente_id"];
            isOneToOne: false;
            referencedRelation: "perfiles";
            referencedColumns: ["id"];
          },
        ];
      };
      cursos: {
        Row: {
          id: string;
          slug: string;
          titulo: string;
          resumen: string;
          descripcion: string;
          audiencia: AudienciaCurso;
          posicion: number;
          publicado: boolean;
          creado_por: string | null;
          creado_en: string;
          actualizado_en: string;
        };
        Insert: {
          id?: string;
          slug: string;
          titulo: string;
          resumen?: string;
          descripcion?: string;
          audiencia: AudienciaCurso;
          posicion?: number;
          publicado?: boolean;
          creado_por?: string | null;
          creado_en?: string;
          actualizado_en?: string;
        };
        Update: {
          id?: string;
          slug?: string;
          titulo?: string;
          resumen?: string;
          descripcion?: string;
          audiencia?: AudienciaCurso;
          posicion?: number;
          publicado?: boolean;
          creado_por?: string | null;
          creado_en?: string;
          actualizado_en?: string;
        };
        Relationships: [
          {
            foreignKeyName: "fk_cursos_creado_por";
            columns: ["creado_por"];
            isOneToOne: false;
            referencedRelation: "perfiles";
            referencedColumns: ["id"];
          },
        ];
      };
      inscripciones: {
        Row: {
          usuario_id: string;
          curso_id: string;
          inscrito_en: string;
          completado_en: string | null;
        };
        Insert: {
          usuario_id: string;
          curso_id: string;
          inscrito_en?: string;
          completado_en?: string | null;
        };
        Update: {
          usuario_id?: string;
          curso_id?: string;
          inscrito_en?: string;
          completado_en?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "fk_inscripciones_usuario_id";
            columns: ["usuario_id"];
            isOneToOne: false;
            referencedRelation: "perfiles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "fk_inscripciones_curso_id";
            columns: ["curso_id"];
            isOneToOne: false;
            referencedRelation: "cursos";
            referencedColumns: ["id"];
          },
        ];
      };
      intentos_actividad: {
        Row: {
          id: string;
          usuario_id: string;
          actividad_id: string;
          puntaje: number;
          correctas: number;
          total: number;
          duracion_segundos: number;
          calificacion: number | null;
          creado_en: string;
        };
        Insert: {
          id?: string;
          usuario_id: string;
          actividad_id: string;
          puntaje: number;
          correctas?: number;
          total?: number;
          duracion_segundos?: number;
          calificacion?: number | null;
          creado_en?: string;
        };
        Update: {
          id?: string;
          usuario_id?: string;
          actividad_id?: string;
          puntaje?: number;
          correctas?: number;
          total?: number;
          duracion_segundos?: number;
          calificacion?: number | null;
          creado_en?: string;
        };
        Relationships: [
          {
            foreignKeyName: "fk_intentos_actividad_usuario_id";
            columns: ["usuario_id"];
            isOneToOne: false;
            referencedRelation: "perfiles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "fk_intentos_actividad_actividad_id";
            columns: ["actividad_id"];
            isOneToOne: false;
            referencedRelation: "actividades";
            referencedColumns: ["id"];
          },
        ];
      };
      lecciones: {
        Row: {
          id: string;
          modulo_id: string;
          posicion: number;
          slug: string;
          titulo: string;
          contenido_md: string;
          url_video: string | null;
          minutos_estimados: number;
          creado_en: string;
        };
        Insert: {
          id?: string;
          modulo_id: string;
          posicion: number;
          slug: string;
          titulo: string;
          contenido_md?: string;
          url_video?: string | null;
          minutos_estimados?: number;
          creado_en?: string;
        };
        Update: {
          id?: string;
          modulo_id?: string;
          posicion?: number;
          slug?: string;
          titulo?: string;
          contenido_md?: string;
          url_video?: string | null;
          minutos_estimados?: number;
          creado_en?: string;
        };
        Relationships: [
          {
            foreignKeyName: "fk_lecciones_modulo_id";
            columns: ["modulo_id"];
            isOneToOne: false;
            referencedRelation: "modulos";
            referencedColumns: ["id"];
          },
        ];
      };
      miembros_aula: {
        Row: {
          aula_id: string;
          usuario_id: string;
          unido_en: string;
        };
        Insert: {
          aula_id: string;
          usuario_id: string;
          unido_en?: string;
        };
        Update: {
          aula_id?: string;
          usuario_id?: string;
          unido_en?: string;
        };
        Relationships: [
          {
            foreignKeyName: "fk_miembros_aula_aula_id";
            columns: ["aula_id"];
            isOneToOne: false;
            referencedRelation: "aulas";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "fk_miembros_aula_usuario_id";
            columns: ["usuario_id"];
            isOneToOne: false;
            referencedRelation: "perfiles";
            referencedColumns: ["id"];
          },
        ];
      };
      modulos: {
        Row: {
          id: string;
          curso_id: string;
          posicion: number;
          titulo: string;
          resumen: string;
          creado_en: string;
        };
        Insert: {
          id?: string;
          curso_id: string;
          posicion: number;
          titulo: string;
          resumen?: string;
          creado_en?: string;
        };
        Update: {
          id?: string;
          curso_id?: string;
          posicion?: number;
          titulo?: string;
          resumen?: string;
          creado_en?: string;
        };
        Relationships: [
          {
            foreignKeyName: "fk_modulos_curso_id";
            columns: ["curso_id"];
            isOneToOne: false;
            referencedRelation: "cursos";
            referencedColumns: ["id"];
          },
        ];
      };
      opciones_pregunta: {
        Row: {
          id: string;
          pregunta_id: string;
          posicion: number;
          texto: string;
          /** NO legible por anon/authenticated (privilegios por columna). No seleccionar. */
          es_correcta: boolean;
        };
        Insert: {
          id?: string;
          pregunta_id: string;
          posicion: number;
          texto: string;
          es_correcta?: boolean;
        };
        Update: {
          id?: string;
          pregunta_id?: string;
          posicion?: number;
          texto?: string;
          es_correcta?: boolean;
        };
        Relationships: [
          {
            foreignKeyName: "fk_opciones_pregunta_pregunta_id";
            columns: ["pregunta_id"];
            isOneToOne: false;
            referencedRelation: "preguntas";
            referencedColumns: ["id"];
          },
        ];
      };
      perfiles: {
        Row: {
          id: string;
          nombre_completo: string;
          rol: RolUsuario;
          grado: number | null;
          cargo: string | null;
          especialidad: string | null;
          meta_futura: string | null;
          creado_en: string;
          actualizado_en: string;
        };
        Insert: {
          id: string;
          nombre_completo: string;
          rol?: RolUsuario;
          grado?: number | null;
          cargo?: string | null;
          especialidad?: string | null;
          meta_futura?: string | null;
          creado_en?: string;
          actualizado_en?: string;
        };
        Update: {
          id?: string;
          nombre_completo?: string;
          rol?: RolUsuario;
          grado?: number | null;
          cargo?: string | null;
          especialidad?: string | null;
          meta_futura?: string | null;
          creado_en?: string;
          actualizado_en?: string;
        };
        Relationships: [];
      };
      preguntas: {
        Row: {
          id: string;
          actividad_id: string;
          posicion: number;
          enunciado: string;
          explicacion: string | null;
          concepto: string | null;
          creado_en: string;
        };
        Insert: {
          id?: string;
          actividad_id: string;
          posicion: number;
          enunciado: string;
          explicacion?: string | null;
          concepto?: string | null;
          creado_en?: string;
        };
        Update: {
          id?: string;
          actividad_id?: string;
          posicion?: number;
          enunciado?: string;
          explicacion?: string | null;
          concepto?: string | null;
          creado_en?: string;
        };
        Relationships: [
          {
            foreignKeyName: "fk_preguntas_actividad_id";
            columns: ["actividad_id"];
            isOneToOne: false;
            referencedRelation: "actividades";
            referencedColumns: ["id"];
          },
        ];
      };
      progreso_lecciones: {
        Row: {
          usuario_id: string;
          leccion_id: string;
          completado_en: string;
        };
        Insert: {
          usuario_id: string;
          leccion_id: string;
          completado_en?: string;
        };
        Update: {
          usuario_id?: string;
          leccion_id?: string;
          completado_en?: string;
        };
        Relationships: [
          {
            foreignKeyName: "fk_progreso_lecciones_usuario_id";
            columns: ["usuario_id"];
            isOneToOne: false;
            referencedRelation: "perfiles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "fk_progreso_lecciones_leccion_id";
            columns: ["leccion_id"];
            isOneToOne: false;
            referencedRelation: "lecciones";
            referencedColumns: ["id"];
          },
        ];
      };
      respuestas_intento: {
        Row: {
          intento_id: string;
          pregunta_id: string;
          opcion_id: string | null;
          es_correcta: boolean;
        };
        Insert: {
          intento_id: string;
          pregunta_id: string;
          opcion_id?: string | null;
          es_correcta?: boolean;
        };
        Update: {
          intento_id?: string;
          pregunta_id?: string;
          opcion_id?: string | null;
          es_correcta?: boolean;
        };
        Relationships: [
          {
            foreignKeyName: "fk_respuestas_intento_intento_id";
            columns: ["intento_id"];
            isOneToOne: false;
            referencedRelation: "intentos_actividad";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "fk_respuestas_intento_pregunta_id";
            columns: ["pregunta_id"];
            isOneToOne: false;
            referencedRelation: "preguntas";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "fk_respuestas_intento_opcion_id";
            columns: ["opcion_id"];
            isOneToOne: false;
            referencedRelation: "opciones_pregunta";
            referencedColumns: ["id"];
          },
        ];
      };
    };
    Views: {
      mi_progreso_cursos: {
        Row: {
          curso_id: string;
          lecciones_completadas: number;
          total_lecciones: number;
          porcentaje: number;
          curso_slug: string;
          curso_titulo: string;
        };
        Relationships: [
          {
            foreignKeyName: "fk_inscripciones_curso_id";
            columns: ["curso_id"];
            isOneToOne: false;
            referencedRelation: "cursos";
            referencedColumns: ["id"];
          },
        ];
      };
    };
    Functions: {
      calificar_intento: {
        Args: {
          p_intento_id: string;
          p_calificacion: number;
        };
        Returns: undefined;
      };
      enviar_intento_actividad: {
        Args: {
          p_actividad_id: string;
          p_respuestas: Json;
          p_duracion_segundos: number;
        };
        Returns: Json;
      };
      generar_codigo_aula: {
        Args: Record<PropertyKey, never>;
        Returns: string;
      };
      normalizar_palabra: {
        Args: {
          p_palabra: string;
        };
        Returns: string;
      };
      tablero_estadisticas_actividades: {
        Args: Record<PropertyKey, never>;
        Returns: {
          actividad_id: string;
          titulo: string;
          curso_titulo: string;
          tipo: TipoActividad;
          intentos: number;
          puntaje_promedio: number | null;
          calificacion_promedio: number | null;
        }[];
      };
      tablero_estadisticas_conceptos: {
        Args: Record<PropertyKey, never>;
        Returns: {
          concepto: string;
          respuestas: number;
          tasa_error: number | null;
        }[];
      };
      tablero_progreso_estudiantes: {
        Args: Record<PropertyKey, never>;
        Returns: {
          usuario_id: string;
          nombre_completo: string;
          rol: RolUsuario;
          grado: number | null;
          lecciones_completadas: number;
          total_lecciones: number;
          porcentaje: number | null;
          ultima_actividad_en: string | null;
          meta_futura: string | null;
        }[];
      };
      tablero_resumen: {
        Args: Record<PropertyKey, never>;
        Returns: {
          estudiantes: number;
          acudientes: number;
          activos_ultimos_7d: number;
          progreso_promedio: number | null;
          puntaje_promedio: number | null;
        }[];
      };
    };
    Enums: {
      audiencia_curso: AudienciaCurso;
      rol_usuario: RolUsuario;
      tipo_actividad: TipoActividad;
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
};

export const Constants = {
  public: {
    Enums: {
      audiencia_curso: ["estudiantes", "acudientes"],
      rol_usuario: ["estudiante", "acudiente", "docente", "administrador"],
      tipo_actividad: ["cuestionario", "verdadero_falso", "sopa_letras"],
    },
  },
} as const;

type PublicSchema = Database["public"];

export type Tables<T extends keyof PublicSchema["Tables"]> = PublicSchema["Tables"][T]["Row"];
export type TablesInsert<T extends keyof PublicSchema["Tables"]> = PublicSchema["Tables"][T]["Insert"];
export type TablesUpdate<T extends keyof PublicSchema["Tables"]> = PublicSchema["Tables"][T]["Update"];
export type Views<T extends keyof PublicSchema["Views"]> = PublicSchema["Views"][T]["Row"];
export type Enums<T extends keyof PublicSchema["Enums"]> = PublicSchema["Enums"][T];
export type FunctionReturns<T extends keyof PublicSchema["Functions"]> = PublicSchema["Functions"][T]["Returns"];
