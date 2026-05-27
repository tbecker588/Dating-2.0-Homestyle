import { pb, pocketBaseErrorMessage } from "@/lib/pocketbase";
import { fetchOwnDatingProfile, type ContactMethodOption, type DatingProfileSummary, type PublicDatingProfile } from "@/lib/dating-profile";

type ContactUnlockSignal =
  | { kind: "requested"; email: string | null; phoneNumber: string | null }
  | { kind: "accepted"; email: string | null; phoneNumber: string | null }
  | { kind: "acceptedLegacy" }
  | { kind: "declined" };

type ContactUnlockEvent = {
  contactProfileUUID: string;
  signal: ContactUnlockSignal;
  isSentByCurrentUser: boolean;
  createdAt: number;
};

type RawRecord = Record<string, unknown>;

export type SharedContactInfo = {
  email: string | null;
  phoneNumber: string | null;
};

export type ContactUnlockOverview = {
  unlockedProfileUUIDs: Set<string>;
  chatUnlockedProfileUUIDs: Set<string>;
  pendingOutgoingProfileUUIDs: Set<string>;
  pendingIncomingProfileUUIDs: Set<string>;
  sharedContactInfoByProfileUUID: Map<string, SharedContactInfo>;
  tokenBalance: number;
};

export type ContactUnlockActionResult =
  | "requestSent"
  | "alreadyRequested"
  | "unlocked"
  | "noTokens"
  | "requiresEmailVerification"
  | "requiresVerification"
  | "syncFailed"
  | "missingContactData";

const prefixRequested = "[[CONTACT_REQUESTED]]";
const prefixAccepted = "[[CONTACT_ACCEPTED]]";
const prefixDeclined = "[[CONTACT_DECLINED]]";

function asText(value: unknown): string {
  return String(value ?? "");
}

function asNumber(value: unknown): number {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : 0;
}

function asStringArray(value: unknown): string[] {
  return Array.isArray(value) ? value.map((item) => asText(item)).filter(Boolean) : [];
}

function normalizedSharedContactInfo(profile: DatingProfileSummary): SharedContactInfo | null {
  const email = profile.privateEmail.trim().toLowerCase();
  const phoneNumber = profile.privatePhoneNumber.trim();
  const sharedContactInfo = {
    email: email.includes("@") && email.includes(".") ? email : null,
    phoneNumber: phoneNumber || null,
  } satisfies SharedContactInfo;

  return sharedContactInfo.email || sharedContactInfo.phoneNumber ? sharedContactInfo : null;
}

function parseTimestamp(rawValue: string): number {
  const parsed = Date.parse(rawValue);
  return Number.isFinite(parsed) ? parsed : 0;
}

function parseSignal(text: string): ContactUnlockSignal | null {
  if (text.startsWith(prefixRequested + "|")) {
    const components = text.split("|");
    if (components.length < 3) {
      return null;
    }

    return {
      kind: "requested",
      email: components[1] || null,
      phoneNumber: components.slice(2).join("|") || null,
    };
  }

  if (text === prefixRequested) {
    return { kind: "requested", email: null, phoneNumber: null };
  }

  if (text.startsWith(prefixAccepted + "|")) {
    const components = text.split("|");
    if (components.length < 3) {
      return null;
    }

    return {
      kind: "accepted",
      email: components[1] || null,
      phoneNumber: components.slice(2).join("|") || null,
    };
  }

  if (text === prefixAccepted) {
    return { kind: "acceptedLegacy" };
  }

  if (text === prefixDeclined) {
    return { kind: "declined" };
  }

  return null;
}

async function fetchProfileRecordByAuthUserId(authUserId: string): Promise<RawRecord> {
  const ownProfile = await fetchOwnDatingProfile(authUserId);

  if (!ownProfile?.id) {
    throw new Error("Dating2_0-Profil konnte fuer die Kontaktfreigabe nicht geladen werden.");
  }

  return (await pb.collection("Dating2_0").getOne(ownProfile.id)) as unknown as RawRecord;
}

async function patchUnlockSession(recordId: string, state: { tokenBalance: number; chatUnlockedProfileUUIDs: string[]; unlockedContactProfileUUIDs: string[]; pendingOutgoingContactProfileUUIDs: string[]; pendingIncomingContactProfileUUIDs: string[] }): Promise<void> {
  await pb.collection("Dating2_0").update(recordId, state);
}

function sortedValues(values: Iterable<string>): string[] {
  return Array.from(new Set(values)).filter(Boolean).sort();
}

function arraysEqual(left: string[], right: string[]): boolean {
  if (left.length !== right.length) {
    return false;
  }

  return left.every((value, index) => value === right[index]);
}

async function fetchEvents(currentAuthUserId: string): Promise<ContactUnlockEvent[]> {
  const result = await pb.collection("chat_messages").getList(1, 200, {
    filter: `senderAuthUserId=\"${currentAuthUserId}\" || receiverAuthUserId=\"${currentAuthUserId}\"`,
    sort: "created",
  });

  return result.items
    .map((record) => {
      const text = asText(record.text);
      const signal = parseSignal(text);
      if (!signal) {
        return null;
      }

      const senderAuthUserId = asText(record.senderAuthUserId);
      const contactProfileUUID = senderAuthUserId === currentAuthUserId ? asText(record.receiverProfileUUID) : asText(record.senderProfileUUID);
      if (!contactProfileUUID) {
        return null;
      }

      return {
        contactProfileUUID,
        signal,
        isSentByCurrentUser: senderAuthUserId === currentAuthUserId,
        createdAt: parseTimestamp(asText(record.created)),
      } satisfies ContactUnlockEvent;
    })
    .filter((event): event is ContactUnlockEvent => event !== null)
    .sort((left, right) => left.createdAt - right.createdAt);
}

function mergeEventOverview(profile: DatingProfileSummary, events: ContactUnlockEvent[]): ContactUnlockOverview {
  const unlockedProfileUUIDs = new Set(profile.unlockedContactProfileUUIDs);
  const chatUnlockedProfileUUIDs = new Set(profile.chatUnlockedProfileUUIDs);
  const pendingOutgoingProfileUUIDs = new Set(profile.pendingOutgoingContactProfileUUIDs);
  const pendingIncomingProfileUUIDs = new Set(profile.pendingIncomingContactProfileUUIDs);
  const sharedContactInfoByProfileUUID = new Map<string, SharedContactInfo>();
  let tokenBalance = profile.tokenBalance;

  for (const event of events) {
    switch (event.signal.kind) {
      case "requested": {
        if (!event.isSentByCurrentUser && !unlockedProfileUUIDs.has(event.contactProfileUUID)) {
          pendingIncomingProfileUUIDs.add(event.contactProfileUUID);
        }

        const sharedContactInfo = {
          email: event.signal.email,
          phoneNumber: event.signal.phoneNumber,
        } satisfies SharedContactInfo;

        if (!event.isSentByCurrentUser && (sharedContactInfo.email || sharedContactInfo.phoneNumber)) {
          sharedContactInfoByProfileUUID.set(event.contactProfileUUID, sharedContactInfo);
        }
        break;
      }

      case "accepted": {
        pendingIncomingProfileUUIDs.delete(event.contactProfileUUID);
        if (!event.isSentByCurrentUser) {
          pendingOutgoingProfileUUIDs.delete(event.contactProfileUUID);
          unlockedProfileUUIDs.add(event.contactProfileUUID);
          chatUnlockedProfileUUIDs.add(event.contactProfileUUID);
          const sharedContactInfo = {
            email: event.signal.email,
            phoneNumber: event.signal.phoneNumber,
          } satisfies SharedContactInfo;
          if (sharedContactInfo.email || sharedContactInfo.phoneNumber) {
            sharedContactInfoByProfileUUID.set(event.contactProfileUUID, sharedContactInfo);
          }
        }
        break;
      }

      case "acceptedLegacy": {
        pendingIncomingProfileUUIDs.delete(event.contactProfileUUID);
        if (!event.isSentByCurrentUser) {
          pendingOutgoingProfileUUIDs.delete(event.contactProfileUUID);
          unlockedProfileUUIDs.add(event.contactProfileUUID);
          chatUnlockedProfileUUIDs.add(event.contactProfileUUID);
        }
        break;
      }

      case "declined": {
        pendingIncomingProfileUUIDs.delete(event.contactProfileUUID);
        if (!event.isSentByCurrentUser) {
          if (pendingOutgoingProfileUUIDs.delete(event.contactProfileUUID)) {
            tokenBalance += 1;
          }
        }
        break;
      }
    }
  }

  for (const profileUUID of unlockedProfileUUIDs) {
    pendingIncomingProfileUUIDs.delete(profileUUID);
  }

  return {
    unlockedProfileUUIDs,
    chatUnlockedProfileUUIDs,
    pendingOutgoingProfileUUIDs,
    pendingIncomingProfileUUIDs,
    sharedContactInfoByProfileUUID,
    tokenBalance,
  };
}

export async function fetchContactUnlockOverview(profile: DatingProfileSummary): Promise<ContactUnlockOverview> {
  const ownRecord = await fetchProfileRecordByAuthUserId(profile.authUserId);
  const events = await fetchEvents(profile.authUserId);
  const currentUnlocked = sortedValues(asStringArray(ownRecord.unlockedContactProfileUUIDs));
  const currentChatUnlocked = sortedValues(asStringArray(ownRecord.chatUnlockedProfileUUIDs));
  const currentPendingOutgoing = sortedValues(asStringArray(ownRecord.pendingOutgoingContactProfileUUIDs));
  const currentPendingIncoming = sortedValues(asStringArray(ownRecord.pendingIncomingContactProfileUUIDs));
  const currentTokenBalance = asNumber(ownRecord.tokenBalance);
  const overview = mergeEventOverview(
    {
      ...profile,
      tokenBalance: currentTokenBalance,
      chatUnlockedProfileUUIDs: currentChatUnlocked,
      unlockedContactProfileUUIDs: currentUnlocked,
      pendingOutgoingContactProfileUUIDs: currentPendingOutgoing,
      pendingIncomingContactProfileUUIDs: currentPendingIncoming,
    },
    events,
  );

  const nextUnlocked = sortedValues(overview.unlockedProfileUUIDs);
  const nextChatUnlocked = sortedValues(overview.chatUnlockedProfileUUIDs);
  const nextPendingOutgoing = sortedValues(overview.pendingOutgoingProfileUUIDs);
  const nextPendingIncoming = sortedValues(overview.pendingIncomingProfileUUIDs);

  if (
    currentTokenBalance !== overview.tokenBalance
    || !arraysEqual(currentUnlocked, nextUnlocked)
    || !arraysEqual(currentChatUnlocked, nextChatUnlocked)
    || !arraysEqual(currentPendingOutgoing, nextPendingOutgoing)
    || !arraysEqual(currentPendingIncoming, nextPendingIncoming)
  ) {
    await patchUnlockSession(asText(ownRecord.id), {
      tokenBalance: overview.tokenBalance,
      chatUnlockedProfileUUIDs: nextChatUnlocked,
      unlockedContactProfileUUIDs: nextUnlocked,
      pendingOutgoingContactProfileUUIDs: nextPendingOutgoing,
      pendingIncomingContactProfileUUIDs: nextPendingIncoming,
    });
  }

  return overview;
}

export async function requestContactUnlock(profile: DatingProfileSummary, contact: PublicDatingProfile): Promise<ContactUnlockActionResult> {
  if (profile.unlockedContactProfileUUIDs.includes(contact.profileUUID)) {
    return "unlocked";
  }

  if (profile.pendingOutgoingContactProfileUUIDs.includes(contact.profileUUID)) {
    return "alreadyRequested";
  }

  if (profile.verificationStatus !== "verified" || contact.verificationStatus !== "verified") {
    return "requiresVerification";
  }

  if (profile.tokenBalance <= 0) {
    return "noTokens";
  }

  try {
    const ownRecord = await fetchProfileRecordByAuthUserId(profile.authUserId);

    const nextOwnPendingOutgoing = new Set(asStringArray(ownRecord.pendingOutgoingContactProfileUUIDs));
    nextOwnPendingOutgoing.add(contact.profileUUID);

    await patchUnlockSession(asText(ownRecord.id), {
      tokenBalance: Math.max(asNumber(ownRecord.tokenBalance) - 1, 0),
      chatUnlockedProfileUUIDs: asStringArray(ownRecord.chatUnlockedProfileUUIDs),
      unlockedContactProfileUUIDs: asStringArray(ownRecord.unlockedContactProfileUUIDs),
      pendingOutgoingContactProfileUUIDs: Array.from(nextOwnPendingOutgoing),
      pendingIncomingContactProfileUUIDs: asStringArray(ownRecord.pendingIncomingContactProfileUUIDs),
    });

    const ownSharedContactInfo = normalizedSharedContactInfo(profile);
    await pb.collection("chat_messages").create({
      conversationKey: [profile.profileUUID.toLowerCase(), contact.profileUUID.toLowerCase()].sort().join("__"),
      senderProfileUUID: profile.profileUUID,
      senderAuthUserId: profile.authUserId,
      receiverProfileUUID: contact.profileUUID,
      receiverAuthUserId: contact.authUserId,
      text: `${prefixRequested}|${ownSharedContactInfo?.email ?? ""}|${ownSharedContactInfo?.phoneNumber ?? ""}`,
    });

    return "requestSent";
  } catch {
    return "syncFailed";
  }
}

export async function acceptIncomingUnlock(profile: DatingProfileSummary, contact: PublicDatingProfile): Promise<ContactUnlockActionResult> {
  const ownSharedContactInfo = normalizedSharedContactInfo(profile);
  if (!ownSharedContactInfo) {
    return "missingContactData";
  }

  if (profile.verificationStatus !== "verified" || contact.verificationStatus !== "verified") {
    return "requiresVerification";
  }

  if (profile.tokenBalance <= 0) {
    return "noTokens";
  }

  try {
    const ownRecord = await fetchProfileRecordByAuthUserId(profile.authUserId);

    const nextOwnUnlocked = new Set(asStringArray(ownRecord.unlockedContactProfileUUIDs));
    const nextOwnChatUnlocked = new Set(asStringArray(ownRecord.chatUnlockedProfileUUIDs));
    const nextOwnIncoming = new Set(asStringArray(ownRecord.pendingIncomingContactProfileUUIDs));

    nextOwnUnlocked.add(contact.profileUUID);
    nextOwnChatUnlocked.add(contact.profileUUID);
    nextOwnIncoming.delete(contact.profileUUID);

    const preferredContact: ContactMethodOption = ownSharedContactInfo.phoneNumber ? "phone" : "email";

    await pb.collection("Dating2_0").update(asText(ownRecord.id), {
      tokenBalance: Math.max(asNumber(ownRecord.tokenBalance) - 1, 0),
      chatUnlockedProfileUUIDs: Array.from(nextOwnChatUnlocked),
      unlockedContactProfileUUIDs: Array.from(nextOwnUnlocked),
      pendingOutgoingContactProfileUUIDs: asStringArray(ownRecord.pendingOutgoingContactProfileUUIDs),
      pendingIncomingContactProfileUUIDs: Array.from(nextOwnIncoming),
      privatePreferredContact: preferredContact,
    });

    await pb.collection("chat_messages").create({
      conversationKey: [profile.profileUUID.toLowerCase(), contact.profileUUID.toLowerCase()].sort().join("__"),
      senderProfileUUID: profile.profileUUID,
      senderAuthUserId: profile.authUserId,
      receiverProfileUUID: contact.profileUUID,
      receiverAuthUserId: contact.authUserId,
      text: `${prefixAccepted}|${ownSharedContactInfo.email ?? ""}|${ownSharedContactInfo.phoneNumber ?? ""}`,
    });

    return "unlocked";
  } catch {
    return "syncFailed";
  }
}

export async function declineIncomingUnlock(profile: DatingProfileSummary, contact: PublicDatingProfile): Promise<boolean> {
  try {
    const ownRecord = await fetchProfileRecordByAuthUserId(profile.authUserId);

    const nextOwnIncoming = new Set(asStringArray(ownRecord.pendingIncomingContactProfileUUIDs));
    nextOwnIncoming.delete(contact.profileUUID);

    await patchUnlockSession(asText(ownRecord.id), {
      tokenBalance: asNumber(ownRecord.tokenBalance),
      chatUnlockedProfileUUIDs: asStringArray(ownRecord.chatUnlockedProfileUUIDs),
      unlockedContactProfileUUIDs: asStringArray(ownRecord.unlockedContactProfileUUIDs),
      pendingOutgoingContactProfileUUIDs: asStringArray(ownRecord.pendingOutgoingContactProfileUUIDs),
      pendingIncomingContactProfileUUIDs: Array.from(nextOwnIncoming),
    });

    await pb.collection("chat_messages").create({
      conversationKey: [profile.profileUUID.toLowerCase(), contact.profileUUID.toLowerCase()].sort().join("__"),
      senderProfileUUID: profile.profileUUID,
      senderAuthUserId: profile.authUserId,
      receiverProfileUUID: contact.profileUUID,
      receiverAuthUserId: contact.authUserId,
      text: prefixDeclined,
    });

    return true;
  } catch {
    return false;
  }
}

export function userFacingContactUnlockErrorMessage(error: unknown): string {
  return pocketBaseErrorMessage(error, "Kontaktfreigabe konnte gerade nicht geladen werden.");
}