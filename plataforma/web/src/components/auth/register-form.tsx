"use client";

import Link from "next/link";
import { useActionState, useState } from "react";
import { GraduationCap, Users } from "lucide-react";
import { signUpAction } from "@/server/actions/auth";
import { Button } from "@/components/ui/button";
import { FieldError, Input, Select } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils";

type SignUpRole = "student" | "guardian";

const roleOptions: { value: SignUpRole; title: string; description: string; icon: typeof Users }[] = [
  { value: "student", title: "Estudiante", description: "Grado 10.° u 11.°", icon: GraduationCap },
  { value: "guardian", title: "Padre o cuidador", description: "Acompaño a un estudiante", icon: Users },
];

export function RegisterForm() {
  const [state, formAction, pending] = useActionState(signUpAction, null);
  const [role, setRole] = useState<SignUpRole>("student");
  const [fullName, setFullName] = useState("");
  const [email, setEmail] = useState("");
  const [grade, setGrade] = useState("");

  const fieldErrors = state && !state.ok ? state.fieldErrors : undefined;
  const formError = state && !state.ok ? state.error : null;

  const describe = (field: string) => (fieldErrors?.[field] ? `${field}-error` : undefined);
  const invalid = (field: string) => (fieldErrors?.[field] ? true : undefined);

  return (
    <form action={formAction} className="grid gap-3 sm:grid-cols-2 sm:gap-x-4" noValidate>
      <fieldset className="flex flex-col gap-2 sm:col-span-2">
        <legend className="mb-2 text-[13px] font-medium">Soy…</legend>
        <div className="grid grid-cols-2 gap-3">
          {roleOptions.map((opt) => {
            const selected = role === opt.value;
            return (
              <label
                key={opt.value}
                className={cn(
                  "grid cursor-pointer grid-cols-[auto_1fr] items-center gap-x-3 rounded-xl border p-3 transition-colors duration-150 has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-offset-2 has-[:focus-visible]:outline-accent",
                  selected
                    ? "border-gray-1000 bg-gray-200"
                    : "border-gray-400 hover:border-gray-500 hover:bg-gray-100",
                )}
              >
                <input
                  type="radio"
                  name="role"
                  value={opt.value}
                  checked={selected}
                  onChange={() => setRole(opt.value)}
                  className="sr-only"
                />
                <opt.icon className="row-span-2 size-5" aria-hidden="true" />
                <span className="text-sm font-medium">{opt.title}</span>
                <span className="text-xs text-gray-900">{opt.description}</span>
              </label>
            );
          })}
        </div>
        <FieldError id="role-error" messages={fieldErrors?.role} />
      </fieldset>

      <div className={cn("flex flex-col gap-2", role !== "student" && "sm:col-span-2")}>
        <Label htmlFor="fullName">Nombre completo</Label>
        <Input
          id="fullName"
          name="fullName"
          autoComplete="name"
          required
          value={fullName}
          onChange={(e) => setFullName(e.target.value)}
          aria-invalid={invalid("fullName")}
          aria-describedby={describe("fullName")}
        />
        <FieldError id="fullName-error" messages={fieldErrors?.fullName} />
      </div>

      {role === "student" ? (
        <div className="flex flex-col gap-2">
          <Label htmlFor="grade">Grado</Label>
          <Select
            id="grade"
            name="grade"
            required
            value={grade}
            onChange={(e) => setGrade(e.target.value)}
            aria-invalid={invalid("grade")}
            aria-describedby={describe("grade")}
          >
            <option value="" disabled>
              Selecciona tu grado
            </option>
            <option value="10">10.°</option>
            <option value="11">11.°</option>
          </Select>
          <FieldError id="grade-error" messages={fieldErrors?.grade} />
        </div>
      ) : null}

      <div className="flex flex-col gap-2">
        <Label htmlFor="email">Correo electrónico</Label>
        <Input
          id="email"
          name="email"
          type="email"
          autoComplete="email"
          inputMode="email"
          required
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          aria-invalid={invalid("email")}
          aria-describedby={describe("email")}
        />
        <FieldError id="email-error" messages={fieldErrors?.email} />
      </div>

      <div className="flex flex-col gap-2">
        <Label htmlFor="password">Contraseña</Label>
        <Input
          id="password"
          name="password"
          type="password"
          autoComplete="new-password"
          required
          minLength={8}
          aria-invalid={invalid("password")}
          aria-describedby={fieldErrors?.password ? "password-error password-hint" : "password-hint"}
        />
        <FieldError id="password-error" messages={fieldErrors?.password} />
      </div>

      <p id="password-hint" className="-mt-1 text-[13px] text-gray-900 sm:col-span-2">
        Contraseña: mínimo 8 caracteres. Mejor aún, una frase que solo tú conozcas.
      </p>

      <p
        role="alert"
        className="rounded-md border border-error/40 bg-error/10 px-3 py-2 text-sm text-error empty:hidden sm:col-span-2"
      >
        {formError ?? ""}
      </p>

      <Button type="submit" disabled={pending} className="w-full sm:col-span-2">
        {pending ? "Creando cuenta…" : "Crear cuenta"}
      </Button>

      <p className="text-center text-sm text-gray-900 sm:col-span-2">
        ¿Ya tienes cuenta?{" "}
        <Link href="/login" className="font-medium text-gray-1000 underline-offset-4 hover:underline">
          Inicia sesión
        </Link>
      </p>
    </form>
  );
}
