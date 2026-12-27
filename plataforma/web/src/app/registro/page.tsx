import type { Metadata } from "next";
import { AuthShell } from "@/components/auth/auth-shell";
import { RegisterForm } from "@/components/auth/register-form";

export const metadata: Metadata = {
  title: "Crear cuenta",
  description: "Crea tu cuenta gratis en CiberFamilias como estudiante o como padre o cuidador.",
};

export default function RegisterPage() {
  return (
    <AuthShell title="Crea tu cuenta" description="Gratis. Elige tu ruta y empieza tu primera lección." wide>
      <RegisterForm />
    </AuthShell>
  );
}
