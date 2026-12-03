import { ButtonLink } from "@/components/ui/button";
import { GuideFrame } from "@/components/ui/grid-background";

export default function CourseNotFound() {
  return (
    <GuideFrame className="mx-auto my-12 flex max-w-xl flex-col items-center gap-4 px-6 py-16 text-center">
      <p className="font-mono text-sm text-gray-900">404</p>
      <h1 className="text-subheading">No encontramos ese contenido</h1>
      <p className="text-gray-900">Puede que el curso o la lección ya no esté publicado.</p>
      <ButtonLink href="/cursos" variant="secondary">
        Ver todos los cursos
      </ButtonLink>
    </GuideFrame>
  );
}
