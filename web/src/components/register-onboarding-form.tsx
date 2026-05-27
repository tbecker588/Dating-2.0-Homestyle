"use client";

import Link from "next/link";
import { useEffect, useRef, useState, type ChangeEvent, type FormEvent } from "react";
import {
  contactMethodOptions,
  emptyDatingProfileFormValues,
  genderOptions,
  hobbyOptions,
  personalityTraitOptions,
  searchingForOptions,
  type ContactMethodOption,
  type DatingProfileFormValues,
  type ProfileImageSlot,
} from "@/lib/dating-profile";
import { hasAnyVerificationFiles, type VerificationFormFiles, validateVerificationFiles, verificationUploadAccept } from "@/lib/verification";
import { NativeImage } from "@/components/native-image";

type RegisterOnboardingSubmitPayload = {
  email: string;
  password: string;
  passwordConfirm: string;
  values: DatingProfileFormValues;
  profileImageFiles: Record<ProfileImageSlot, File | null>;
  verificationFiles: VerificationFormFiles;
};

type RegisterOnboardingFormProps = {
  onSubmit: (payload: RegisterOnboardingSubmitPayload) => Promise<string | null>;
};

type VerificationSlot = keyof VerificationFormFiles;

const genderLabels: Record<(typeof genderOptions)[number], string> = {
  female: "Frau",
  male: "Mann",
  diverse: "Divers",
};

const contactMethodLabels: Record<ContactMethodOption, string> = {
  none: "Keine Angabe",
  email: "E-Mail",
  phone: "Telefon",
  whatsapp: "WhatsApp",
  imessage: "iMessage",
};

const searchingForLabels: Record<(typeof searchingForOptions)[number], string> = {
  Beziehung: "Beziehung",
  "Lockere Partnerschaft": "Lockere Partnerschaft",
  "Freundschaftlich, vielleicht mehr": "Freundschaftlich, vielleicht mehr",
};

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
    title: "Hologramm",
    description: "Leicht gekippt, damit das Sicherheitsmerkmal sichtbar ist.",
  },
  selfie: {
    title: "Selfie",
    description: "Direkt von vorne, gut beleuchtet und ohne Filter.",
  },
};

const latestRegistrationBirthDate = (() => {
  const date = new Date();
  date.setFullYear(date.getFullYear() - 15);
  return date.toISOString().slice(0, 10);
})();

const emptyVerificationFiles: VerificationFormFiles = {
  front: null,
  back: null,
  hologram: null,
  selfie: null,
};

const profileImageSlotLabels: Record<ProfileImageSlot, { title: string; description: string }> = {
  publicProfileImage: {
    title: "Profilbild 1",
    description: "Dein Hauptbild für Feed und Profil.",
  },
  profileImage: {
    title: "Profilbild 2",
    description: "Zweites Pflichtbild für den ersten Eindruck.",
  },
  avatarImage: {
    title: "Profilbild 3",
    description: "Drittes Pflichtbild für die Registrierung.",
  },
};

const profileImageSlotOrder: ProfileImageSlot[] = ["publicProfileImage", "profileImage", "avatarImage"];

const emptyProfileImageFiles: Record<ProfileImageSlot, File | null> = {
  publicProfileImage: null,
  profileImage: null,
  avatarImage: null,
};

const duplicateEmailMessage = "Diese E-Mail ist bereits registriert. Bitte melde Dich an oder nutze Passwort vergessen.";

const validSelectionRange = [3, 4, 5, 6];

function selectedFileLabel(file: File | null): string {
  return file?.name?.trim() || "Noch keine Datei ausgewaehlt";
}

export function RegisterOnboardingForm({ onSubmit }: RegisterOnboardingFormProps) {
  const emailInputRef = useRef<HTMLInputElement | null>(null);
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [passwordConfirm, setPasswordConfirm] = useState("");
  const [values, setValues] = useState<DatingProfileFormValues>(emptyDatingProfileFormValues);
  const [profileImageFiles, setProfileImageFiles] = useState<Record<ProfileImageSlot, File | null>>(emptyProfileImageFiles);
  const [profileImagePreviewUrls, setProfileImagePreviewUrls] = useState<Record<ProfileImageSlot, string>>({
    publicProfileImage: "",
    profileImage: "",
    avatarImage: "",
  });
  const [verificationFiles, setVerificationFiles] = useState<VerificationFormFiles>(emptyVerificationFiles);
  const [feedback, setFeedback] = useState("");
  const [isError, setIsError] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const showDuplicateEmailActions = isError && feedback === duplicateEmailMessage;
  const hasValidHobbySelection = validSelectionRange.includes(values.hobbies.length);
  const hasValidTraitSelection = validSelectionRange.includes(values.personalityTraits.length);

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
        // Fokus darf die Registrierungsseite nie crashen.
      }
    }

    focusEmailField();
    const frameId = window.requestAnimationFrame(focusEmailField);
    const timeoutId = window.setTimeout(focusEmailField, 180);

    return () => {
      window.cancelAnimationFrame(frameId);
      window.clearTimeout(timeoutId);
    };
  }, []);

  useEffect(() => {
    return () => {
      Object.values(profileImagePreviewUrls).forEach((previewUrl) => {
        if (previewUrl.startsWith("blob:")) {
          URL.revokeObjectURL(previewUrl);
        }
      });
    };
  }, [profileImagePreviewUrls]);

  function handleProfileImageChange(slot: ProfileImageSlot, event: ChangeEvent<HTMLInputElement>) {
    const nextFile = event.target.files?.[0] ?? null;

    applyProfileImageSelection({ [slot]: nextFile });
  }

  function applyProfileImageSelection(nextFiles: Partial<Record<ProfileImageSlot, File | null>>) {
    setProfileImageFiles((current) => ({ ...current, ...nextFiles }));
    setProfileImagePreviewUrls((current) => {
      const nextPreviewUrls = { ...current };

      for (const slot of profileImageSlotOrder) {
        if (!(slot in nextFiles)) {
          continue;
        }

        const currentPreview = current[slot];
        if (currentPreview.startsWith("blob:")) {
          URL.revokeObjectURL(currentPreview);
        }

        const nextFile = nextFiles[slot];
        nextPreviewUrls[slot] = nextFile ? URL.createObjectURL(nextFile) : "";
      }

      return nextPreviewUrls;
    });
  }

  function handleBulkProfileImageChange(event: ChangeEvent<HTMLInputElement>) {
    const selectedFiles = Array.from(event.target.files ?? []).slice(0, profileImageSlotOrder.length);

    if (selectedFiles.length === 0) {
      return;
    }

    const nextFiles: Partial<Record<ProfileImageSlot, File | null>> = {};
    profileImageSlotOrder.forEach((slot, index) => {
      nextFiles[slot] = selectedFiles[index] ?? null;
    });

    applyProfileImageSelection(nextFiles);
  }

  function handleVerificationFileChange(slot: VerificationSlot, event: ChangeEvent<HTMLInputElement>) {
    const nextFile = event.target.files?.[0] ?? null;
    setVerificationFiles((current) => ({ ...current, [slot]: nextFile }));

    if (nextFile) {
      const validationMessage = validateVerificationFiles({
        ...verificationFiles,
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
  }

  function toggleSelection(field: "hobbies" | "personalityTraits", value: string) {
    setValues((current) => {
      const nextValues = current[field];
      if (nextValues.includes(value)) {
        return { ...current, [field]: nextValues.filter((entry) => entry !== value) };
      }

      if (nextValues.length >= 6) {
        return current;
      }

      return { ...current, [field]: [...nextValues, value] };
    });
  }

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    if (!hasValidHobbySelection) {
      setIsError(true);
      setFeedback("Bitte waehle bei den Hobbys mindestens 3 und hoechstens 6 Punkte aus.");
      return;
    }

    if (!hasValidTraitSelection) {
      setIsError(true);
      setFeedback("Bitte waehle bei den Charaktereigenschaften mindestens 3 und hoechstens 6 Punkte aus.");
      return;
    }

    if (password !== passwordConfirm) {
      setIsError(true);
      setFeedback("Passwort und Passwort-Bestätigung stimmen nicht überein.");
      return;
    }

    const hasAllProfileImages = profileImageSlotOrder.every((slot) => Boolean(profileImageFiles[slot]));
    if (!hasAllProfileImages) {
      setIsError(true);
      setFeedback("Für die Registrierung sind alle drei Profilbilder Pflicht.");
      return;
    }

    const verificationValidationMessage = validateVerificationFiles(verificationFiles);
    if (verificationValidationMessage) {
      setIsError(true);
      setFeedback(verificationValidationMessage);
      return;
    }

    setIsSubmitting(true);
    setFeedback("");

    const result = await onSubmit({
      email,
      password,
      passwordConfirm,
      values,
      profileImageFiles,
      verificationFiles,
    });

    if (result) {
      setIsError(true);
      setFeedback(result);
    } else {
      setIsError(false);
      setFeedback(
        hasAnyVerificationFiles(verificationFiles)
          ? "Account, Profilbild und Verifizierung wurden gespeichert. Du wirst jetzt in die App geleitet."
          : "Account und Profil wurden angelegt. Du wirst jetzt in die App geleitet.",
      );
    }

    setIsSubmitting(false);
  }

  return (
    <form className="dashboard-card detail-card register-form" id="auth-entry" onSubmit={handleSubmit}>
      <div className="section-heading">
        <div>
          <p className="section-kicker rose">Neues Konto</p>
          <h2>Registrierung mit Profil-Setup</h2>
          <p>Der Web-Account wird erst zusammen mit deinem Dating-Profil angelegt. Drei Profilbilder sind Pflicht, die Verifizierung bleibt optional.</p>
        </div>

        <div className="section-header-pill rose">Alles in einem Schritt</div>
      </div>

      <section className="form-section-card">
        <div className="form-section-head">
          <div>
            <p className="section-kicker sky">Schritt 1</p>
            <h3>Zugang</h3>
          </div>
          <p>Hier entstehen Deine Web-Zugangsdaten.</p>
        </div>

      <div className="form-grid register-grid register-grid-compact">
        <label className="field">
          <span>E-Mail</span>
          <input autoComplete="email" autoFocus name="email" onChange={(event) => setEmail(event.target.value)} placeholder="du@tobede.com" ref={emailInputRef} required type="email" value={email} />
        </label>

        <label className="field">
          <span>Passwort</span>
          <input autoComplete="new-password" minLength={8} name="password" onChange={(event) => setPassword(event.target.value)} placeholder="Mindestens 8 Zeichen" required type="password" value={password} />
        </label>

        <label className="field">
          <span>Passwort bestätigen</span>
          <input autoComplete="new-password" minLength={8} name="passwordConfirm" onChange={(event) => setPasswordConfirm(event.target.value)} placeholder="Passwort wiederholen" required type="password" value={passwordConfirm} />
        </label>
      </div>
      </section>

      <section className="form-section-card">
        <div className="form-section-head">
          <div>
            <p className="section-kicker rose">Schritt 2</p>
            <h3>Profil</h3>
          </div>
          <p>Diese Angaben landen direkt in Deiner Suche und Profilansicht.</p>
        </div>

      <div className="form-grid register-grid">
        <label className="field">
          <span>Anzeigename</span>
          <input name="displayName" onChange={(event) => setValues((current) => ({ ...current, displayName: event.target.value }))} placeholder="Zum Beispiel Thomas Becker" required type="text" value={values.displayName} />
        </label>

        <label className="field">
          <span>Vorname</span>
          <input name="firstName" onChange={(event) => setValues((current) => ({ ...current, firstName: event.target.value }))} placeholder="Thomas" required type="text" value={values.firstName} />
        </label>

        <label className="field">
          <span>Nachname privat</span>
          <input name="lastName" onChange={(event) => setValues((current) => ({ ...current, lastName: event.target.value }))} placeholder="Becker" required type="text" value={values.lastName} />
        </label>

        <label className="field">
          <span>Geburtsdatum</span>
          <input max={latestRegistrationBirthDate} name="privateBirthDate" onChange={(event) => setValues((current) => ({ ...current, privateBirthDate: event.target.value }))} required type="date" value={values.privateBirthDate} />
        </label>

        <label className="field">
          <span>Geburtsort</span>
          <input name="privateBirthPlace" onChange={(event) => setValues((current) => ({ ...current, privateBirthPlace: event.target.value }))} placeholder="Stuttgart" required type="text" value={values.privateBirthPlace} />
        </label>

        <label className="field">
          <span>Groesse in cm</span>
          <input max="230" min="120" name="heightCm" onChange={(event) => setValues((current) => ({ ...current, heightCm: event.target.value }))} required type="number" value={values.heightCm} />
        </label>

        <label className="field">
          <span>Gewicht in kg</span>
          <input max="300" min="35" name="weightKg" onChange={(event) => setValues((current) => ({ ...current, weightKg: event.target.value }))} required type="number" value={values.weightKg} />
        </label>

        <label className="field">
          <span>Kinder</span>
          <select
            name="hasChildren"
            onChange={(event) => setValues((current) => ({
              ...current,
              hasChildren: event.target.value === "" ? undefined : event.target.value === "yes",
            }))}
            required
            value={values.hasChildren === undefined ? "" : values.hasChildren ? "yes" : "no"}
          >
            <option value="">Bitte waehlen</option>
            <option value="yes">Ja</option>
            <option value="no">Nein</option>
          </select>
        </label>

        <label className="field">
          <span>Stadt</span>
          <input name="city" onChange={(event) => setValues((current) => ({ ...current, city: event.target.value }))} placeholder="Hamburg" required type="text" value={values.city} />
        </label>

        <label className="field">
          <span>Beruf</span>
          <input name="occupation" onChange={(event) => setValues((current) => ({ ...current, occupation: event.target.value }))} placeholder="Produktdesign, Pflege, Selbststaendig ..." required type="text" value={values.occupation} />
        </label>

        <label className="field">
          <span>Geschlecht</span>
          <select name="gender" onChange={(event) => setValues((current) => ({ ...current, gender: event.target.value as DatingProfileFormValues["gender"] }))} value={values.gender}>
            {genderOptions.map((option) => (
              <option key={option} value={option}>{genderLabels[option]}</option>
            ))}
          </select>
        </label>

        <label className="field">
          <span>Ich suche</span>
          <select name="seekingGender" onChange={(event) => setValues((current) => ({ ...current, seekingGender: event.target.value as DatingProfileFormValues["seekingGender"] }))} value={values.seekingGender}>
            {genderOptions.map((option) => (
              <option key={option} value={option}>{genderLabels[option]}</option>
            ))}
          </select>
        </label>

        <label className="field field-wide">
          <span>Suche nach</span>
          <select name="searchingFor" onChange={(event) => setValues((current) => ({ ...current, searchingFor: event.target.value }))} value={values.searchingFor}>
            {searchingForOptions.map((option) => (
              <option key={option} value={option}>{searchingForLabels[option]}</option>
            ))}
          </select>
        </label>

        <label className="field field-wide">
          <span>Bio</span>
          <textarea name="bio" onChange={(event) => setValues((current) => ({ ...current, bio: event.target.value }))} placeholder="Ein kurzer Eindruck von dir, wie Du datest und was Dir wichtig ist." required rows={5} value={values.bio} />
        </label>

        <div className="field field-wide selection-field">
          <span>Hobbys</span>
          <div className="selection-grid">
            {hobbyOptions.map((option) => (
              <button className={values.hobbies.includes(option.value) ? "selection-chip active" : "selection-chip"} key={option.value} onClick={() => toggleSelection("hobbies", option.value)} type="button">
                {option.label}
              </button>
            ))}
          </div>
          <p className={hasValidHobbySelection ? "selection-counter valid" : "selection-counter"}>Ausgewaehlt: {values.hobbies.length}/6. Bitte 3 bis 6 waehlen.</p>
        </div>

        <div className="field field-wide selection-field">
          <span>Charaktereigenschaften</span>
          <div className="selection-grid">
            {personalityTraitOptions.map((option) => (
              <button className={values.personalityTraits.includes(option.value) ? "selection-chip active trait" : "selection-chip trait"} key={option.value} onClick={() => toggleSelection("personalityTraits", option.value)} type="button">
                {option.label}
              </button>
            ))}
          </div>
          <p className={hasValidTraitSelection ? "selection-counter valid" : "selection-counter"}>Ausgewaehlt: {values.personalityTraits.length}/6. Bitte 3 bis 6 waehlen.</p>
        </div>
      </div>
      </section>

      <section className="form-section-card">
        <div className="form-section-head">
          <div>
            <p className="section-kicker sky">Schritt 3</p>
            <h3>Privater Kontakt</h3>
          </div>
          <p>Diese Daten werden nur fuer Kontaktfreigaben genutzt.</p>
        </div>

      <div className="form-grid register-grid register-grid-compact">
        <label className="field">
          <span>Private E-Mail</span>
          <input autoComplete="email" name="privateEmail" onChange={(event) => setValues((current) => ({ ...current, privateEmail: event.target.value }))} placeholder="du@tobede.com" required type="email" value={values.privateEmail} />
        </label>

        <label className="field">
          <span>Private Telefonnummer</span>
          <input autoComplete="tel" name="privatePhoneNumber" onChange={(event) => setValues((current) => ({ ...current, privatePhoneNumber: event.target.value }))} placeholder="+49 ..." required type="tel" value={values.privatePhoneNumber} />
        </label>

        <label className="field">
          <span>PLZ</span>
          <input autoComplete="postal-code" name="privatePostalCode" onChange={(event) => setValues((current) => ({ ...current, privatePostalCode: event.target.value }))} pattern="[0-9]{5}" placeholder="72636" required type="text" value={values.privatePostalCode} />
        </label>

        <label className="field field-wide">
          <span>Strasse</span>
          <input autoComplete="address-line1" name="privateStreet" onChange={(event) => setValues((current) => ({ ...current, privateStreet: event.target.value, privateStreetAndHouseNumber: `${event.target.value}${current.privateHouseNumber ? ` ${current.privateHouseNumber}` : ""}`.trim() }))} placeholder="Musterstrasse" required type="text" value={values.privateStreet} />
        </label>

        <label className="field">
          <span>Nr.</span>
          <input autoComplete="address-line2" name="privateHouseNumber" onChange={(event) => setValues((current) => ({ ...current, privateHouseNumber: event.target.value, privateStreetAndHouseNumber: `${current.privateStreet}${event.target.value ? ` ${event.target.value}` : ""}`.trim() }))} placeholder="12" required type="text" value={values.privateHouseNumber} />
        </label>

        <label className="field">
          <span>Bevorzugter Kontakt</span>
          <select name="privatePreferredContact" onChange={(event) => setValues((current) => ({ ...current, privatePreferredContact: event.target.value as ContactMethodOption }))} value={values.privatePreferredContact}>
            {contactMethodOptions.map((option) => (
              <option key={option} value={option}>{contactMethodLabels[option]}</option>
            ))}
          </select>
        </label>
      </div>
      </section>

      <section className="upload-panel rose-surface">
        <div className="upload-panel-header">
          <div>
            <h3>Profilbilder</h3>
            <p>Ohne drei Bilder ist die Registrierung nicht möglich. Alle drei Slots werden direkt in die vorhandenen PocketBase-Bildfelder geschrieben.</p>
            <label className="bulk-image-picker">
              <span>3 Bilder auf einmal auswählen</span>
              <input accept="image/*" className="visually-hidden-file-input" multiple onChange={handleBulkProfileImageChange} type="file" />
              <span className="file-picker-row" aria-hidden="true">
                <span className="file-picker-trigger">Dateien auswählen</span>
                <span className="file-picker-name">{profileImageSlotOrder.filter((slot) => profileImageFiles[slot]).length} Fotos</span>
              </span>
            </label>
          </div>
          <div className="section-header-pill rose">Pflicht</div>
        </div>

        <div className="profile-image-grid">
          {profileImageSlotOrder.map((slot) => (
            <div className="profile-image-slot" key={slot}>
              <label className="field image-picker-field">
                <span>{profileImageSlotLabels[slot].title}</span>
                <input accept="image/*" className="visually-hidden-file-input" onChange={(event) => handleProfileImageChange(slot, event)} type="file" />
                <span className="file-picker-row" aria-hidden="true">
                  <span className="file-picker-trigger">Datei auswählen</span>
                  <span className="file-picker-name">{selectedFileLabel(profileImageFiles[slot])}</span>
                </span>
              </label>

              <div className="profile-image-preview-shell stacked">
                {profileImagePreviewUrls[slot] ? (
                  <NativeImage alt={`${profileImageSlotLabels[slot].title} Vorschau`} className="profile-image-preview" src={profileImagePreviewUrls[slot]} />
                ) : (
                  <div className="profile-image-placeholder">Bildvorschau</div>
                )}
              </div>

              <p className="profile-image-slot-copy">{profileImageSlotLabels[slot].description}</p>
            </div>
          ))}
        </div>
      </section>

      <section className="upload-panel sky-surface">
        <div className="upload-panel-header">
          <div>
            <h3>Verifizierung direkt beim Start</h3>
            <p>Wenn du alle vier Dateien auswählst, wird dein Profil sofort im selben Ablauf verifiziert. Wenn du nichts hochlädst, bleibt der Status auf pending und du kannst es später im Dashboard nachholen.</p>
          </div>
          <div className="section-header-pill sky">Optional</div>
        </div>

        <div className="verification-grid">
          {(Object.keys(slotLabels) as VerificationSlot[]).map((slot) => (
            <label className="verification-slot" key={slot}>
              <span aria-hidden="true" className="verification-slot-marker">{slot === "selfie" ? "◉" : "▣"}</span>
              <span className="verification-slot-title">{slotLabels[slot].title}</span>
              <span className="verification-slot-copy">{slotLabels[slot].description}</span>
              <input accept={verificationUploadAccept} onChange={(event) => handleVerificationFileChange(slot, event)} type="file" />
              <span className="verification-file-name">{verificationFiles[slot]?.name ?? "Noch keine Datei gewaehlt"}</span>
            </label>
          ))}
        </div>

        <p className="profile-image-slot-copy">Für die Sofort-Verifizierung werden aktuell nur JPG und PNG akzeptiert. HEIC aus dem iPhone bitte vorher umwandeln oder später im Dashboard nachreichen.</p>
      </section>

      <div className="form-actions">
        <button className="primary-button" disabled={isSubmitting} type="submit">
          {isSubmitting ? "Account wird angelegt..." : "Account mit Profil anlegen"}
        </button>
      </div>

      {feedback ? <p className={isError ? "feedback error" : "feedback success"}>{feedback}</p> : null}
      {showDuplicateEmailActions ? (
        <p className="inline-note">
          <Link href="/login#auth-entry">Zum Login</Link>
          {" · "}
          <Link href="/passwort-zuruecksetzen#auth-entry">Passwort vergessen</Link>
        </p>
      ) : null}
    </form>
  );
}

export type { RegisterOnboardingSubmitPayload };