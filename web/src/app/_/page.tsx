"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { SiteShell } from "@/components/site-shell";

function parseHashRoute(hash: string): { kind: "password-reset" | "verification" | "unknown"; token: string } {
  const normalized = hash.replace(/^#/, "");
  const passwordResetMatch = normalized.match(/^\/auth\/confirm-password-reset\/([^/?#]+)/);
  if (passwordResetMatch) {
    return { kind: "password-reset", token: decodeURIComponent(passwordResetMatch[1] ?? "") };
  }

  const verificationMatch = normalized.match(/^\/auth\/confirm-verification\/([^/?#]+)/);
  if (verificationMatch) {
    return { kind: "verification", token: decodeURIComponent(verificationMatch[1] ?? "") };
  }

  return { kind: "unknown", token: "" };
}

export default function PocketBaseBridgePage() {
  const router = useRouter();
  const [message, setMessage] = useState("Wir verarbeiten gerade Deinen Link.");

  useEffect(() => {
    const { kind, token } = parseHashRoute(window.location.hash);

    if (!token) {
      setMessage("Der Link ist unvollstaendig oder unbekannt. Bitte fordere eine neue E-Mail an.");
      return;
    }

    if (kind === "password-reset") {
      router.replace(`/passwort-zuruecksetzen/${encodeURIComponent(token)}`);
      return;
    }

    if (kind === "verification") {
      window.location.replace(`/api/collections/users/confirm-verification/${encodeURIComponent(token)}`);
      return;
    }

    setMessage("Dieser PocketBase-Link wird im Web noch nicht unterstuetzt. Bitte fordere ihn erneut an.");
  }, [router]);

  return (
    <SiteShell
      eyebrow="Weiterleitung"
      title="Einen Moment bitte"
      description="Wir leiten Deinen PocketBase-Link in den passenden ToBeDe-Flow weiter."
      badge="Link-Bridge"
    >
      <section className="auth-card" id="auth-entry">
        <div className="auth-header">
          <h2>Link wird verarbeitet</h2>
          <p>{message}</p>
        </div>
      </section>

      <p className="inline-note">
        Falls nichts passiert, gehe zum <Link href="/login#auth-entry">Login</Link> oder fordere die Mail erneut an.
      </p>
    </SiteShell>
  );
}