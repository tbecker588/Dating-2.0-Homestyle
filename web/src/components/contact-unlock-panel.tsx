"use client";

import { useState } from "react";
import type { ContactUnlockActionResult, ContactUnlockOverview } from "@/lib/contact-unlock";
import type { DatingProfileSummary, PublicDatingProfile } from "@/lib/dating-profile";
import { NativeImage } from "@/components/native-image";

type ContactUnlockPanelProps = {
  currentProfile: DatingProfileSummary | null;
  authEmailVerified: boolean;
  selectableContacts: PublicDatingProfile[];
  selectedContact: PublicDatingProfile | null;
  overview: ContactUnlockOverview | null;
  onSelectContact: (profileUUID: string) => void;
  onRequestUnlock: (contact: PublicDatingProfile) => Promise<ContactUnlockActionResult>;
  onAcceptUnlock: (contact: PublicDatingProfile) => Promise<ContactUnlockActionResult>;
  onDeclineUnlock: (contact: PublicDatingProfile) => Promise<boolean>;
  onOpenTokenShop: () => void;
};

function messageForResult(result: ContactUnlockActionResult): string {
  switch (result) {
    case "requestSent":
      return "Kontaktanfrage gesendet. Ein Token wurde reserviert. Bei Ablehnung wird er automatisch zurückgegeben.";
    case "alreadyRequested":
      return "Die Kontaktanfrage wurde bereits gesendet.";
    case "unlocked":
      return "Kontaktdaten sind jetzt freigegeben. Beide Seiten haben je 1 Token verbraucht.";
    case "noTokens":
      return "Zu wenig Token für diese Anfrage.";
    case "requiresEmailVerification":
      return "Bitte bestätige zuerst Deine E-Mail-Adresse. Solange Dein Konto nicht bestätigt ist, bleiben Kontaktfreigaben gesperrt.";
    case "requiresVerification":
      return "Kontaktfreigaben funktionieren erst, wenn beide Profile verifiziert sind.";
    case "syncFailed":
      return "Die Kontaktfreigabe konnte serverseitig gerade nicht gespeichert werden.";
    case "missingContactData":
      return "Bitte hinterlege zuerst eine gültige E-Mail-Adresse oder Telefonnummer in deinem Profil.";
  }
}

function placeholderContact(profileUUID: string): PublicDatingProfile {
  return {
    id: `pending-${profileUUID}`,
    profileUUID,
    authUserId: "",
    name: "Kontaktanfrage",
    firstName: "Kontaktanfrage",
    age: 18,
    heightCm: 170,
    weightKg: 70,
    city: "",
    gender: "diverse",
    seekingGender: "diverse",
    searchingFor: "",
    bio: "Profil wird noch geladen.",
    occupation: "",
    hobbies: [],
    personalityTraits: [],
    photoSystemName: "person.crop.circle.badge.questionmark",
    localPhotoCount: 0,
    profileImageUrl: "",
    profileImageUrls: [],
    verificationStatus: "verified",
    distanceKm: 0,
  };
}

export function ContactUnlockPanel({ currentProfile, authEmailVerified, selectableContacts, selectedContact, overview, onSelectContact, onRequestUnlock, onAcceptUnlock, onDeclineUnlock, onOpenTokenShop }: ContactUnlockPanelProps) {
  const [feedback, setFeedback] = useState("");
  const [isBusy, setIsBusy] = useState(false);

  if (!currentProfile || !overview) {
    return null;
  }

  if (!selectedContact) {
    const knownIncomingContacts = selectableContacts.filter((contact) => overview.pendingIncomingProfileUUIDs.has(contact.profileUUID));
    const missingIncomingContacts = Array.from(overview.pendingIncomingProfileUUIDs)
      .filter((profileUUID) => !knownIncomingContacts.some((contact) => contact.profileUUID === profileUUID))
      .map(placeholderContact);
    const incomingContacts = [...knownIncomingContacts, ...missingIncomingContacts];

    return (
      <section className="dashboard-card detail-card unlock-panel">
        <div className="section-heading">
          <div>
            <p className="section-kicker sky">Freigaben</p>
            <h2>Kontaktfreigabe</h2>
            <p>Wähle in Discovery oder im Chat zuerst ein Profil aus, um eine Freigabe gezielt zu bearbeiten.</p>
          </div>

          <div className="section-header-pill sky">{overview.pendingIncomingProfileUUIDs.size} offen</div>
        </div>

        <div className="unlock-state-box sky-surface">
          <strong>Eingehend: {overview.pendingIncomingProfileUUIDs.size}</strong>
          <p>Ausgehend: {overview.pendingOutgoingProfileUUIDs.size}</p>
          <p>Freigegeben: {overview.unlockedProfileUUIDs.size}</p>
        </div>

        {!authEmailVerified ? <p className="feedback info">Freigaben bleiben sichtbar. Bestätigen oder Anfragen ist erst nach bestätigter E-Mail möglich.</p> : null}

        {incomingContacts.length > 0 ? (
          <div className="chat-list">
            {incomingContacts.map((contact) => (
              <button className="chat-list-item" key={contact.profileUUID} onClick={() => onSelectContact(contact.profileUUID)} type="button">
                <div className="chat-list-avatar">
                  {contact.profileImageUrl ? <NativeImage alt={`${contact.firstName || contact.name} Profilbild`} src={contact.profileImageUrl} /> : <span>{(contact.firstName || contact.name).slice(0, 1).toUpperCase()}</span>}
                </div>
                <div className="chat-list-copy">
                  <strong>{contact.firstName || contact.name}</strong>
                  <span>Kontaktanfrage öffnen</span>
                  <small>{contact.city || "Profil wird geladen"}</small>
                </div>
                <div className="chat-list-badge">Anfrage</div>
              </button>
            ))}
          </div>
        ) : null}

        <div className="token-balance-strip">
          <strong>{currentProfile.tokenBalance}</strong>
          <span>Token aktuell verfügbar</span>
        </div>
      </section>
    );
  }

  const contact = selectedContact;

  const isUnlocked = overview.unlockedProfileUUIDs.has(contact.profileUUID);
  const isPendingOutgoing = overview.pendingOutgoingProfileUUIDs.has(contact.profileUUID);
  const isPendingIncoming = overview.pendingIncomingProfileUUIDs.has(contact.profileUUID);
  const sharedContactInfo = overview.sharedContactInfoByProfileUUID.get(contact.profileUUID) ?? null;

  async function handleRequest() {
    setIsBusy(true);
    const result = await onRequestUnlock(contact);
    setFeedback(messageForResult(result));
    setIsBusy(false);
  }

  async function handleAccept() {
    setIsBusy(true);
    const result = await onAcceptUnlock(contact);
    setFeedback(messageForResult(result));
    setIsBusy(false);
  }

  async function handleDecline() {
    setIsBusy(true);
    const result = await onDeclineUnlock(contact);
    setFeedback(result ? "Kontaktanfrage abgelehnt. Der reservierte Token wurde zurückgegeben." : "Die Anfrage konnte nicht abgelehnt werden.");
    setIsBusy(false);
  }

  return (
    <section className="dashboard-card detail-card unlock-panel">
      <div className="section-heading">
        <div>
          <p className="section-kicker sky">Freigaben</p>
          <h2>Kontaktfreigabe</h2>
          <p>Privatdaten bleiben gesperrt, bis beide Seiten die Anfrage bestätigen.</p>
        </div>

        <div className="section-header-pill sky">{contact.firstName || contact.name}</div>
      </div>

      {isUnlocked && sharedContactInfo ? (
        <div className="unlock-state-box success-box sky-surface">
          <strong>Kontaktdaten freigegeben</strong>
          {sharedContactInfo.email ? <p>E-Mail: {sharedContactInfo.email}</p> : null}
          {sharedContactInfo.phoneNumber ? <p>Telefon: {sharedContactInfo.phoneNumber}</p> : null}
        </div>
      ) : null}

      {!isUnlocked ? (
        <div className="unlock-state-box rose-surface">
          {isPendingIncoming ? <p>Diese Person hat dir bereits eine Kontaktanfrage geschickt. Bei Annahme werden die Kontaktdaten für beide Seiten freigegeben und 1 Token von dir verbraucht.</p> : null}
          {isPendingOutgoing ? <p>Kontaktanfrage läuft. Ein Token ist aktuell für diese Anfrage reserviert.</p> : null}
          {!isPendingIncoming && !isPendingOutgoing ? <p>Eine Kontaktanfrage kostet 1 Token pro Seite. Die anfragende Seite reserviert den Token sofort, die bestätigende Seite zahlt bei Annahme. Bei Ablehnung geht der reservierte Token an die anfragende Person zurück.</p> : null}

          <div className="discovery-actions">
            {isPendingIncoming ? (
              <>
                <button className="secondary-button" disabled={!authEmailVerified || isBusy} onClick={() => void handleDecline()} type="button">
                  Ablehnen
                </button>
                {currentProfile.tokenBalance > 0 ? (
                  <button className="primary-button discovery-chat-button" disabled={!authEmailVerified || isBusy} onClick={() => void handleAccept()} type="button">
                    Kontaktdaten freigeben - 1 Token
                  </button>
                ) : (
                  <button className="primary-button discovery-chat-button" disabled={!authEmailVerified || isBusy} onClick={onOpenTokenShop} type="button">
                    10 Token fuer 5,00 EUR kaufen
                  </button>
                )}
              </>
            ) : null}

            {!isPendingIncoming && !isPendingOutgoing && !isUnlocked ? (
              currentProfile.tokenBalance > 0 ? (
                <button className="primary-button discovery-chat-button" disabled={!authEmailVerified || isBusy} onClick={() => void handleRequest()} type="button">
                  Kontaktdaten anfragen - 1 Token
                </button>
              ) : (
                <button className="primary-button discovery-chat-button" disabled={!authEmailVerified || isBusy} onClick={onOpenTokenShop} type="button">
                  10 Token fuer 5,00 EUR kaufen
                </button>
              )
            ) : null}

            {!isUnlocked && currentProfile.tokenBalance <= 0 ? (
              <button className="secondary-button" disabled={!authEmailVerified || isBusy} onClick={onOpenTokenShop} type="button">
                Token kaufen
              </button>
            ) : null}
          </div>
        </div>
      ) : null}

      <div className="token-balance-strip">
        <strong>{currentProfile.tokenBalance}</strong>
        <span>Token aktuell verfügbar</span>
      </div>
      {feedback ? <p className="feedback info">{feedback}</p> : null}
    </section>
  );
}