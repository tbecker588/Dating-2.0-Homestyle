import { pb, pocketBaseErrorMessage } from "@/lib/pocketbase";
import type { DatingProfileSummary } from "@/lib/dating-profile";

export type VerificationFormFiles = {
  front: File | null;
  back: File | null;
  hologram: File | null;
  selfie: File | null;
};

const verificationAllowedMimeTypes = new Set(["image/jpeg", "image/png", "image/apng", "image/vnd.mozilla.apng"]);
const verificationAllowedExtensions = [".jpg", ".jpeg", ".png", ".apng"];

export const verificationUploadAccept = ".jpg,.jpeg,.png,.apng,image/jpeg,image/png,image/apng";

export function hasCompleteVerificationFiles(files: VerificationFormFiles): boolean {
  return Boolean(files.front && files.back && files.hologram && files.selfie);
}

export function hasAnyVerificationFiles(files: VerificationFormFiles): boolean {
  return Boolean(files.front || files.back || files.hologram || files.selfie);
}

function isSupportedVerificationFile(file: File): boolean {
  const normalizedType = file.type.trim().toLowerCase();
  if (normalizedType) {
    return verificationAllowedMimeTypes.has(normalizedType);
  }

  const normalizedName = file.name.trim().toLowerCase();
  return verificationAllowedExtensions.some((extension) => normalizedName.endsWith(extension));
}

export function validateVerificationFiles(files: VerificationFormFiles): string | null {
  for (const file of Object.values(files)) {
    if (file && !isSupportedVerificationFile(file)) {
      return "Die Sofort-Verifizierung akzeptiert aktuell nur JPG oder PNG. iPhone-Bilder aus Fotos bitte vorher als JPG oder PNG teilen/exportieren.";
    }
  }

  return null;
}

export async function submitVerification(profile: DatingProfileSummary, files: VerificationFormFiles): Promise<void> {
  const validationMessage = validateVerificationFiles(files);
  if (validationMessage) {
    throw new Error(validationMessage);
  }

  if (!hasCompleteVerificationFiles(files)) {
    throw new Error("Bitte lade Vorderseite, Rueckseite, Hologramm und Selfie hoch.");
  }

  const formData = new FormData();
  const submittedAt = new Date().toISOString();

  formData.set("verificationStatus", "verified");
  formData.set("verificationSubmittedAt", submittedAt);
  formData.set("verificationPrecheckSummary", "Web-Upload eingereicht");
  formData.set("verificationPrecheckDetails", "Verifizierungsunterlagen wurden ueber app.tobede.com hochgeladen.");
  formData.set("verificationFrontImage", files.front as File);
  formData.set("verificationBackImage", files.back as File);
  formData.set("verificationHologramImage", files.hologram as File);
  formData.set("verificationSelfieImage", files.selfie as File);

  await pb.collection("Dating2_0").update(profile.id, formData);
}

export function userFacingVerificationErrorMessage(error: unknown): string {
  return pocketBaseErrorMessage(error, "Verifizierung konnte gerade nicht hochgeladen werden.");
}