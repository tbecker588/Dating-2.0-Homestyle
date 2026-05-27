import Image from "next/image";
import Link from "next/link";
import type { ReactNode } from "react";
import { PublicVisitorPanel } from "@/components/public-visitor-panel";

type SiteShellProps = {
  eyebrow: string;
  title: string;
  description: string;
  badge?: string;
  children: ReactNode;
};

export function SiteShell({ eyebrow, title, description, badge = "Dating 2.0 Web", children }: SiteShellProps) {
  return (
    <main className="shell">
      <section className="hero-panel">
        <div className="hero-copy">
          <div className="hero-brand-inline">
            <Image alt="Dating 2.0 HomeStyle Logo" className="hero-brand-inline-badge" height={72} src="/brand/dating-badge.svg" width={72} />
            <div className="hero-brand-inline-copy">
              <strong>Dating 2.0 HomeStyle</strong>
              <span>Liebe. Neu gedacht.</span>
            </div>
          </div>

          <p className="eyebrow">{eyebrow}</p>
          <h1>{title}</h1>
          <p className="hero-description">{description}</p>
          <div className="hero-stat-row">
            <span>Echte Dating-Flows statt generischem Backend</span>
            <span>Suche, Verifizierung, Chats und Token auf einer Basis</span>
            <span>Browser und iPhone mit demselben Produktkern</span>
          </div>
          <div className="hero-links">
            <Link href="/login#auth-entry">Login</Link>
            <Link href="/register#auth-entry">Registrieren</Link>
          </div>
        </div>

        <div className="hero-note">
          <span>{badge}</span>
          <strong>Dating mit klarer Orientierung</strong>
          <p>
            Nicht alles auf einer Seite, sondern eine Dating-Oberfläche mit klaren Bereichen für Suche, Profil, Chat und Freigaben.
          </p>

          <div className="hero-brand-cluster">
            <Image alt="Dating 2.0 HomeStyle Brand-Badge" className="hero-brand-badge" height={116} src="/brand/dating-badge.svg" width={116} />
            <div className="hero-brand-chip">
              <strong>app.tobede.com</strong>
              <span>Web live, iOS folgt</span>
            </div>
          </div>

          <div className="hero-poster-frame">
            <Image alt="Dating 2.0 HomeStyle Werbeplakat" className="hero-poster" height={720} src="/brand/dating-poster.svg" width={720} />
          </div>

          <PublicVisitorPanel />
        </div>
      </section>

      <section className="content-panel">{children}</section>

      <section className="site-legal-bar" aria-label="Rechtliche Informationen">
        <div className="site-legal-links">
          <Link href="/impressum">Impressum</Link>
          <Link href="/login#auth-entry">Login</Link>
        </div>
      </section>
    </main>
  );
}