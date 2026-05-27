"use client";

import { useState, type ChangeEvent, type FormEvent } from "react";
import { submitVerification, userFacingVerificationErrorMessage, type VerificationFormFiles, validateVerificationFiles, verificationUploadAccept } from "@/lib/verification";
import type { DatingProfileSummary } from "@/lib/dating-profile";
import { NativeImage } from "@/components/native-image";

type VerificationPanelProps = {
  profile: DatingProfileSummary | null;
  authEmailVerified: boolean;
  onVerificationSubmitted: () => Promise<void>;
};

type VerificationSlot = keyof VerificationFormFiles;

const slotLabels: Record<VerificationSlot, { title: string; description: string }> = {
  front: {
    title: "Ausweis Vorderseite",
    description: "Gut lesbar, ohne abgeschnittene Ecken.",
  },
  back: {
    title: "Ausweis Rueckseite",
    description: "Bitte komplett und scharf aufnehmen.",
  },
  hologram: {
    title: "Ausweis mit sichtbarem Hologramm",
    description: "Leicht gekippt, damit das Sicherheitsmerkmal erkennbar ist.",
  },
  selfie: {
    title: "Selfie",
    description: "Direkt von vorne, gut beleuchtet und ohne Filter.",
  },
};

const emptyFiles: VerificationFormFiles = {
  front: null,
  back: null,
  hologram: null,
  selfie: null,
};

export function VerificationPanel({ profile, authEmailVerified, onVerificationSubmitted }: VerificationPanelProps) {
  const [files, setFiles] = useState<VerificationFormFiles>(emptyFiles);
  const [previewUrls, setPreviewUrls] = useState<Record<VerificationSlot, string>>({
    front: "",
    back: "",
    hologram: "",
    selfie: "",
  });
  const [feedback, setFeedback] = useState("");
  const [isError, setIsError] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);

  if (!profile) {
    return null;
  }

  const currentProfile = profile;

  const allFilesPresent = Boolean(files.front && files.back && files.hologram && files.selfie);

  function handleFileChange(slot: VerificationSlot, event: ChangeEvent<HTMLInputElement>) {
    const nextFile = event.target.files?.[0] ?? null;
    setFiles((current) => ({ ...current, [slot]: nextFile }));

    if (nextFile) {
      const validationMessage = validateVerificationFiles({
        ...files,
        [slot]: nextFile,
      });

      if (validationMessage) {
        setIsError(true);
        setFeedback(validationMessage);
        return;
      }
    }

    if (isError && feedback.includes("Sofort-Verifizierung")) {
      setFeedback("");
      setIsError(false);
    }

    setPreviewUrls((current) => {
      if (current[slot]) {
        URL.revokeObjectURL(current[slot]);
      }

      return {
        ...current,
        [slot]: nextFile ? URL.createObjectURL(nextFile) : "",
      };
    });
  }

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    const validationMessage = validateVerificationFiles(files);
    if (validationMessage) {
      setIsError(true);
      setFeedback(validationMessage);
      return;
    }

    setIsSubmitting(true);
    setFeedback("");

    try {
      await submitVerification(currentProfile, files);
      await onVerificationSubmitted();
      setIsError(false);
      setFeedback("Verifizierung hochgeladen. Dein Profil wurde serverseitig auf verified gesetzt.");
      setFiles(emptyFiles);
    } catch (error) {
      setIsError(true);
      setFeedback(userFacingVerificationErrorMessage(error));
    } finally {
      setIsSubmitting(false);
    }
  }

  return (
    <form className="dashboard-card detail-card verification-panel" onSubmit={handleSubmit}>
      <div className="section-heading">
        <div>
          <p className="section-kicker sky">Echtheit</p>
          <h2>Verifizierung</h2>
          <p>Hier kannst du die vier benoetigten Bilder direkt im Browser hochladen.</p>
        </div>

        <div className="section-header-pill sky">Status {currentProfile.verificationStatus}</div>
      </div>

      <div className="verification-status-box sky-surface">
        <strong>Aktueller Status: {currentProfile.verificationStatus}</strong>
        <p>Der Browser-Flow nutzt dieselben PocketBase-Felder wie die iPhone-App.</p>
      </div>

      {!authEmailVerified ? <p className="feedback info">Bitte bestätige zuerst Deine E-Mail-Adresse. Solange Dein Konto nicht bestätigt ist, bleibt auch die Verifizierungs-Einreichung gesperrt.</p> : null}

      <fieldset disabled={!authEmailVerified || isSubmitting}>
      <div className="verification-grid">
        {(Object.keys(slotLabels) as VerificationSlot[]).map((slot) => (
          <label className="verification-slot" key={slot}>
            <span className="verification-slot-marker" aria-hidden="true">{slot === "selfie" ? "◉" : "▣"}</span>
            <span className="verification-slot-title">{slotLabels[slot].title}</span>
            <span className="verification-slot-copy">{slotLabels[slot].description}</span>
            <input accept={verificationUploadAccept} onChange={(event) => handleFileChange(slot, event)} type="file" />
            {previewUrls[slot] ? <NativeImage alt={`${slotLabels[slot].title} Vorschau`} className="verification-preview" src={previewUrls[slot]} /> : null}
            <span className="verification-file-name">{files[slot]?.name ?? "Noch keine Datei gewaehlt"}</span>
          </label>
        ))}
      </div>

      <div className="verification-note rose-surface">
        <p>Der Upload setzt verificationStatus, verificationSubmittedAt, verificationPrecheckSummary, verificationPrecheckDetails und die vier Bildfelder. Aktuell werden hier nur JPG und PNG akzeptiert.</p>
      </div>

      <div className="form-actions">
        <button className="primary-button" disabled={!authEmailVerified || !allFilesPresent || isSubmitting} type="submit">
          {isSubmitting ? "Lade hoch..." : "Verifizierung absenden"}
        </button>
      </div>
      </fieldset>

      {feedback ? <p className={isError ? "feedback error" : "feedback success"}>{feedback}</p> : null}
    </form>
  );
}