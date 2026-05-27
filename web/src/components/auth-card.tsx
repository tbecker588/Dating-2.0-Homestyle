"use client";

import { useEffect, useRef, useState, type FormEvent } from "react";

type AuthCardProps = {
  title: string;
  description: string;
  submitLabel: string;
  onSubmit: (email: string, password: string) => Promise<string | null>;
};

export function AuthCard({ title, description, submitLabel, onSubmit }: AuthCardProps) {
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [feedback, setFeedback] = useState("");
  const [isError, setIsError] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const emailInputRef = useRef<HTMLInputElement | null>(null);

  useEffect(() => {
    function focusEmailField() {
      const input = emailInputRef.current;
      if (!input) {
        return;
      }

      try {
        input.scrollIntoView({ block: "center", behavior: "auto" });
        input.focus();
      } catch {
        // Fokus darf die Login-Seite nie crashen.
      }
    }

    focusEmailField();

    const frame = requestAnimationFrame(focusEmailField);
    const timeout = window.setTimeout(focusEmailField, 180);

    return () => {
      cancelAnimationFrame(frame);
      window.clearTimeout(timeout);
    };
  }, []);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setIsSubmitting(true);
    setFeedback("");

    const result = await onSubmit(email, password);

    if (result) {
      setIsError(true);
      setFeedback(result);
    } else {
      setIsError(false);
      setFeedback("Erfolgreich. Der nächste Schritt ist jetzt Profil und Matching im Browser.");
    }

    setIsSubmitting(false);
  }

  return (
    <form className="auth-card" id="auth-entry" onSubmit={handleSubmit}>
      <div className="auth-header">
        <h2>{title}</h2>
        <p>{description}</p>
      </div>

      <label className="field">
        <span>E-Mail</span>
        <input
          autoComplete="email"
          autoFocus
          name="email"
          ref={emailInputRef}
          type="email"
          value={email}
          onChange={(event) => setEmail(event.target.value)}
          placeholder="du@tobede.com"
          required
        />
      </label>

      <label className="field">
        <span>Passwort</span>
        <input
          autoComplete="current-password"
          name="password"
          type="password"
          value={password}
          onChange={(event) => setPassword(event.target.value)}
          placeholder="Mindestens 8 Zeichen"
          required
        />
      </label>

      <div className="auth-benefits">
        <span>Direkt dieselben Matches wie in der iPhone-App</span>
        <span>Verifizierung, Token und Chats auf derselben Infrastruktur</span>
        <span>Kein zweites Konto noetig</span>
      </div>

      <button className="primary-button" disabled={isSubmitting} type="submit">
        {isSubmitting ? "Wird gesendet..." : submitLabel}
      </button>

      {feedback ? <p className={isError ? "feedback error" : "feedback success"}>{feedback}</p> : null}
    </form>
  );
}