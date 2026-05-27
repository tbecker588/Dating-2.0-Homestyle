"use client";

import { useEffect } from "react";
import Image from "next/image";
import { useRouter } from "next/navigation";
import Link from "next/link";
import { AuthCard } from "@/components/auth-card";
import { SiteShell } from "@/components/site-shell";
import { loginWithPocketBaseUser, normalizeAuthEmail, pb, pocketBaseErrorMessage } from "@/lib/pocketbase";

export default function LoginPage() {
  const router = useRouter();

  useEffect(() => {
    if (pb.authStore.isValid) {
      router.replace("/app");
    }
  }, [router]);

  async function handleLogin(email: string, password: string): Promise<string | null> {
    const normalizedEmail = normalizeAuthEmail(email);
    const normalizedPassword = password.trim();

    if (!normalizedEmail || !normalizedPassword) {
      return "Bitte E-Mail und Passwort eingeben.";
    }

    if (normalizedPassword.length < 8) {
      return "Passwort muss mindestens 8 Stellen haben.";
    }

    try {
      pb.authStore.clear();
      await loginWithPocketBaseUser(normalizedEmail, normalizedPassword);
      router.replace("/app");
      return null;
    } catch (error) {
      return pocketBaseErrorMessage(error, "Login fehlgeschlagen.");
    }
  }

  return (
    <SiteShell
      eyebrow="Willkommen zurück"
      title="Melde Dich bei Dating 2.0 an"
      description="Dein bestehender Account bringt Dich direkt zurück in Suche, Chats, Profil und Freigaben."
      badge="Login"
    >
      <section className="auth-spotlight-card">
        <Image alt="Dating 2.0 HomeStyle Logo" className="auth-spotlight-badge" height={110} src="/brand/dating-badge.svg" width={110} />
        <div>
          <p className="section-kicker rose">Wiedererkennung</p>
          <h3>Dasselbe Produkt. Dieselbe Marke.</h3>
          <p>Login und Matching laufen jetzt nicht nur funktional, sondern auch visuell in derselben Dating-2.0-Linie.</p>
        </div>
      </section>

      <AuthCard
        title="Einloggen"
        description="Mit denselben Zugangsdaten wie in der iPhone-App. Danach landest Du direkt in der Dating-Oberfläche."
        submitLabel="Einloggen"
        onSubmit={handleLogin}
      />

      <p className="inline-note">
        Passwort vergessen? <Link href="/passwort-zuruecksetzen#auth-entry">Jetzt zuruecksetzen</Link>
      </p>

      <p className="inline-note">
        Noch kein Account? <Link href="/register#auth-entry">Jetzt registrieren</Link>
      </p>
    </SiteShell>
  );
}