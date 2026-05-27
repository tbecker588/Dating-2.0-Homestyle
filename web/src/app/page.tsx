"use client";

import { useEffect } from "react";
import Image from "next/image";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { SiteShell } from "@/components/site-shell";
import { pb } from "@/lib/pocketbase";

export default function HomePage() {
  const router = useRouter();

  useEffect(() => {
    if (pb.authStore.isValid) {
      router.replace("/app");
    }
  }, [router]);

  return (
    <SiteShell
      eyebrow="Dating 2.0 Web"
      title="Finde echte Begegnungen statt leerer Standardseiten"
      description="Dating 2.0 HomeStyle im Browser: mit Suche, Profil, Chats, Verifizierung und demselben Account wie in der iPhone-App."
      badge="app.tobede.com"
    >
      <section className="marketing-promo-grid">
        <article className="poster-promo-card">
          <div>
            <p className="section-kicker rose">Kampagne</p>
            <h3>Das Werbeplakat ist jetzt Teil der Website</h3>
            <p>
              Die öffentliche Web-Präsenz trägt jetzt dieselbe Bildsprache wie die Marke: App-Badge, Poster-Motiv und klare Botschaften
              für Vertrauen, Style und echte Verbindungen.
            </p>
          </div>
          <Image alt="Dating 2.0 HomeStyle Werbeplakat" className="poster-promo-image" height={720} src="/brand/dating-poster.svg" width={720} />
        </article>

        <article className="logo-repeat-card">
          <p className="section-kicker sky">Branding</p>
          <h3>Wiedererkennbar auf einen Blick</h3>
          <p>Das App-Bild taucht auf der Website jetzt mehrfach auf, statt nur als technischer Platzhalter oder Textmarke.</p>
          <div className="logo-repeat-grid">
            <Image alt="Dating 2.0 HomeStyle Logo" height={96} src="/brand/dating-badge.svg" width={96} />
            <Image alt="Dating 2.0 HomeStyle Logo" height={96} src="/brand/dating-badge.svg" width={96} />
            <Image alt="Dating 2.0 HomeStyle Logo" height={96} src="/brand/dating-badge.svg" width={96} />
          </div>
        </article>
      </section>

      <div className="grid-cards">
        <article className="info-card accent-red">
          <h3>Dating statt Demo</h3>
          <p>
            Die Startseite macht jetzt klar, dass es um Matches, Profile, Vertrauen und echte Kontakte geht.
          </p>
        </article>

        <article className="info-card accent-blue">
          <h3>Gleiche Basis wie auf dem iPhone</h3>
          <p>
            Web und iPhone greifen auf dieselbe Nutzerbasis und denselben PocketBase-Server zu. Du brauchst keinen zweiten Account.
          </p>
        </article>
      </div>

      <div className="next-step-box">
        <h3>Direkt loslegen</h3>
        <p>Einloggen, Profil vervollständigen und direkt in Suche, Chat und Freigaben springen.</p>
        <div className="hero-links">
          <Link href="/app">Zur Dating-App</Link>
          <Link href="/login">Zum Login</Link>
          <Link href="/register">Zur Registrierung</Link>
        </div>
      </div>
    </SiteShell>
  );
}