import { pb, pocketBaseErrorMessage } from "@/lib/pocketbase";
import type { DatingProfileSummary, PublicDatingProfile } from "@/lib/dating-profile";

export type ChatUnlockPurchaseResult = "purchased" | "alreadyUnlocked" | "noTokens" | "requiresEmailVerification" | "syncFailed";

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

export async function purchaseChatUnlock(profile: DatingProfileSummary, contact: PublicDatingProfile): Promise<ChatUnlockPurchaseResult> {
  if (profile.chatUnlockedProfileUUIDs.includes(contact.profileUUID) || profile.unlockedContactProfileUUIDs.includes(contact.profileUUID)) {
    return "alreadyUnlocked";
  }

  if (profile.tokenBalance < 2) {
    return "noTokens";
  }

  try {
    const ownRecord = await pb.collection("Dating2_0").getFirstListItem(`authUserId=\"${profile.authUserId}\"`);
    const nextUnlockedChats = new Set(asStringArray(ownRecord.chatUnlockedProfileUUIDs));
    nextUnlockedChats.add(contact.profileUUID);

    await pb.collection("Dating2_0").update(asText(ownRecord.id), {
      tokenBalance: Math.max(asNumber(ownRecord.tokenBalance) - 2, 0),
      chatUnlockedProfileUUIDs: Array.from(nextUnlockedChats),
      unlockedContactProfileUUIDs: asStringArray(ownRecord.unlockedContactProfileUUIDs),
      pendingOutgoingContactProfileUUIDs: asStringArray(ownRecord.pendingOutgoingContactProfileUUIDs),
      pendingIncomingContactProfileUUIDs: asStringArray(ownRecord.pendingIncomingContactProfileUUIDs),
    });

    return "purchased";
  } catch {
    return "syncFailed";
  }
}

export function userFacingChatUnlockErrorMessage(error: unknown): string {
  return pocketBaseErrorMessage(error, "Chatfreigabe konnte gerade nicht gekauft werden.");
}