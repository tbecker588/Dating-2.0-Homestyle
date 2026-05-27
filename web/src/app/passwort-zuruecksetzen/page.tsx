"use client";

import Link from "next/link";
import { useRef, useState, type FormEvent } from "react";
import { SiteShell } from "@/components/site-shell";
import { normalizeAuthEmail, pocketBaseErrorMessage, requestPocketBasePasswordReset } from "@/lib/pocketbase";

export default function PasswordResetRequestPage() {
  const emailInputRef = useRef<HTMLInputElement | null>(null);
  const [email, setEmail] = useState("");
  const [feedback, setFeedback] = useState("");
  const [isError, setIsError] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const normalizedEmail = normalizeAuthEmail(email);

    if (!normalizedEmail) {
      setIsError(true);
      setFeedback("Bitte gib Deine E-Mail-Adresse ein.");
      emailInputRef.current?.focus();
      return;
    }

    setIsSubmitting(true);
    setFeedback("");

    try {
      await requestPocketBasePasswordReset(normalizedEmail);
      setIsError(false);
      setFeedback("Wenn die E-Mail-Adresse bei ToBeDe existiert, haben wir Dir soeben eine Mail zum Zuruecksetzen geschickt.");
    } catch (error) {
      setIsError(true);
      setFeedback(pocketBaseErrorMessage(error, "Das Zuruecksetzen konnte gerade nicht angefordert werden."));
    } finally {
      setIsSubmitting(false);
    }
  }

  return (
    <SiteShell
      eyebrow="Zugang wiederherstellen"
      title="Setze Dein Passwort zurueck"
      description="Fordere eine E-Mail an, mit der Du fuer Deinen bestehenden ToBeDe-Account ein neues Passwort vergeben kannst."
      badge="Passwort-Reset"
    >
      <form className="auth-card" id="auth-entry" onSubmit={handleSubmit}>
        <div className="auth-header">
          <h2>Reset anfordern</h2>
          <p>Gib die E-Mail-Adresse Deines bestehenden users-Accounts ein. Wir schicken Dir einen sicheren Link zum Festlegen eines neuen Passworts.</p>
        </div>

        <label className="field">
          <span>E-Mail</span>
          <input
            autoComplete="email"
            autoFocus
            name="email"
            placeholder="du@tobede.com"
            ref={emailInputRef}
            required
            type="email"
            value={email}
            onChange={(event) => setEmail(event.target.value)}
          />
        </label>

        <button className="primary-button" disabled={isSubmitting} type="submit">
          {isSubmitting ? "Wird gesendet..." : "Reset-Mail senden"}
        </button>

        {feedback ? <p className={isError ? "feedback error" : "feedback success"}>{feedback}</p> : null}
      </form>

      <p className="inline-note">
        Zurueck zum <Link href="/login#auth-entry">Login</Link>
      </p>
    </SiteShell>
  );
}