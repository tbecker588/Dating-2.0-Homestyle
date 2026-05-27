"use client";

import Link from "next/link";
import { use, useState, type FormEvent } from "react";
import { SiteShell } from "@/components/site-shell";
import { confirmPocketBasePasswordReset, pocketBaseErrorMessage } from "@/lib/pocketbase";

type PasswordResetConfirmPageProps = {
  params: Promise<{
    token: string;
  }>;
};

export default function PasswordResetConfirmPage({ params }: PasswordResetConfirmPageProps) {
  const { token } = use(params);

  return <PasswordResetConfirmForm token={token} />;
}

function PasswordResetConfirmForm({ token }: { token: string }) {
  const [password, setPassword] = useState("");
  const [passwordConfirm, setPasswordConfirm] = useState("");
  const [feedback, setFeedback] = useState("");
  const [isError, setIsError] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [isSuccess, setIsSuccess] = useState(false);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    if (password.trim().length < 8) {
      setIsError(true);
      setFeedback("Das neue Passwort muss mindestens 8 Stellen haben.");
      return;
    }

    if (password !== passwordConfirm) {
      setIsError(true);
      setFeedback("Die beiden Passwortfelder muessen exakt gleich sein.");
      return;
    }

    setIsSubmitting(true);
    setFeedback("");

    try {
      await confirmPocketBasePasswordReset(token, password.trim(), passwordConfirm.trim());
      setIsSuccess(true);
      setIsError(false);
      setFeedback("Dein Passwort wurde erfolgreich gesetzt. Du kannst Dich jetzt mit dem neuen Passwort anmelden.");
    } catch (error) {
      setIsSuccess(false);
      setIsError(true);
      setFeedback(pocketBaseErrorMessage(error, "Das neue Passwort konnte nicht gesetzt werden."));
    } finally {
      setIsSubmitting(false);
    }
  }

  return (
    <SiteShell
      eyebrow="Neues Passwort"
      title="Vergib jetzt ein neues Passwort"
      description="Dieser Link stammt aus Deiner Reset-Mail. Lege hier direkt ein neues Passwort fuer Deinen ToBeDe-Account fest."
      badge="Passwort bestaetigen"
    >
      <form className="auth-card" id="auth-entry" onSubmit={handleSubmit}>
        <div className="auth-header">
          <h2>Neues Passwort setzen</h2>
          <p>Nach dem Speichern kannst Du Dich sofort wieder normal im Web und in der iPhone-App anmelden.</p>
        </div>

        <label className="field">
          <span>Neues Passwort</span>
          <input
            autoComplete="new-password"
            name="password"
            placeholder="Mindestens 8 Zeichen"
            required
            type="password"
            value={password}
            onChange={(event) => setPassword(event.target.value)}
          />
        </label>

        <label className="field">
          <span>Passwort wiederholen</span>
          <input
            autoComplete="new-password"
            name="passwordConfirm"
            placeholder="Mindestens 8 Zeichen"
            required
            type="password"
            value={passwordConfirm}
            onChange={(event) => setPasswordConfirm(event.target.value)}
          />
        </label>

        <button className="primary-button" disabled={isSubmitting || isSuccess} type="submit">
          {isSubmitting ? "Wird gespeichert..." : isSuccess ? "Passwort gespeichert" : "Neues Passwort speichern"}
        </button>

        {feedback ? <p className={isError ? "feedback error" : "feedback success"}>{feedback}</p> : null}
      </form>

      <p className="inline-note">
        Zurueck zum <Link href="/login#auth-entry">Login</Link>
      </p>
    </SiteShell>
  );
}