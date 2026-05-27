"use client";

import { useEffect, useMemo, useState, type FormEvent } from "react";
import type { ChatConversation } from "@/lib/chat";
import type { DatingProfileSummary, PublicDatingProfile } from "@/lib/dating-profile";
import type { ChatUnlockPurchaseResult } from "@/lib/chat-unlock";
import type { ContactUnlockActionResult, ContactUnlockOverview } from "@/lib/contact-unlock";
import { NativeImage } from "@/components/native-image";

type ChatWorkspaceProps = {
  currentProfile: DatingProfileSummary | null;
  conversations: ChatConversation[];
  authEmailVerified: boolean;
  supplementalContacts: PublicDatingProfile[];
  isLoading: boolean;
  feedback: string;
  onRefresh: () => Promise<void>;
  onSendMessage: (contactProfileUUID: string, text: string) => Promise<string | null>;
  onUnlockChat: (contact: PublicDatingProfile) => Promise<ChatUnlockPurchaseResult>;
  onAcceptUnlock: (contact: PublicDatingProfile) => Promise<ContactUnlockActionResult>;
  onDeclineUnlock: (contact: PublicDatingProfile) => Promise<boolean>;
  onOpenTokenShop: () => void;
  unlockOverview: ContactUnlockOverview | null;
  selectedProfileUUID?: string;
  onSelectedProfileUUIDChange?: (profileUUID: string) => void;
  discoveryFallbackContact?: PublicDatingProfile | null;
};

function unlockMessageForResult(result: ChatUnlockPurchaseResult): string {
  switch (result) {
    case "purchased":
      return "Chatfreigabe gekauft. Dieser Kontakt ist jetzt einmalig entsperrt.";
    case "alreadyUnlocked":
      return "Dieser Chat ist bereits freigeschaltet.";
    case "noTokens":
      return "Für die Chatfreigabe brauchst du 2 Token.";
    case "requiresEmailVerification":
      return "Bitte bestätige zuerst Deine E-Mail-Adresse. Solange Dein Konto nicht bestätigt ist, bleiben Chat-Aktionen gesperrt.";
    case "syncFailed":
      return "Die Chatfreigabe konnte serverseitig nicht gespeichert werden.";
  }
}

function contactUnlockMessageForResult(result: ContactUnlockActionResult): string {
  switch (result) {
    case "requestSent":
      return "Kontaktanfrage gesendet.";
    case "alreadyRequested":
      return "Die Kontaktanfrage ist bereits offen.";
    case "unlocked":
      return "Kontaktdaten bestätigt. Der Chat ist jetzt ohne zusätzliche 2 Token freigeschaltet.";
    case "noTokens":
      return "Für die Bestätigung der Kontaktdaten brauchst du 1 Token.";
    case "requiresEmailVerification":
      return "Bitte bestätige zuerst Deine E-Mail-Adresse. Solange Dein Konto nicht bestätigt ist, bleiben Kontaktaktionen gesperrt.";
    case "requiresVerification":
      return "Beide Profile müssen verifiziert sein.";
    case "syncFailed":
      return "Die Kontaktfreigabe konnte serverseitig nicht gespeichert werden.";
    case "missingContactData":
      return "Bitte hinterlege zuerst eine E-Mail-Adresse oder Telefonnummer in deinem Profil.";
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

function formatTime(rawValue: string): string {
  const date = new Date(rawValue);
  if (Number.isNaN(date.getTime())) {
    return "";
  }

  return new Intl.DateTimeFormat("de-DE", {
    day: "2-digit",
    month: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
  }).format(date);
}

export function ChatWorkspace({
  currentProfile,
  authEmailVerified,
  conversations,
  supplementalContacts,
  isLoading,
  feedback,
  onRefresh,
  onSendMessage,
  onUnlockChat,
  onAcceptUnlock,
  onDeclineUnlock,
  onOpenTokenShop,
  unlockOverview,
  selectedProfileUUID: externallySelectedProfileUUID,
  onSelectedProfileUUIDChange,
  discoveryFallbackContact,
}: ChatWorkspaceProps) {
  const [selectedProfileUUID, setSelectedProfileUUID] = useState("");
  const [draft, setDraft] = useState("");
  const [sendFeedback, setSendFeedback] = useState("");
  const [isSending, setIsSending] = useState(false);
  const [optimisticUnlockedProfileUUIDs, setOptimisticUnlockedProfileUUIDs] = useState<string[]>([]);

  const effectiveSelectedProfileUUID = externallySelectedProfileUUID ?? selectedProfileUUID;

  function selectProfile(profileUUID: string) {
    setSelectedProfileUUID(profileUUID);
    onSelectedProfileUUIDChange?.(profileUUID);
  }

  useEffect(() => {
    if (externallySelectedProfileUUID) {
      setSelectedProfileUUID(externallySelectedProfileUUID);
    }
  }, [externallySelectedProfileUUID]);

  useEffect(() => {
    const incomingPlaceholderContacts = Array.from(unlockOverview?.pendingIncomingProfileUUIDs ?? [])
      .filter((profileUUID) => !supplementalContacts.some((contact) => contact.profileUUID === profileUUID) && !conversations.some((conversation) => conversation.contact.profileUUID === profileUUID))
      .map(placeholderContact);

    const visibleContacts = [
      ...supplementalContacts.filter((contact) => unlockOverview?.pendingIncomingProfileUUIDs.has(contact.profileUUID)),
      ...incomingPlaceholderContacts,
      ...conversations.map((conversation) => conversation.contact),
    ];

    if (!effectiveSelectedProfileUUID && visibleContacts[0]?.profileUUID) {
      setSelectedProfileUUID(visibleContacts[0].profileUUID);
      onSelectedProfileUUIDChange?.(visibleContacts[0].profileUUID);
      return;
    }

    const existsInVisibleContacts = visibleContacts.some((contact) => contact.profileUUID === effectiveSelectedProfileUUID);

    if (effectiveSelectedProfileUUID && !existsInVisibleContacts && !discoveryFallbackContact) {
      const nextProfileUUID = visibleContacts[0]?.profileUUID ?? "";
      setSelectedProfileUUID(nextProfileUUID);
      onSelectedProfileUUIDChange?.(nextProfileUUID);
    }
  }, [conversations, supplementalContacts, unlockOverview, discoveryFallbackContact, effectiveSelectedProfileUUID, onSelectedProfileUUIDChange]);

  const selectedConversation = useMemo(
    () => conversations.find((conversation) => conversation.contact.profileUUID === effectiveSelectedProfileUUID) ?? null,
    [conversations, effectiveSelectedProfileUUID],
  );

  const selectedContact = selectedConversation?.contact
    ?? supplementalContacts.find((contact) => contact.profileUUID === effectiveSelectedProfileUUID)
    ?? ((unlockOverview?.pendingIncomingProfileUUIDs.has(effectiveSelectedProfileUUID) && effectiveSelectedProfileUUID) ? placeholderContact(effectiveSelectedProfileUUID) : null)
    ?? (discoveryFallbackContact?.profileUUID === effectiveSelectedProfileUUID ? discoveryFallbackContact : null);
  const incomingContacts = [
    ...supplementalContacts.filter((contact) => unlockOverview?.pendingIncomingProfileUUIDs.has(contact.profileUUID)),
    ...Array.from(unlockOverview?.pendingIncomingProfileUUIDs ?? [])
      .filter((profileUUID) => !supplementalContacts.some((contact) => contact.profileUUID === profileUUID) && !conversations.some((conversation) => conversation.contact.profileUUID === profileUUID))
      .map(placeholderContact),
  ];
  const visibleListContacts = [
    ...incomingContacts,
    ...conversations.map((conversation) => conversation.contact).filter((contact, index, array) => array.findIndex((item) => item.profileUUID === contact.profileUUID) === index && !incomingContacts.some((incomingContact) => incomingContact.profileUUID === contact.profileUUID)),
  ];
  const unlockedProfileUUIDs = useMemo(() => {
    const merged = new Set(currentProfile?.chatUnlockedProfileUUIDs ?? []);

    for (const profileUUID of unlockOverview?.unlockedProfileUUIDs ?? []) {
      merged.add(profileUUID);
    }

    for (const profileUUID of optimisticUnlockedProfileUUIDs) {
      merged.add(profileUUID);
    }

    return merged;
  }, [currentProfile?.chatUnlockedProfileUUIDs, optimisticUnlockedProfileUUIDs, unlockOverview]);
  const isPendingIncoming = Boolean(selectedContact && unlockOverview?.pendingIncomingProfileUUIDs.has(selectedContact.profileUUID));
  const isPendingOutgoing = Boolean(selectedContact && unlockOverview?.pendingOutgoingProfileUUIDs.has(selectedContact.profileUUID));
  const hasUnlockedChat = Boolean(selectedContact && unlockedProfileUUIDs.has(selectedContact.profileUUID));
  const hasExistingMessages = Boolean(selectedConversation?.messages.length);
  const canWriteToChat = hasUnlockedChat || hasExistingMessages;
  const sharedContactInfo = selectedContact ? unlockOverview?.sharedContactInfoByProfileUUID.get(selectedContact.profileUUID) ?? null : null;
  const unlockedContactCount = unlockOverview?.unlockedProfileUUIDs.size ?? 0;
  const pendingContactCount = (unlockOverview?.pendingIncomingProfileUUIDs.size ?? 0) + (unlockOverview?.pendingOutgoingProfileUUIDs.size ?? 0);
  const lockedChatCount = Math.max(conversations.length - (currentProfile?.chatUnlockedProfileUUIDs.length ?? 0), 0);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    if (!selectedContact) {
      return;
    }

    setIsSending(true);
    setSendFeedback("");
    const result = await onSendMessage(selectedContact.profileUUID, draft);

    if (result) {
      setSendFeedback(result);
    } else {
      setDraft("");
    }

    setIsSending(false);
  }

  function handleDraftKeyDown(event: React.KeyboardEvent<HTMLTextAreaElement>) {
    if (event.key !== "Enter" || event.shiftKey) {
      return;
    }

    event.preventDefault();

    if (isSending || !draft.trim() || !canWriteToChat) {
      return;
    }

    void handleSubmit(event as unknown as FormEvent<HTMLFormElement>);
  }

  async function handleUnlockChat() {
    if (!selectedContact) {
      return;
    }

    setSendFeedback("");
    setIsSending(true);
    const result = await onUnlockChat(selectedContact);

    if (result === "purchased" || result === "alreadyUnlocked") {
      setOptimisticUnlockedProfileUUIDs((currentValue) => (currentValue.includes(selectedContact.profileUUID) ? currentValue : [...currentValue, selectedContact.profileUUID]));
    }

    setSendFeedback(unlockMessageForResult(result));
    setIsSending(false);
  }

  async function handleAcceptUnlock() {
    if (!selectedContact) {
      return;
    }

    setSendFeedback("");
    setIsSending(true);
    const result = await onAcceptUnlock(selectedContact);
    if (result === "unlocked") {
      setOptimisticUnlockedProfileUUIDs((currentValue) => (currentValue.includes(selectedContact.profileUUID) ? currentValue : [...currentValue, selectedContact.profileUUID]));
    }
    setSendFeedback(contactUnlockMessageForResult(result));
    setIsSending(false);
  }

  async function handleDeclineUnlock() {
    if (!selectedContact) {
      return;
    }

    setSendFeedback("");
    setIsSending(true);
    const result = await onDeclineUnlock(selectedContact);
    setSendFeedback(result ? "Kontaktanfrage abgelehnt." : "Die Kontaktanfrage konnte nicht abgelehnt werden.");
    setIsSending(false);
  }

  return (
    <section className="dashboard-card detail-card chat-section">
      <div className="section-heading">
        <div>
          <p className="section-kicker sky">Nachrichten</p>
          <h2>Chats</h2>
          <p>Alle laufenden Unterhaltungen, Chat-Freischaltungen und freigegebenen Kontaktdaten in einer klareren Dating-Ansicht.</p>
        </div>

        <div className="chat-header-actions">
          <div className="section-header-pill sky">{conversations.length} aktiv</div>
          <button className="secondary-button" onClick={() => void onRefresh()} type="button">
            Aktualisieren
          </button>
        </div>
      </div>

      {feedback ? <p className="feedback info">{feedback}</p> : null}
      {isLoading ? <p>Chats werden geladen...</p> : null}

      <div className="chat-status-strip">
        <article className="chat-status-card sky">
          <span>Aktive Gespräche</span>
          <strong>{conversations.length}</strong>
          <p>Direkt aus chat_messages geladen</p>
        </article>
        <article className="chat-status-card rose">
          <span>Freigegebene Kontakte</span>
          <strong>{unlockedContactCount}</strong>
          <p>Kontaktdaten nach beidseitiger Bestätigung</p>
        </article>
        <article className="chat-status-card sand">
          <span>Token verfügbar</span>
          <strong>{currentProfile?.tokenBalance ?? 0}</strong>
          <p>{pendingContactCount} Freigaben im Umlauf</p>
        </article>
      </div>

      <div className="chat-layout">
        <aside className="chat-list-shell">
          <div className="chat-list-topbar">
            <div>
              <strong>Gesprächsliste</strong>
              <p>{conversations.length > 0 ? "Wähle ein Match und springe direkt in den Verlauf." : "Noch keine aktiven Gespräche vorhanden."}</p>
            </div>
            <span className="chat-list-meta">{lockedChatCount} gesperrt</span>
          </div>

          <div className="chat-list">
            {visibleListContacts.length === 0 && !isLoading ? (
              <div className="chat-list-empty-card">
                <strong>Noch keine Chats</strong>
                <p>Freischaltungen erscheinen hier sofort mit Vorschau, Ort und letztem Verlauf.</p>
              </div>
            ) : null}
          {visibleListContacts.map((contact) => {
            const isActive = contact.profileUUID === selectedProfileUUID;
            const conversation = conversations.find((item) => item.contact.profileUUID === contact.profileUUID) ?? null;
            const hasPendingIncomingRequest = unlockOverview?.pendingIncomingProfileUUIDs.has(contact.profileUUID);
            const isContactUnlocked = unlockOverview?.unlockedProfileUUIDs.has(contact.profileUUID);

            return (
              <button
                className={isActive ? "chat-list-item active" : "chat-list-item"}
                key={contact.profileUUID}
                onClick={() => selectProfile(contact.profileUUID)}
                type="button"
              >
                <div className="chat-list-avatar">
                  {contact.profileImageUrl ? (
                    <NativeImage alt={`${contact.firstName || contact.name} Profilbild`} src={contact.profileImageUrl} />
                  ) : (
                    <span>{(contact.firstName || contact.name).slice(0, 1).toUpperCase()}</span>
                  )}
                </div>
                <div className="chat-list-copy">
                  <strong>{contact.firstName || contact.name}</strong>
                  <span>{hasPendingIncomingRequest ? "Kontaktanfrage eingegangen" : conversation?.lastMessage?.text || "Noch keine Nachricht"}</span>
                  <small>{contact.city || "Ort offen"}</small>
                </div>
                <div className="chat-list-badge">{hasPendingIncomingRequest ? "Anfrage" : isContactUnlocked || unlockedProfileUUIDs.has(contact.profileUUID) ? "Freigeschaltet" : "Neu"}</div>
              </button>
            );
          })}
          </div>
        </aside>

        <div className="chat-thread">
          {selectedContact ? (
            <>
              {!authEmailVerified ? <p className="feedback info">Chat-Verläufe bleiben sichtbar. Schreiben, Freischalten und Bestätigen ist erst nach bestätigter E-Mail möglich.</p> : null}
              <header className="chat-thread-header">
                <div className="chat-thread-profile">
                  <div className="chat-thread-avatar">
                    {selectedContact.profileImageUrl ? (
                      <NativeImage alt={`${selectedContact.firstName || selectedContact.name} Profilbild`} src={selectedContact.profileImageUrl} />
                    ) : (
                      <span>{(selectedContact.firstName || selectedContact.name).slice(0, 1).toUpperCase()}</span>
                    )}
                  </div>
                  <div>
                    <h3>{selectedContact.firstName || selectedContact.name}</h3>
                    <p>
                      {selectedContact.city || "Ort offen"} · {selectedContact.verificationStatus === "verified" ? "verifiziert" : "offen"}
                    </p>
                  </div>
                </div>

                <div className="chat-thread-meta">
                  <span className={hasUnlockedChat ? "chat-thread-chip open" : isPendingIncoming ? "chat-thread-chip contact" : "chat-thread-chip locked"}>{hasUnlockedChat ? "Chat freigeschaltet" : isPendingIncoming ? "Kontaktanfrage offen" : "2 Token erforderlich"}</span>
                  <span className={sharedContactInfo ? "chat-thread-chip contact" : "chat-thread-chip muted"}>{sharedContactInfo ? "Kontaktdaten sichtbar" : "Kontaktdaten gesperrt"}</span>
                </div>
              </header>

              {!hasUnlockedChat && isPendingIncoming ? (
                <div className="unlock-state-box rose-surface chat-contact-card">
                  <strong>Kontaktanfrage von {selectedContact.firstName || selectedContact.name}</strong>
                  <p>Bestätige die Kontaktdaten direkt hier im Chat. Danach ist der Chat sofort offen und die zusätzliche 2-Token-Chatfreigabe entfällt.</p>
                  <div className="chat-lock-actions">
                    <button className="secondary-button" disabled={!authEmailVerified || isSending} onClick={() => void handleDeclineUnlock()} type="button">
                      Ablehnen
                    </button>
                    {currentProfile && currentProfile.tokenBalance > 0 ? (
                      <button className="primary-button discovery-chat-button" disabled={!authEmailVerified || isSending} onClick={() => void handleAcceptUnlock()} type="button">
                        {isSending ? "Prüft..." : "Kontaktdaten bestaetigen - 1 Token"}
                      </button>
                    ) : (
                      <button className="primary-button discovery-chat-button" disabled={!authEmailVerified || isSending} onClick={onOpenTokenShop} type="button">
                        10 Token fuer 5,00 EUR kaufen
                      </button>
                    )}
                  </div>
                </div>
              ) : null}

              {!hasUnlockedChat && isPendingOutgoing ? (
                <div className="unlock-state-box sky-surface chat-contact-card">
                  <strong>Kontaktanfrage gesendet</strong>
                  <p>Warte auf die Bestätigung. Sobald die andere Seite annimmt, ist der Chat automatisch offen und es werden keine 2 zusätzlichen Token fällig.</p>
                </div>
              ) : null}

              {sharedContactInfo ? (
                <div className="unlock-state-box success-box sky-surface chat-contact-card">
                  <strong>Kontaktdaten freigegeben</strong>
                  {sharedContactInfo.email ? <p>E-Mail: {sharedContactInfo.email}</p> : null}
                  {sharedContactInfo.phoneNumber ? <p>Telefon: {sharedContactInfo.phoneNumber}</p> : null}
                </div>
              ) : null}

              <div className="chat-messages">
                {selectedConversation?.messages.map((message) => (
                  <article className={message.sender === "me" ? "chat-bubble me" : "chat-bubble other"} key={message.id}>
                    <p>{message.text}</p>
                    <span>{formatTime(message.timestamp)}</span>
                  </article>
                ))}
                {selectedConversation?.messages.length ? null : canWriteToChat ? (
                  <div className="chat-empty-state inline-empty-state modern-empty-state">
                    <strong>Starte die Unterhaltung</strong>
                    <p>Mit diesem Profil gibt es noch keinen Verlauf. Du kannst hier direkt die erste Nachricht senden.</p>
                  </div>
                ) : (
                  <div className="chat-lock-card">
                    <strong>Chat noch gesperrt</strong>
                    <p>Solange keine beidseitige Kontaktfreigabe vorliegt, kostet die erste Chatfreigabe einmalig 2 Token. Nach bestätigtem Kontaktdatenaustausch bleibt der Chat automatisch offen.</p>
                    <div className="chat-lock-actions">
                      {currentProfile && currentProfile.tokenBalance >= 2 ? (
                        <button className="primary-button discovery-chat-button" disabled={!authEmailVerified || isSending} onClick={() => void handleUnlockChat()} type="button">
                          {isSending ? "Prüft..." : "Chat fuer 2 Token"}
                        </button>
                      ) : (
                        <button className="primary-button discovery-chat-button" disabled={!authEmailVerified} onClick={onOpenTokenShop} type="button">
                          10 Token fuer 5,00 EUR kaufen
                        </button>
                      )}
                      <button className="secondary-button" disabled={!authEmailVerified} onClick={onOpenTokenShop} type="button">
                        Token kaufen
                      </button>
                    </div>
                    <p className="chat-lock-note">Aktueller Stand: {currentProfile?.tokenBalance ?? 0} Token. 10 Token kosten 5 €.</p>
                  </div>
                )}
              </div>

              {canWriteToChat ? (
                <form className="chat-compose" onSubmit={handleSubmit}>
                  <textarea
                    name="draft"
                    rows={3}
                    value={draft}
                    onChange={(event) => setDraft(event.target.value)}
                    onKeyDown={handleDraftKeyDown}
                    placeholder="Nachricht schreiben..."
                  />
                  <button className="primary-button" disabled={!authEmailVerified || isSending} type="submit">
                    {isSending ? "Sendet..." : "Senden"}
                  </button>
                </form>
              ) : null}

              {sendFeedback ? <p className="feedback error">{sendFeedback}</p> : null}
            </>
          ) : (
            <div className="chat-empty-state chat-stage-empty">
              <strong>Dein Chat-Bereich ist bereit</strong>
              <p>Wähle links ein bestehendes Gespräch aus oder öffne einen Kontakt aus der Suche, um den passenden Chat direkt anzuzeigen.</p>
            </div>
          )}
        </div>
      </div>
    </section>
  );
}