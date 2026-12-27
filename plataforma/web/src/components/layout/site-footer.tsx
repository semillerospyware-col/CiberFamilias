import Link from "next/link";
import { Container } from "@/components/ui/container";
import { ShieldLogo } from "./shield-logo";

const linkClasses = "text-[13px] text-gray-900 transition-colors duration-150 hover:text-gray-1000";

export function SiteFooter() {
  return (
    <footer className="border-t border-gray-400 py-4 lg:h-(--footer-h) lg:py-0">
      <Container className="flex h-full flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div className="flex items-center gap-2 text-[13px] text-gray-900">
          <ShieldLogo className="size-4 text-gray-1000" />
          <span>CiberFamilias · Semillero Spyware</span>
        </div>
        <nav aria-label="Pie de página" className="flex flex-wrap gap-x-6 gap-y-2">
          <Link href="/cursos" className={linkClasses}>
            Cursos
          </Link>
          <Link href="/mi-progreso" className={linkClasses}>
            Mi progreso
          </Link>
          <Link href="/creadores" className={linkClasses}>
            Creadores
          </Link>
          <Link href="/registro" className={linkClasses}>
            Crear cuenta
          </Link>
        </nav>
      </Container>
    </footer>
  );
}
