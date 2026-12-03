import type { ReactNode } from "react";
import { ShieldLogo } from "@/components/layout/shield-logo";
import { GridBackground, GuideFrame } from "@/components/ui/grid-background";

/** Marco común de /login y /registro. */
export function AuthShell({
  title,
  description,
  children,
  aside,
}: {
  title: string;
  description: string;
  children: ReactNode;
  aside?: ReactNode;
}) {
  return (
    <div className="relative overflow-hidden">
      <GridBackground />
      <div className="relative mx-auto flex w-full max-w-[440px] flex-col gap-6 px-6 py-16 md:py-24">
        <GuideFrame className="bg-background p-6 sm:p-8">
          <div className="mb-8 flex flex-col items-center gap-3 text-center">
            <ShieldLogo className="size-8" />
            <h1 className="text-2xl font-semibold tracking-[-0.03em]">{title}</h1>
            <p className="text-sm text-gray-900">{description}</p>
          </div>
          {children}
        </GuideFrame>
        {aside}
      </div>
    </div>
  );
}
