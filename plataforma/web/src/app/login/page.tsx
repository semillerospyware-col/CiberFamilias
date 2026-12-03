import type { Metadata } from "next";
import { Suspense } from "react";
import { sanitizeNextPath } from "@/server/services/auth";
import { AuthShell } from "@/components/auth/auth-shell";
import { LoginForm } from "@/components/auth/login-form";
import { Skeleton } from "@/components/ui/skeleton";

export const metadata: Metadata = {
  title: "Entrar",
  description: "Inicia sesión en CiberFamilias.",
};

type SearchParams = Promise<Record<string, string | string[] | undefined>>;

const demoUsers = [
  { role: "Docente", email: "docente@ciberfamilias.local", password: "Docente123!" },
  { role: "Estudiante", email: "estudiante@ciberfamilias.local", password: "Estudiante123!" },
  { role: "Padre", email: "padre@ciberfamilias.local", password: "Padre123!" },
];

export default function LoginPage({ searchParams }: { searchParams: SearchParams }) {
  return (
    <AuthShell title="Entrar a CiberFamilias" description="Continúa donde lo dejaste." aside={<DemoUsers />}>
      <Suspense fallback={<FormSkeleton />}>
        <LoginFormWithNext searchParams={searchParams} />
      </Suspense>
    </AuthShell>
  );
}

async function LoginFormWithNext({ searchParams }: { searchParams: SearchParams }) {
  const params = await searchParams;
  // Solo rutas internas (evita redirecciones abiertas); la acción vuelve a validarlo.
  return <LoginForm next={sanitizeNextPath(params.next)} />;
}

function FormSkeleton() {
  return (
    <div className="flex flex-col gap-5" aria-hidden="true">
      <Skeleton className="h-16 w-full" />
      <Skeleton className="h-16 w-full" />
      <Skeleton className="h-10 w-full" />
    </div>
  );
}

function DemoUsers() {
  return (
    <details
      open
      className="group rounded-xl border border-dashed border-gray-400 px-4 py-3 text-[13px] text-gray-900"
    >
      <summary className="cursor-pointer list-none font-medium text-gray-1000 [&::-webkit-details-marker]:hidden">
        <span className="mr-1 inline-block transition-transform group-open:rotate-90" aria-hidden="true">
          ›
        </span>
        Usuarios de demostración
      </summary>
      <ul className="mt-3 flex flex-col gap-2 font-mono text-xs">
        {demoUsers.map((u) => (
          <li
            key={u.email}
            className="flex flex-col gap-0.5 rounded-md border border-gray-400 bg-gray-100 px-3 py-2"
          >
            <span className="font-sans text-[11px] tracking-wide text-gray-900 uppercase">{u.role}</span>
            <span className="break-all text-gray-1000">{u.email}</span>
            <span>{u.password}</span>
          </li>
        ))}
      </ul>
    </details>
  );
}
