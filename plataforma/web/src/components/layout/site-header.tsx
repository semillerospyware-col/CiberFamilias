import Link from "next/link";
import { connection } from "next/server";
import { Suspense } from "react";
import { LogOut, Menu, UserRound } from "lucide-react";
import { signOutAction } from "@/server/actions/auth";
import { ButtonLink, buttonClasses } from "@/components/ui/button";
import { Container } from "@/components/ui/container";
import { Skeleton } from "@/components/ui/skeleton";
import { ShieldLogo } from "./shield-logo";
import { getSessionUser } from "./session";
import { isStaff } from "@/lib/utils";

const navLinkClasses =
  "rounded-md px-3 py-2 text-sm font-medium text-gray-900 transition-colors duration-150 hover:text-gray-1000";

/** Navbar sticky translúcida con desenfoque (56 px). */
export function SiteHeader() {
  return (
    <header className="sticky top-0 z-40 h-(--header-h) border-b border-gray-400 bg-background/80 backdrop-blur-md supports-[backdrop-filter]:bg-background/70">
      <a
        href="#contenido"
        className="sr-only focus:not-sr-only focus:absolute focus:top-3 focus:left-3 focus:z-50 focus:rounded-md focus:bg-gray-1000 focus:px-3 focus:py-2 focus:text-sm focus:text-background"
      >
        Saltar al contenido
      </a>
      <Container className="flex h-full items-center gap-2">
        <Link
          href="/"
          className="mr-2 flex items-center gap-2 rounded-md text-[15px] font-semibold tracking-[-0.02em] text-gray-1000"
        >
          <ShieldLogo />
          <span>CiberFamilias</span>
        </Link>

        <nav aria-label="Principal" className="hidden items-center sm:flex">
          <Link href="/cursos" className={navLinkClasses}>
            Cursos
          </Link>
          <Link href="/mi-progreso" className={navLinkClasses}>
            Mi progreso
          </Link>
          <Link href="/creadores" className={navLinkClasses}>
            Creadores
          </Link>
          <Suspense fallback={null}>
            <StaffLink className={navLinkClasses} />
          </Suspense>
        </nav>

        <div className="ml-auto flex items-center gap-2">
          <Suspense fallback={<Skeleton className="h-8 w-20" />}>
            <AuthControls />
          </Suspense>

          {/* Menú móvil sin JS (details/summary) */}
          <details className="group relative sm:hidden">
            <summary
              aria-label="Abrir menú"
              className="flex size-8 cursor-pointer list-none items-center justify-center rounded-md border border-gray-400 text-gray-1000 hover:bg-gray-200 [&::-webkit-details-marker]:hidden"
            >
              <Menu className="size-4" aria-hidden="true" />
            </summary>
            <nav
              aria-label="Menú móvil"
              className="absolute right-0 mt-2 flex w-48 flex-col rounded-xl border border-gray-400 bg-background p-2 shadow-menu"
            >
              <Link href="/cursos" className={navLinkClasses}>
                Cursos
              </Link>
              <Link href="/mi-progreso" className={navLinkClasses}>
                Mi progreso
              </Link>
              <Link href="/creadores" className={navLinkClasses}>
                Creadores
              </Link>
              <Suspense fallback={null}>
                <StaffLink className={navLinkClasses} />
              </Suspense>
            </nav>
          </details>
        </div>
      </Container>
    </header>
  );
}

async function StaffLink({ className }: { className: string }) {
  await connection();
  const user = await getSessionUser();
  if (!user || !isStaff(user.role)) return null;
  return (
    <Link href="/docente" className={className}>
      Docente
    </Link>
  );
}

async function AuthControls() {
  // Sesión: siempre en tiempo de petición.
  await connection();
  const user = await getSessionUser();

  if (!user) {
    return (
      <>
        <Link href="/registro" className={`${navLinkClasses} hidden md:inline-flex`}>
          Crear cuenta
        </Link>
        <ButtonLink href="/login" size="sm">
          Entrar
        </ButtonLink>
      </>
    );
  }

  const firstName = user.fullName.split(" ")[0] ?? user.fullName;

  return (
    <form action={signOutAction} className="flex items-center gap-2">
      <Link
        href="/perfil"
        title="Mi perfil"
        className={buttonClasses("ghost", "sm", "max-w-44 max-md:w-8 max-md:px-0")}
      >
        <UserRound aria-hidden="true" />
        <span className="truncate max-md:sr-only">Hola, {firstName}</span>
        <span className="sr-only">: ver mi perfil</span>
      </Link>
      <button type="submit" className={buttonClasses("secondary", "sm")}>
        <LogOut aria-hidden="true" />
        Salir
      </button>
    </form>
  );
}
