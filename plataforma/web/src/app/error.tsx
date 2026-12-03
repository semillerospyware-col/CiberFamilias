"use client";

import { useEffect } from "react";
import { RotateCcw } from "lucide-react";
import { Button, ButtonLink } from "@/components/ui/button";
import { Container } from "@/components/ui/container";
import { GuideFrame } from "@/components/ui/grid-background";

export default function ErrorPage({ error, retry }: { error: unknown; retry: () => void }) {
  useEffect(() => {
    console.error(error);
  }, [error]);

  const digest =
    error instanceof Error && "digest" in error && typeof error.digest === "string" ? error.digest : null;

  return (
    <Container className="py-24">
      <GuideFrame className="mx-auto flex max-w-xl flex-col items-center gap-4 px-6 py-16 text-center">
        <p className="font-mono text-sm text-error">Error</p>
        <h1 className="text-heading">Algo salió mal</h1>
        <p className="text-gray-900">No pudimos cargar esta sección. Intenta de nuevo en unos segundos.</p>
        {digest ? <p className="font-mono text-xs text-gray-900">Código: {digest}</p> : null}
        <div className="mt-2 flex flex-wrap justify-center gap-3">
          <Button onClick={() => retry()}>
            <RotateCcw aria-hidden="true" />
            Reintentar
          </Button>
          <ButtonLink href="/" variant="secondary">
            Ir al inicio
          </ButtonLink>
        </div>
      </GuideFrame>
    </Container>
  );
}
