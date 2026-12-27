import type { Metadata } from "next";
import { connection } from "next/server";
import { Suspense } from "react";
import type { Profile } from "@/domain/types";
import { requireUser } from "@/server/services/auth";
import { PageHeader } from "@/components/page-header";
import { ProfileForm } from "@/components/profile/profile-form";
import { ListSkeleton, PageHeaderSkeleton } from "@/components/skeletons";
import { Container } from "@/components/ui/container";
import { LoadingRegion } from "@/components/ui/skeleton";
import { isStaff, roleLabel } from "@/lib/utils";

export const metadata: Metadata = { title: "Mi perfil" };

export default function ProfilePage() {
  return (
    <Container className="py-5">
      <Suspense fallback={<ProfileSkeleton />}>
        <ProfileView />
      </Suspense>
    </Container>
  );
}

function ProfileSkeleton() {
  return (
    <LoadingRegion label="Cargando tu perfil…">
      <div className="flex flex-col gap-4">
        <PageHeaderSkeleton />
        <ListSkeleton rows={4} />
      </div>
    </LoadingRegion>
  );
}

async function ProfileView() {
  await connection();
  const user = await requireUser();

  return (
    <div className="flex flex-col gap-4">
      <PageHeader
        eyebrow={roleLabel[user.role]}
        title="Mi perfil"
        description={
          isStaff(user.role)
            ? "Mantén al día tu nombre, tu cargo y tu especialidad."
            : "Mantén al día tus datos personales."
        }
      />
      <div className="grid items-start gap-4 lg:grid-cols-[18rem_minmax(0,1fr)]">
        <ProfileSummary user={user} />
        <ProfileForm profile={user} />
      </div>
    </div>
  );
}

function initials(fullName: string): string {
  const words = fullName.trim().split(/\s+/);
  const letters = words.length > 1 ? [words[0], words[words.length - 1]] : [words[0]];
  return letters.map((word) => [...(word ?? "")][0] ?? "").join("").toLocaleUpperCase("es");
}

function ProfileSummary({ user }: { user: Profile }) {
  const details = isStaff(user.role)
    ? [
        { label: "Cargo", value: user.position },
        { label: "Especialidad", value: user.specialty },
      ]
    : user.role === "student"
      ? [
          { label: "Grado", value: user.grade ? `${user.grade}.°` : null },
          { label: "Quiere ser", value: user.futureGoal },
        ]
      : [];

  return (
    <section aria-label="Resumen del perfil" className="flex flex-col gap-4 rounded-xl border border-gray-400 p-4 sm:p-5">
      <div className="flex min-w-0 items-center gap-3">
        <span
          aria-hidden="true"
          className="flex size-12 shrink-0 items-center justify-center rounded-full border border-gray-400 bg-gray-200 font-medium"
        >
          {initials(user.fullName)}
        </span>
        <div className="min-w-0">
          <p className="font-semibold tracking-[-0.01em] wrap-break-word">{user.fullName}</p>
          <p className="text-[13px] text-gray-900">{roleLabel[user.role]}</p>
        </div>
      </div>
      {details.length > 0 ? (
        <dl className="grid gap-3 border-t border-gray-400 pt-4 text-sm">
          {details.map((detail) => (
            <div key={detail.label}>
              <dt className="text-[13px] text-gray-900">{detail.label}</dt>
              <dd className="font-medium wrap-break-word">{detail.value ?? "Sin completar"}</dd>
            </div>
          ))}
        </dl>
      ) : null}
    </section>
  );
}
