"use client";

import { useEffect } from "react";
import Image from "next/image";
import { useRouter } from "next/navigation";
import Link from "next/link";
import { RegisterOnboardingForm, type RegisterOnboardingSubmitPayload } from "@/components/register-onboarding-form";
import { SiteShell } from "@/components/site-shell";
import { fetchOwnDatingProfile, saveOwnDatingProfile, uploadPublicProfileImages } from "@/lib/dating-profile";
import { loginWithPocketBaseUser, normalizeAuthEmail, pb, pocketBaseErrorMessage, requestPocketBaseVerification } from "@/lib/pocketbase";
import { hasAnyVerificationFiles, hasCompleteVerificationFiles, submitVerification, validateVerificationFiles } from "@/lib/verification";

function isDuplicateEmailCreateError(error: unknown): boolean {
  if (typeof error !== "object" || error === null || !("response" in error)) {
    return false;
  }

  const response = (error as { response?: { data?: { email?: { code?: unknown } } } }).response;
  return String(response?.data?.email?.code ?? "") === "validation_not_unique";
}

export default function RegisterPage() {
  const router = useRouter();

  useEffect(() => {
    if (pb.authStore.isValid) {
      router.replace("/app");
    }
  }, [router]);

  async function handleRegister(payload: RegisterOnboardingSubmitPayload): Promise<string | null> {
    const { email, password, passwordConfirm, values, profileImageFiles, verificationFiles } = payload;
    const normalizedEmail = normalizeAuthEmail(email);

    if (password !== passwordConfirm) {
      return "Passwort und Passwort-Bestätigung stimmen nicht überein.";
    }

    if (hasAnyVerificationFiles(verificationFiles) && !hasCompleteVerificationFiles(verificationFiles)) {
      return "Für die Sofort-Verifizierung müssen alle vier Bilder ausgewählt werden oder keines.";
    }

    const verificationValidationMessage = validateVerificationFiles(verificationFiles);
    if (verificationValidationMessage) {
      return verificationValidationMessage;
    }

    if (Object.values(profileImageFiles).some((file) => !file)) {
      return "Für die Registrierung sind alle drei Profilbilder Pflicht.";
    }

    try {
      const postRegistrationWarnings: string[] = [];
      pb.authStore.clear();
      let createdUser = false;

      try {
        await pb.collection("users").create({
          email: normalizedEmail,
          password,
          passwordConfirm,
        });
        createdUser = true;
      } catch (error) {
        if (!isDuplicateEmailCreateError(error)) {
          throw error;
        }

        return "Diese E-Mail ist bereits registriert. Bitte melde Dich an oder nutze Passwort vergessen.";
      }

      if (!pb.authStore.isValid) {
        await loginWithPocketBaseUser(normalizedEmail, password);
      }

      try {
        await requestPocketBaseVerification(normalizedEmail);
        postRegistrationWarnings.push("Bitte bestaetige jetzt Deine E-Mail-Adresse ueber den Link in Deinem Postfach. In der App kannst Du die Mail spaeter erneut anfordern.");
      } catch {
        if (createdUser) {
          postRegistrationWarnings.push("Dein Konto ist erstellt. Die Bestaetigungs-Mail konnte gerade nicht gesendet werden. In der App kannst Du sie erneut anfordern.");
        }
      }

      const authUserId = String(pb.authStore.record?.id ?? "");
      const existingProfile = authUserId ? await fetchOwnDatingProfile(authUserId) : null;
      let createdProfile;

      try {
        createdProfile = await saveOwnDatingProfile(existingProfile, {
          ...values,
          privateEmail: values.privateEmail.trim() || normalizedEmail,
        });
      } catch (error) {
        if (!authUserId) {
          throw error;
        }

        createdProfile = await fetchOwnDatingProfile(authUserId);
        if (!createdProfile) {
          throw error;
        }
      }

      try {
        await uploadPublicProfileImages(createdProfile, profileImageFiles);
      } catch {
        postRegistrationWarnings.push("Deine Profilbilder werden in der App erneut synchronisiert.");
      }

      if (hasCompleteVerificationFiles(verificationFiles)) {
        try {
          await submitVerification(createdProfile, verificationFiles);
        } catch {
          postRegistrationWarnings.push("Die Verifizierung konntest du noch nicht abschliessen. Bitte lade die Nachweise in der App erneut hoch.");
        }
      }

      if (postRegistrationWarnings.length > 0) {
        window.sessionStorage.setItem("postRegisterNotice", postRegistrationWarnings.join(" "));
      }

      router.replace("/app");
      return null;
    } catch (error) {
      return pocketBaseErrorMessage(error, "Registrierung fehlgeschlagen.");
    }
  }

  return (
    <SiteShell
      eyebrow="Neues Profil"
      title="Erstelle Dein Dating-Profil im Browser"
      description="Registrierung, Profil, Bild und auf Wunsch Verifizierung in einem saubereren Ablauf statt auf einer beliebigen Sammelseite."
      badge="Registrierung"
    >
      <section className="auth-spotlight-card auth-spotlight-card-poster">
        <div>
          <p className="section-kicker sky">Launch</p>
          <h3>Web-Auftritt mit Kampagnenmotiv</h3>
          <p>Das Registrierungs-Onboarding zeigt jetzt das Launch-Plakat und das App-Badge direkt auf der Seite statt nur nüchternen Formfeldern.</p>
        </div>
        <Image alt="Dating 2.0 HomeStyle Werbeplakat" className="auth-spotlight-poster" height={720} src="/brand/dating-poster.svg" width={720} />
      </section>

      <RegisterOnboardingForm onSubmit={handleRegister} />

      <p className="inline-note">
        Bereits registriert? <Link href="/login#auth-entry">Zum Login</Link>
      </p>
    </SiteShell>
  );
}