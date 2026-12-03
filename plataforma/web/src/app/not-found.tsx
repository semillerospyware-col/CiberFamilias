import type { Metadata } from "next";
import { ButtonLink } from "@/components/ui/button";
import { Container } from "@/components/ui/container";
import { GuideFrame } from "@/components/ui/grid-background";

export const metadata: Metadata = { title: "Página no encontrada" };

export default function NotFound() {
  return (
    <Container className="py-24">
      <GuideFrame className="mx-auto flex max-w-xl flex-col items-center gap-4 px-6 py-16 text-center">
        <p className="font-mono text-sm text-gray-900">404</p>
        <h1 className="text-heading">Página no encontrada</h1>
        <p className="text-gray-900">La página que buscas no existe o fue movida.</p>
        <div className="mt-2 flex flex-wrap justify-center gap-3">
          <ButtonLink href="/">Ir al inicio</ButtonLink>
          <ButtonLink href="/cursos" variant="secondary">
            Ver cursos
          </ButtonLink>
        </div>
      </GuideFrame>
    </Container>
  );
}
