import { fetchProfilesByProfileUUIDs, type PublicDatingProfile } from "@/lib/dating-profile";
import { pb, pocketBaseErrorMessage } from "@/lib/pocketbase";

type RawChatMessageRecord = {
  id?: string;
  senderProfileUUID?: string;
  senderAuthUserId?: string;
  receiverProfileUUID?: string;
  receiverAuthUserId?: string;
  text?: string;
  created?: string;
};

export type ChatMessage = {
  id: string;
  sender: "me" | "other";
  text: string;
  timestamp: string;
  createdAt: number;
  contactProfileUUID: string;
};

export type ChatConversation = {
  contact: PublicDatingProfile;
  messages: ChatMessage[];
  lastMessage: ChatMessage | null;
};

const systemPrefixes = ["[[CONTACT_REQUESTED]]", "[[CONTACT_ACCEPTED]]", "[[CONTACT_DECLINED]]"];

function isSystemMessage(text: string): boolean {
  return systemPrefixes.some((prefix) => text.startsWith(prefix));
}

function parseTimestamp(rawValue: string): number {
  const parsed = Date.parse(rawValue);
  return Number.isFinite(parsed) ? parsed : 0;
}

function formatConversation(messages: ChatMessage[], contactsByProfileUUID: Map<string, PublicDatingProfile>): ChatConversation[] {
  const grouped = new Map<string, ChatMessage[]>();

  for (const message of messages) {
    const bucket = grouped.get(message.contactProfileUUID) ?? [];
    bucket.push(message);
    grouped.set(message.contactProfileUUID, bucket);
  }

  return Array.from(grouped.entries())
    .map(([contactProfileUUID, contactMessages]) => {
      const contact = contactsByProfileUUID.get(contactProfileUUID);

      if (!contact) {
        return null;
      }

      const sortedMessages = [...contactMessages].sort((left, right) => left.createdAt - right.createdAt);
      return {
        contact,
        messages: sortedMessages,
        lastMessage: sortedMessages.at(-1) ?? null,
      } satisfies ChatConversation;
    })
    .filter((conversation): conversation is ChatConversation => conversation !== null)
    .sort((left, right) => (right.lastMessage?.createdAt ?? 0) - (left.lastMessage?.createdAt ?? 0));
}

export async function fetchChatConversations(ownProfileUUID: string, currentAuthUserId: string, surfacedProfileUUIDs: string[] = []): Promise<ChatConversation[]> {
  const result = await pb.collection("chat_messages").getList(1, 200, {
    filter: `senderAuthUserId=\"${currentAuthUserId}\" || receiverAuthUserId=\"${currentAuthUserId}\"`,
    sort: "created",
  });

  const messages = result.items
    .map((record) => {
      const item = record as RawChatMessageRecord;
      const text = String(item.text ?? "");

      if (!text || isSystemMessage(text)) {
        return null;
      }

      const senderAuthUserId = String(item.senderAuthUserId ?? "");
      const senderProfileUUID = String(item.senderProfileUUID ?? "");
      const receiverProfileUUID = String(item.receiverProfileUUID ?? "");
      const contactProfileUUID = senderAuthUserId === currentAuthUserId ? receiverProfileUUID : senderProfileUUID;

      if (!contactProfileUUID || contactProfileUUID === ownProfileUUID) {
        return null;
      }

      const timestamp = String(item.created ?? "");

      return {
        id: String(item.id ?? crypto.randomUUID()),
        sender: senderAuthUserId === currentAuthUserId ? "me" : "other",
        text,
        timestamp,
        createdAt: parseTimestamp(timestamp),
        contactProfileUUID,
      } satisfies ChatMessage;
    })
    .filter((message): message is ChatMessage => message !== null);

  const partnerUUIDs = Array.from(new Set([...messages.map((message) => message.contactProfileUUID), ...surfacedProfileUUIDs]));
  const contacts = await fetchProfilesByProfileUUIDs(partnerUUIDs, currentAuthUserId);
  const contactsByProfileUUID = new Map(contacts.map((contact) => [contact.profileUUID, contact]));

  for (const contact of contacts) {
    if (!groupedHasConversation(messages, contact.profileUUID)) {
      messages.push({
        id: `unlocked-${contact.profileUUID}`,
        sender: "me",
        text: "",
        timestamp: "",
        createdAt: 0,
        contactProfileUUID: contact.profileUUID,
      });
    }
  }

  return formatConversation(messages, contactsByProfileUUID);
}

function groupedHasConversation(messages: ChatMessage[], contactProfileUUID: string): boolean {
  return messages.some((message) => message.contactProfileUUID === contactProfileUUID);
}

export async function sendChatMessage(text: string, ownProfileUUID: string, currentAuthUserId: string, contact: PublicDatingProfile): Promise<void> {
  const normalizedText = text.trim();

  if (!normalizedText) {
    return;
  }

  const conversationKey = [ownProfileUUID.toLowerCase(), contact.profileUUID.toLowerCase()].sort().join("__");

  await pb.collection("chat_messages").create({
    conversationKey,
    senderProfileUUID: ownProfileUUID,
    senderAuthUserId: currentAuthUserId,
    receiverProfileUUID: contact.profileUUID,
    receiverAuthUserId: contact.authUserId,
    text: normalizedText,
  });
}

export function userFacingChatErrorMessage(error: unknown): string {
  return pocketBaseErrorMessage(error, "Chat konnte gerade nicht geladen werden.");
}