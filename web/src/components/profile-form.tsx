"use client";

import { useEffect, useRef, useState, type FormEvent } from "react";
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
import { NativeImage } from "@/components/native-image";

const latestRegistrationBirthDate = (() => {
  const date = new Date();
  date.setFullYear(date.getFullYear() - 15);
  return date.toISOString().slice(0, 10);
})();

export type ProfileFormSubmitPayload = {
  values: DatingProfileFormValues;
  profileImageFiles: Partial<Record<ProfileImageSlot, File | null>>;
};

type ProfileFormProps = {
  initialValues: DatingProfileFormValues;
  authEmailVerified: boolean;
  onSubmit: (payload: ProfileFormSubmitPayload) => Promise<string | null>;
};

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

const profileImageSlotLabels: Record<ProfileImageSlot, { title: string; description: string }> = {
  publicProfileImage: {
    title: "Profilbild 1",
    description: "Hauptbild für Feed und Profil.",
  },
  profileImage: {
    title: "Profilbild 2",
    description: "Zusatzbild für dein Profil.",
  },
  avatarImage: {
    title: "Profilbild 3",
    description: "Drittes Bild für mehr Eindruck.",
  },
};

const profileImageSlotOrder: ProfileImageSlot[] = ["publicProfileImage", "profileImage", "avatarImage"];

export function ProfileForm({ initialValues, authEmailVerified, onSubmit }: ProfileFormProps) {
  const initialValuesSignature = JSON.stringify(initialValues);
  const previousInitialValuesSignature = useRef("");
  const [values, setValues] = useState<DatingProfileFormValues>(initialValues);
  const [profileImageFiles, setProfileImageFiles] = useState<Partial<Record<ProfileImageSlot, File | null>>>({});
  const [profileImagePreviewUrls, setProfileImagePreviewUrls] = useState(initialValues.profileImageSlots);
  const [feedback, setFeedback] = useState("");
  const [isError, setIsError] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const hasValidHobbySelection = values.hobbies.length >= 3 && values.hobbies.length <= 6;
  const hasValidTraitSelection = values.personalityTraits.length >= 3 && values.personalityTraits.length <= 6;

  useEffect(() => {
    if (previousInitialValuesSignature.current === initialValuesSignature) {
      return;
    }

    previousInitialValuesSignature.current = initialValuesSignature;
    setValues(initialValues);
    setProfileImageFiles({});
    setProfileImagePreviewUrls(initialValues.profileImageSlots);
    setFeedback("");
    setIsError(false);
  }, [initialValues, initialValuesSignature]);

  function handleProfileImageChange(slot: ProfileImageSlot, file: File | null) {
    setProfileImageFiles((current) => ({ ...current, [slot]: file }));
    setProfileImagePreviewUrls((current) => {
      const currentPreviewUrl = current[slot];
      if (currentPreviewUrl?.startsWith("blob:")) {
        URL.revokeObjectURL(currentPreviewUrl);
      }

      return {
        ...current,
        [slot]: file ? URL.createObjectURL(file) : initialValues.profileImageSlots[slot],
      };
    });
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

    setIsSubmitting(true);
    setFeedback("");

    const result = await onSubmit({ values, profileImageFiles });

    if (result) {
      setIsError(true);
      setFeedback(result);
    } else {
      setIsError(false);
      setFeedback("Profil gespeichert. Der Web-Account kann jetzt sauber an die nächsten App-Schritte andocken.");
    }

    setIsSubmitting(false);
  }

  return (
    <form className="dashboard-card detail-card profile-form" onSubmit={handleSubmit}>
      <div className="section-heading">
        <div>
          <p className="section-kicker rose">Mein Bereich</p>
          <h2>Profil-Setup</h2>
          <p>Hier legst du das erste Dating2_0-Profil für den Browser an oder aktualisierst es.</p>
        </div>

        <div className="section-header-pill rose">Profil bearbeiten</div>
      </div>

      {!authEmailVerified ? <p className="feedback info">Bitte bestätige zuerst Deine E-Mail-Adresse. Solange Dein Konto nicht bestätigt ist, bleibt das Profil im Browser schreibgeschützt.</p> : null}

      <fieldset disabled={!authEmailVerified || isSubmitting}>
      <div className="form-grid">
        <label className="field">
          <span>Anzeigename</span>
          <input
            name="displayName"
            type="text"
            value={values.displayName}
            onChange={(event) => setValues((current) => ({ ...current, displayName: event.target.value }))}
            placeholder="Zum Beispiel Thomas Becker"
            required
          />
        </label>

        <label className="field">
          <span>Vorname</span>
          <input
            name="firstName"
            type="text"
            value={values.firstName}
            onChange={(event) => setValues((current) => ({ ...current, firstName: event.target.value }))}
            placeholder="Thomas"
            required
          />
        </label>

        <label className="field">
          <span>Nachname privat</span>
          <input
            name="lastName"
            type="text"
            value={values.lastName}
            onChange={(event) => setValues((current) => ({ ...current, lastName: event.target.value }))}
            placeholder="Becker"
            required
          />
        </label>

        <label className="field">
          <span>Geburtsdatum</span>
          <input
            name="privateBirthDate"
            type="date"
            value={values.privateBirthDate}
            onChange={(event) => setValues((current) => ({ ...current, privateBirthDate: event.target.value }))}
            max={latestRegistrationBirthDate}
            required
          />
        </label>

        <label className="field">
          <span>Geburtsort</span>
          <input
            name="privateBirthPlace"
            type="text"
            value={values.privateBirthPlace}
            onChange={(event) => setValues((current) => ({ ...current, privateBirthPlace: event.target.value }))}
            placeholder="Stuttgart"
            required
          />
        </label>

        <label className="field">
          <span>Groesse in cm</span>
          <input
            max="230"
            min="120"
            name="heightCm"
            type="number"
            value={values.heightCm}
            onChange={(event) => setValues((current) => ({ ...current, heightCm: event.target.value }))}
            required
          />
        </label>

        <label className="field">
          <span>Gewicht in kg</span>
          <input
            max="300"
            min="35"
            name="weightKg"
            type="number"
            value={values.weightKg}
            onChange={(event) => setValues((current) => ({ ...current, weightKg: event.target.value }))}
            required
          />
        </label>

        <label className="field">
          <span>Kinder</span>
          <select
            name="hasChildren"
            value={values.hasChildren === undefined ? "" : values.hasChildren ? "yes" : "no"}
            onChange={(event) => setValues((current) => ({
              ...current,
              hasChildren: event.target.value === "" ? undefined : event.target.value === "yes",
            }))}
          >
            <option value="">Bitte waehlen</option>
            <option value="yes">Ja</option>
            <option value="no">Nein</option>
          </select>
        </label>

        <label className="field">
          <span>Stadt</span>
          <input
            name="city"
            type="text"
            value={values.city}
            onChange={(event) => setValues((current) => ({ ...current, city: event.target.value }))}
            placeholder="Hamburg"
            required
          />
        </label>

        <label className="field">
          <span>Beruf</span>
          <input
            name="occupation"
            type="text"
            value={values.occupation}
            onChange={(event) => setValues((current) => ({ ...current, occupation: event.target.value }))}
            placeholder="Produktdesign, Pflege, Selbststaendig ..."
            required
          />
        </label>

        <label className="field">
          <span>Geschlecht</span>
          <select
            name="gender"
            value={values.gender}
            onChange={(event) => setValues((current) => ({ ...current, gender: event.target.value as DatingProfileFormValues["gender"] }))}
          >
            {genderOptions.map((option) => (
              <option key={option} value={option}>
                {genderLabels[option]}
              </option>
            ))}
          </select>
        </label>

        <label className="field">
          <span>Ich suche</span>
          <select
            name="seekingGender"
            value={values.seekingGender}
            onChange={(event) => setValues((current) => ({ ...current, seekingGender: event.target.value as DatingProfileFormValues["seekingGender"] }))}
          >
            {genderOptions.map((option) => (
              <option key={option} value={option}>
                {genderLabels[option]}
              </option>
            ))}
          </select>
        </label>

        <label className="field field-wide">
          <span>Suche nach</span>
          <select
            name="searchingFor"
            value={values.searchingFor}
            onChange={(event) => setValues((current) => ({ ...current, searchingFor: event.target.value }))}
          >
            {searchingForOptions.map((option) => (
              <option key={option} value={option}>
                {searchingForLabels[option]}
              </option>
            ))}
          </select>
        </label>

        <label className="field">
          <span>Private E-Mail</span>
          <input
            autoComplete="email"
            name="privateEmail"
            type="email"
            value={values.privateEmail}
            onChange={(event) => setValues((current) => ({ ...current, privateEmail: event.target.value }))}
            placeholder="du@tobede.com"
            required
          />
        </label>

        <label className="field">
          <span>Private Telefonnummer</span>
          <input
            autoComplete="tel"
            name="privatePhoneNumber"
            type="tel"
            value={values.privatePhoneNumber}
            onChange={(event) => setValues((current) => ({ ...current, privatePhoneNumber: event.target.value }))}
            placeholder="+49 ..."
            required
          />
        </label>

        <label className="field">
          <span>PLZ</span>
          <input
            autoComplete="postal-code"
            name="privatePostalCode"
            type="text"
            value={values.privatePostalCode}
            onChange={(event) => setValues((current) => ({ ...current, privatePostalCode: event.target.value }))}
            placeholder="72636"
            pattern="[0-9]{5}"
            required
          />
        </label>

        <label className="field field-wide">
          <span>Strasse</span>
          <input
            autoComplete="address-line1"
            name="privateStreet"
            type="text"
            value={values.privateStreet}
            onChange={(event) => setValues((current) => ({ ...current, privateStreet: event.target.value, privateStreetAndHouseNumber: `${event.target.value}${current.privateHouseNumber ? ` ${current.privateHouseNumber}` : ""}`.trim() }))}
            placeholder="Musterstrasse"
            required
          />
        </label>

        <label className="field">
          <span>Nr.</span>
          <input
            autoComplete="address-line2"
            name="privateHouseNumber"
            type="text"
            value={values.privateHouseNumber}
            onChange={(event) => setValues((current) => ({ ...current, privateHouseNumber: event.target.value, privateStreetAndHouseNumber: `${current.privateStreet}${event.target.value ? ` ${event.target.value}` : ""}`.trim() }))}
            placeholder="12"
            required
          />
        </label>

        <label className="field">
          <span>Bevorzugter Kontakt</span>
          <select
            name="privatePreferredContact"
            value={values.privatePreferredContact}
            onChange={(event) => setValues((current) => ({ ...current, privatePreferredContact: event.target.value as ContactMethodOption }))}
          >
            {contactMethodOptions.map((option) => (
              <option key={option} value={option}>
                {contactMethodLabels[option]}
              </option>
            ))}
          </select>
        </label>

        <label className="field field-wide">
          <span>Bio</span>
          <textarea
            name="bio"
            rows={5}
            value={values.bio}
            onChange={(event) => setValues((current) => ({ ...current, bio: event.target.value }))}
            placeholder="Ein kurzer Eindruck von dir."
            required
          />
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

      <section className="upload-panel rose-surface">
        <div className="upload-panel-header">
          <div>
            <h3>Profilbild</h3>
            <p>Du kannst hier bis zu drei Profilbilder pflegen. Die Vorschau bleibt nach dem Speichern an die geladenen Serverfelder gekoppelt.</p>
          </div>

          <div className="section-header-pill rose">{Object.values(profileImagePreviewUrls).some(Boolean) ? "Aktiv" : "Optional"}</div>
        </div>

        <div className="profile-image-grid">
          {profileImageSlotOrder.map((slot) => (
            <div className="profile-image-slot" key={slot}>
              <label className="field image-picker-field">
                <span>{profileImageSlotLabels[slot].title}</span>
                <input accept="image/*" onChange={(event) => handleProfileImageChange(slot, event.target.files?.[0] ?? null)} type="file" />
              </label>

              <div className="profile-image-preview-shell stacked">
                {profileImagePreviewUrls[slot] ? (
                  <NativeImage alt={`${profileImageSlotLabels[slot].title} Vorschau`} className="profile-image-preview" src={profileImagePreviewUrls[slot]} />
                ) : (
                  <div className="profile-image-placeholder">Noch kein Profilbild</div>
                )}
              </div>

              <p className="profile-image-slot-copy">{profileImageSlotLabels[slot].description}</p>
            </div>
          ))}
        </div>
      </section>

      <div className="form-actions">
        <button className="primary-button" disabled={!authEmailVerified || isSubmitting} type="submit">
          {isSubmitting ? "Speichert..." : "Profil speichern"}
        </button>

        <button
          className="secondary-button"
          disabled={!authEmailVerified || isSubmitting}
          onClick={() => {
            setValues(initialValues ?? emptyDatingProfileFormValues);
            setProfileImageFiles({});
            setProfileImagePreviewUrls(initialValues.profileImageSlots);
            setFeedback("");
            setIsError(false);
          }}
          type="button"
        >
          Werte zurücksetzen
        </button>
      </div>
      </fieldset>

      {feedback ? <p className={isError ? "feedback error" : "feedback success"}>{feedback}</p> : null}
    </form>
  );
}