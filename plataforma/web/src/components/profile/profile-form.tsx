"use client";

import { useActionState, useEffect, useRef, useState } from "react";
import { CircleCheck } from "lucide-react";
import type { Profile } from "@/domain/types";
import { updateProfileAction } from "@/server/actions/profile";
import { Button } from "@/components/ui/button";
import { FieldError, Input, Select } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { isStaff } from "@/lib/utils";

const POSITIONS = [
  "Docente de aula",
  "Dirección de grupo",
  "Coordinación académica",
  "Coordinación de convivencia",
  "Orientación escolar",
  "Rectoría",
];

const SPECIALTIES = [
  "Tecnología e Informática",
  "Matemáticas",
  "Ciencias Naturales",
  "Ciencias Sociales",
  "Lengua Castellana",
  "Inglés",
  "Ética y Valores",
  "Educación Artística",
  "Educación Física",
];

/** Formulario del perfil: los campos dependen del rol (el servidor vuelve a comprobarlo). */
export function ProfileForm({ profile }: { profile: Profile }) {
  const [state, formAction, pending] = useActionState(updateProfileAction, null);
  const formRef = useRef<HTMLFormElement>(null);
  // Controlados: React reinicia los campos no controlados al terminar la acción.
  const [values, setValues] = useState({
    fullName: profile.fullName,
    grade: profile.grade ? String(profile.grade) : "",
    position: profile.position ?? "",
    specialty: profile.specialty ?? "",
    futureGoal: profile.futureGoal ?? "",
  });
  const [edited, setEdited] = useState(false);

  const student = profile.role === "student";
  const staff = isStaff(profile.role);
  const fieldErrors = state && !state.ok ? state.fieldErrors : undefined;
  const formError = state && !state.ok ? state.error : "";
  const saved = Boolean(state?.ok) && !edited && !pending;

  // Tras un envío con errores, el foco va al primer campo por corregir.
  useEffect(() => {
    if (state && !state.ok) formRef.current?.querySelector<HTMLElement>("[aria-invalid=true]")?.focus();
  }, [state]);

  const field = (name: keyof typeof values, hint = false) => ({
    // Prefijo propio: Next conserva ocultas las rutas anteriores (registro, login) con esos mismos ids.
    id: `perfil-${name}`,
    name,
    value: values[name],
    onChange: (event: { target: { value: string } }) => {
      setValues((current) => ({ ...current, [name]: event.target.value }));
      setEdited(true);
    },
    "aria-invalid": fieldErrors?.[name] ? true : undefined,
    "aria-describedby":
      [fieldErrors?.[name] && `perfil-${name}-error`, hint && `perfil-${name}-hint`].filter(Boolean).join(" ") || undefined,
  });

  return (
    <form
      ref={formRef}
      action={formAction}
      onSubmit={() => setEdited(false)}
      noValidate
      className="grid gap-4 rounded-xl border border-gray-400 p-4 sm:grid-cols-2 sm:p-5"
    >
      <h2 className="text-subheading sm:col-span-2">Datos personales</h2>

      <div className="flex flex-col gap-2">
        <Label htmlFor="perfil-fullName">Nombre completo</Label>
        <Input {...field("fullName")} autoComplete="name" required maxLength={80} />
        <FieldError id="perfil-fullName-error" messages={fieldErrors?.fullName} />
      </div>

      <div className="flex flex-col gap-2">
        <Label htmlFor="perfil-email">Correo electrónico</Label>
        <Input
          id="perfil-email"
          type="email"
          value={profile.email ?? ""}
          readOnly
          aria-describedby="perfil-email-hint"
          className="bg-gray-100 text-gray-900"
        />
        <p id="perfil-email-hint" className="text-[13px] text-gray-900">
          Es tu usuario para entrar y no se puede cambiar aquí.
        </p>
      </div>

      {student ? (
        <>
          <div className="flex flex-col gap-2">
            <Label htmlFor="perfil-grade">Grado</Label>
            <Select {...field("grade")} required>
              <option value="" disabled>
                Selecciona tu grado
              </option>
              <option value="10">10.°</option>
              <option value="11">11.°</option>
            </Select>
            <FieldError id="perfil-grade-error" messages={fieldErrors?.grade} />
          </div>

          <div className="flex flex-col gap-2">
            <Label htmlFor="perfil-futureGoal">¿Qué quieres ser en el futuro? (opcional)</Label>
            <Input
              {...field("futureGoal", true)}
              autoComplete="off"
              maxLength={120}
              placeholder="Ej.: ingeniería de sistemas, veterinaria, música…"
            />
            <FieldError id="perfil-futureGoal-error" messages={fieldErrors?.futureGoal} />
            <p id="perfil-futureGoal-hint" className="text-[13px] text-gray-900">
              Tus docentes podrán verlo. Puedes cambiarlo cuando quieras.
            </p>
          </div>
        </>
      ) : null}

      {staff ? (
        <>
          <div className="flex flex-col gap-2">
            <Label htmlFor="perfil-position">Cargo (opcional)</Label>
            <Input
              {...field("position")}
              list="cargos"
              autoComplete="organization-title"
              maxLength={80}
              placeholder="Ej.: Docente de aula"
            />
            <datalist id="cargos">
              {POSITIONS.map((option) => (
                <option key={option} value={option} />
              ))}
            </datalist>
            <FieldError id="perfil-position-error" messages={fieldErrors?.position} />
          </div>

          <div className="flex flex-col gap-2">
            <Label htmlFor="perfil-specialty">Especialidad o área (opcional)</Label>
            <Input
              {...field("specialty")}
              list="especialidades"
              autoComplete="off"
              maxLength={80}
              placeholder="Ej.: Tecnología e Informática"
            />
            <datalist id="especialidades">
              {SPECIALTIES.map((option) => (
                <option key={option} value={option} />
              ))}
            </datalist>
            <FieldError id="perfil-specialty-error" messages={fieldErrors?.specialty} />
          </div>
        </>
      ) : null}

      <p
        role="alert"
        className="rounded-md border border-error/40 bg-error/10 px-3 py-2 text-sm text-error empty:hidden sm:col-span-2"
      >
        {formError}
      </p>

      <div className="flex flex-wrap items-center gap-3 sm:col-span-2">
        <Button type="submit" disabled={pending}>
          {pending ? "Guardando…" : "Guardar cambios"}
        </Button>
        <p role="status" className="flex items-center gap-1.5 text-sm text-success">
          {saved ? (
            <>
              <CircleCheck className="size-4" aria-hidden="true" />
              Perfil actualizado
            </>
          ) : null}
        </p>
      </div>
    </form>
  );
}
