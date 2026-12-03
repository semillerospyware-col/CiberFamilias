"use client";

import Link from "next/link";
import { useActionState, useState } from "react";
import { signInAction } from "@/server/actions/auth";
import { Button } from "@/components/ui/button";
import { FieldError, Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

export function LoginForm({ next }: { next?: string }) {
  const [state, formAction, pending] = useActionState(signInAction, null);
  const [email, setEmail] = useState("");
  const fieldErrors = state && !state.ok ? state.fieldErrors : undefined;
  const formError = state && !state.ok ? state.error : null;

  return (
    <form action={formAction} className="flex flex-col gap-5" noValidate>
      {next ? <input type="hidden" name="next" value={next} /> : null}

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
          aria-invalid={fieldErrors?.email ? true : undefined}
          aria-describedby={fieldErrors?.email ? "email-error" : undefined}
        />
        <FieldError id="email-error" messages={fieldErrors?.email} />
      </div>

      <div className="flex flex-col gap-2">
        <Label htmlFor="password">Contraseña</Label>
        <Input
          id="password"
          name="password"
          type="password"
          autoComplete="current-password"
          required
          aria-invalid={fieldErrors?.password ? true : undefined}
          aria-describedby={fieldErrors?.password ? "password-error" : undefined}
        />
        <FieldError id="password-error" messages={fieldErrors?.password} />
      </div>

      <p
        role="alert"
        className="rounded-md border border-error/40 bg-error/10 px-3 py-2 text-sm text-error empty:hidden"
      >
        {formError ?? ""}
      </p>

      <Button type="submit" disabled={pending} className="w-full">
        {pending ? "Entrando…" : "Entrar"}
      </Button>

      <p className="text-center text-sm text-gray-900">
        ¿No tienes cuenta?{" "}
        <Link href="/registro" className="font-medium text-gray-1000 underline-offset-4 hover:underline">
          Regístrate
        </Link>
      </p>
    </form>
  );
}
