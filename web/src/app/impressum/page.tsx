import Link from "next/link";
import { SiteShell } from "@/components/site-shell";

export default function ImpressumPage() {
  return (
    <SiteShell
      eyebrow="Impressum"
      title="Impressum für Dating 2.0 HomeStyle"
      description="Pflichtangaben für den Anbieter von app.tobede.com nach § 5 DDG."
      badge="Rechtliche Angaben"
    >
      <section className="legal-page">
        <article className="legal-card">
          <p className="section-kicker rose">Anbieter</p>
          <h2>Angaben gemäß § 5 DDG</h2>
          <div className="legal-stack">
            <strong>Thomas Becker, Tom&apos;s Software 2.0</strong>
            <span>Uhlandstr. 12</span>
            <span>72636 Frickenhausen</span>
            <span>Deutschland</span>
          </div>
        </article>

        <article className="legal-card">
          <p className="section-kicker sky">Kontakt</p>
          <h3>Kontaktaufnahme</h3>
          <div className="legal-stack">
            <span>E-Mail: tbecker5881@gmail.com</span>
            <span className="legal-muted">Telefon: keine öffentliche Telefonnummer angegeben</span>
          </div>
        </article>

        <article className="legal-card">
          <p className="section-kicker rose">Unternehmensangaben</p>
          <h3>Kleingewerbe</h3>
          <div className="legal-stack">
            <span>Unternehmensform: Kleingewerbe / Einzelunternehmen</span>
            <span>Handelsregister: kein Eintrag angegeben</span>
            <span>USt-IdNr.: keine angegeben</span>
          </div>
        </article>

        <article className="legal-card">
          <p className="section-kicker sky">Inhaltlich verantwortlich</p>
          <h3>Verantwortlich für die Inhalte</h3>
          <div className="legal-stack">
            <span>Thomas Becker</span>
            <span>Uhlandstr. 12</span>
            <span>72636 Frickenhausen</span>
          </div>
        </article>

        <article className="legal-card">
          <p className="section-kicker rose">Hinweis</p>
          <h3>Ergänzende rechtliche Hinweise</h3>
          <p>
            Diese Seite stellt die Anbieterkennzeichnung für Dating 2.0 HomeStyle und app.tobede.com bereit.
            Die Hinweise zur Verarbeitung freiwillig angegebener und freigegebener personenbezogener Daten findest du zusätzlich
            im Datenschutzfenster innerhalb der App.
          </p>
          <div className="legal-actions">
            <Link className="primary-button" href="/app">Zur App</Link>
            <Link className="secondary-button" href="/login">Zum Login</Link>
          </div>
        </article>
      </section>
    </SiteShell>
  );
}
