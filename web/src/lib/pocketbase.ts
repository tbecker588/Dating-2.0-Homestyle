import PocketBase from "pocketbase";

const pocketBaseUrl =
  process.env.NEXT_PUBLIC_POCKETBASE_URL ?? "https://dating-api.tobede.com";

export const pb = new PocketBase(pocketBaseUrl);

type PocketBaseAuthRecord = {
  id: string;
  email: string;
  verified?: boolean;
};

type PocketBaseAuthResponse = {
  token: string;
  record: PocketBaseAuthRecord;
};

if (typeof window !== "undefined") {
  pb.autoCancellation(false);
}

export function normalizeAuthEmail(value: string): string {
  return value.trim().toLowerCase();
}

export async function loginWithPocketBaseUser(email: string, password: string): Promise<void> {
  const response = await fetch(`${pocketBaseUrl.replace(/\/$/, "")}/api/collections/users/auth-with-password`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      identity: email,
      password,
    }),
  });

  const data = await response.json().catch(() => null) as PocketBaseAuthResponse | { message?: string } | null;

  if (!response.ok) {
    throw {
      message: typeof data === "object" && data !== null && "message" in data ? String(data.message ?? "") : `PocketBase-Fehler (HTTP ${response.status}).`,
      response: data,
      status: response.status,
    };
  }

  if (!data || typeof data !== "object" || !("token" in data) || !("record" in data)) {
    throw new Error("PocketBase hat unerwartet geantwortet.");
  }

  pb.authStore.save(data.token, data.record as any);
}

export async function requestPocketBaseVerification(email: string): Promise<void> {
  const response = await fetch(`${pocketBaseUrl.replace(/\/$/, "")}/api/collections/users/request-verification`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      email: normalizeAuthEmail(email),
    }),
  });

  const data = await response.json().catch(() => null) as { message?: string } | null;
  if (!response.ok) {
    throw {
      message: typeof data?.message === "string" && data.message.trim() ? data.message.trim() : `PocketBase-Fehler (HTTP ${response.status}).`,
      response: data,
      status: response.status,
    };
  }
}

export async function requestPocketBasePasswordReset(email: string): Promise<void> {
  const response = await fetch(`${pocketBaseUrl.replace(/\/$/, "")}/api/collections/users/request-password-reset`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      email: normalizeAuthEmail(email),
    }),
  });

  const data = await response.json().catch(() => null) as { message?: string } | null;
  if (!response.ok) {
    throw {
      message: typeof data?.message === "string" && data.message.trim() ? data.message.trim() : `PocketBase-Fehler (HTTP ${response.status}).`,
      response: data,
      status: response.status,
    };
  }
}

export async function confirmPocketBasePasswordReset(token: string, password: string, passwordConfirm: string): Promise<void> {
  const response = await fetch(`${pocketBaseUrl.replace(/\/$/, "")}/api/collections/users/confirm-password-reset`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      token: String(token ?? "").trim(),
      password,
      passwordConfirm,
    }),
  });

  const data = await response.json().catch(() => null) as { message?: string } | null;
  if (!response.ok) {
    throw {
      message: typeof data?.message === "string" && data.message.trim() ? data.message.trim() : `PocketBase-Fehler (HTTP ${response.status}).`,
      response: data,
      status: response.status,
    };
  }
}

export function pocketBaseAuthIsVerified(): boolean {
  const record = pb.authStore.record as PocketBaseAuthRecord | null;
  return Boolean(record?.verified);
}

export function pocketBaseErrorMessage(error: unknown, fallback: string): string {
  if (typeof error === "object" && error !== null && "response" in error) {
    const response = (error as { response?: { message?: unknown } }).response;
    const responseMessage = String(response?.message ?? "").trim();

    if (responseMessage.includes("Failed to authenticate")) {
      return "Anmeldung fehlgeschlagen. Bitte prüfe E-Mail und Passwort genau. Falls die iPhone-App nur noch eine alte Sitzung verwendet, melde Dich dort einmal ab und wieder an. Für die Web-App gilt der aktuelle users-Account auf dating-api.tobede.com.";
    }
  }

  if (typeof error === "object" && error !== null && "message" in error) {
    const message = String(error.message).trim();
    if (message.length > 0) {
      if (message.includes("Failed to authenticate")) {
        return "Anmeldung fehlgeschlagen. Bitte prüfe E-Mail und Passwort genau. Falls die iPhone-App nur noch eine alte Sitzung verwendet, melde Dich dort einmal ab und wieder an. Für die Web-App gilt der aktuelle users-Account auf dating-api.tobede.com.";
      }

      return message;
    }
  }

  return fallback;
}

export function pocketBaseFileUrl(collectionName: string, recordId: string, fileName: string): string {
  const normalizedFileName = String(fileName || "").trim();

  if (!collectionName || !recordId || !normalizedFileName) {
    return "";
  }

  const baseUrl = pocketBaseUrl.replace(/\/$/, "");
  return `${baseUrl}/api/files/${encodeURIComponent(collectionName)}/${encodeURIComponent(recordId)}/${encodeURIComponent(normalizedFileName)}`;
}