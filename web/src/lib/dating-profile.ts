import { pb, pocketBaseErrorMessage, pocketBaseFileUrl } from "@/lib/pocketbase";

export const genderOptions = ["female", "male", "diverse"] as const;
export const contactMethodOptions = ["none", "email", "phone", "whatsapp", "imessage"] as const;
export const searchingForOptions = ["Beziehung", "Lockere Partnerschaft", "Freundschaftlich, vielleicht mehr"] as const;
export const hobbyOptions = [
  { value: "reisen", label: "Reisen" },
  { value: "sport", label: "Sport" },
  { value: "kochen", label: "Kochen" },
  { value: "musik", label: "Musik" },
  { value: "lesen", label: "Lesen" },
  { value: "gaming", label: "Gaming" },
  { value: "fotografie", label: "Fotografie" },
  { value: "kunst", label: "Kunst" },
  { value: "wandern", label: "Wandern" },
  { value: "kino", label: "Kino" },
  { value: "tauchen", label: "Tauchen" },
  { value: "angeln", label: "Angeln" },
  { value: "fussball", label: "Fussball" },
  { value: "fernsehen", label: "Fernsehen" },
  { value: "yoga", label: "Yoga" },
  { value: "laufen", label: "Laufen" },
  { value: "radfahren", label: "Radfahren" },
  { value: "schwimmen", label: "Schwimmen" },
  { value: "klettern", label: "Klettern" },
  { value: "tanzen", label: "Tanzen" },
  { value: "zeichnen", label: "Zeichnen" },
  { value: "schreiben", label: "Schreiben" },
  { value: "gartenarbeit", label: "Gartenarbeit" },
  { value: "backen", label: "Backen" },
  { value: "theater", label: "Theater" },
  { value: "podcasts", label: "Podcasts" },
  { value: "camping", label: "Camping" },
  { value: "skifahren", label: "Skifahren" },
  { value: "mode", label: "Mode" },
  { value: "ehrenamt", label: "Ehrenamt" },
  { value: "sprachen", label: "Sprachen" },
  { value: "handwerken", label: "Handwerken" },
  { value: "autos", label: "Autos" },
  { value: "sammeln", label: "Sammeln" },
  { value: "science", label: "Science" },
  { value: "meditation", label: "Meditation" },
  { value: "brettspiele", label: "Brettspiele" },
  { value: "eSport", label: "E-Sport" },
  { value: "astrologie", label: "Astrologie" },
  { value: "tiere", label: "Tiere" },
] as const;
export const personalityTraitOptions = [
  { value: "empathisch", label: "Empathisch" },
  { value: "humorvoll", label: "Humorvoll" },
  { value: "loyal", label: "Loyal" },
  { value: "abenteuerlustig", label: "Abenteuerlustig" },
  { value: "kreativ", label: "Kreativ" },
  { value: "ruhig", label: "Ruhig" },
  { value: "kommunikativ", label: "Kommunikativ" },
  { value: "spontan", label: "Spontan" },
  { value: "zielstrebig", label: "Zielstrebig" },
  { value: "romantisch", label: "Romantisch" },
  { value: "reflektiert", label: "Reflektiert" },
  { value: "familienmensch", label: "Familienmensch" },
  { value: "tierlieb", label: "Tierlieb" },
  { value: "sportlich", label: "Sportlich" },
  { value: "geduldig", label: "Geduldig" },
  { value: "ehrlich", label: "Ehrlich" },
  { value: "neugierig", label: "Neugierig" },
  { value: "zuverlaessig", label: "Zuverlaessig" },
  { value: "tiefgruendig", label: "Tiefgruendig" },
  { value: "positiv", label: "Positiv" },
] as const;

export type GenderOption = (typeof genderOptions)[number];
export type ContactMethodOption = (typeof contactMethodOptions)[number];
export type ProfileImageSlot = "publicProfileImage" | "profileImage" | "avatarImage";
export type ProfileImageSlotMap = Record<ProfileImageSlot, string>;
export type ProfileLocation = {
  latitude: number;
  longitude: number;
};

const profileImageSlotOrder: ProfileImageSlot[] = ["publicProfileImage", "profileImage", "avatarImage"];
const privateProfileCollection = "Dating2_0";
const publicProfileCollection = "Dating2_0_public";
const emptyProfileImageSlotMap: ProfileImageSlotMap = {
  publicProfileImage: "",
  profileImage: "",
  avatarImage: "",
};

export type DatingProfileSummary = {
  id: string;
  authUserId: string;
  profileUUID: string;
  name: string;
  firstName: string;
  lastName: string;
  privateBirthDate: string;
  privateBirthPlace: string;
  city: string;
  age: number;
  heightCm: number;
  weightKg: number;
  gender: GenderOption;
  seekingGender: GenderOption;
  verificationStatus: string;
  tokenBalance: number;
  privateEmail: string;
  privatePhoneNumber: string;
  privatePostalCode: string;
  privateStreetAndHouseNumber: string;
  privatePreferredContact: ContactMethodOption;
  searchingFor: string;
  bio: string;
  occupation: string;
  hobbies: string[];
  personalityTraits: string[];
  localPhotoCount: number;
  profileImageUrl: string;
  profileImageUrls: string[];
  profileImageSlots: ProfileImageSlotMap;
  locationLatitude?: number;
  locationLongitude?: number;
  chatUnlockedProfileUUIDs: string[];
  unlockedContactProfileUUIDs: string[];
  pendingOutgoingContactProfileUUIDs: string[];
  pendingIncomingContactProfileUUIDs: string[];
  hasChildren?: boolean;
};

export type PublicDatingProfile = {
  id: string;
  profileUUID: string;
  authUserId: string;
  name: string;
  firstName: string;
  age: number;
  heightCm: number;
  weightKg: number;
  city: string;
  gender: GenderOption;
  seekingGender: GenderOption;
  searchingFor: string;
  bio: string;
  occupation: string;
  hobbies: string[];
  personalityTraits: string[];
  photoSystemName: string;
  localPhotoCount: number;
  profileImageUrl: string;
  profileImageUrls: string[];
  locationLatitude?: number;
  locationLongitude?: number;
  verificationStatus: string;
  distanceKm: number;
  hasChildren?: boolean;
};

export type DatingProfileFormValues = {
  displayName: string;
  firstName: string;
  lastName: string;
  hasChildren?: boolean;
  privateBirthDate: string;
  privateBirthPlace: string;
  privateEmail: string;
  privatePhoneNumber: string;
  privatePostalCode: string;
  privateStreet: string;
  privateHouseNumber: string;
  privateStreetAndHouseNumber: string;
  age: string;
  heightCm: string;
  weightKg: string;
  city: string;
  gender: GenderOption;
  seekingGender: GenderOption;
  searchingFor: string;
  bio: string;
  occupation: string;
  hobbies: string[];
  personalityTraits: string[];
  privatePreferredContact: ContactMethodOption;
  profileImageUrl: string;
  profileImageUrls: string[];
  profileImageSlots: ProfileImageSlotMap;
};

const defaultPrivateContact: ContactMethodOption = "none";
const defaultGender: GenderOption = "female";
const defaultBirthDate = (() => {
  const date = new Date();
  date.setFullYear(date.getFullYear() - 30);
  return isoDateOnly(date);
})();

export const emptyDatingProfileFormValues: DatingProfileFormValues = {
  displayName: "",
  firstName: "",
  lastName: "",
  privateBirthDate: defaultBirthDate,
  privateBirthPlace: "",
  hasChildren: undefined,
  privateEmail: "",
  privatePhoneNumber: "",
  privatePostalCode: "",
  privateStreet: "",
  privateHouseNumber: "",
  privateStreetAndHouseNumber: "",
  age: "30",
  heightCm: "170",
  weightKg: "70",
  city: "",
  gender: defaultGender,
  seekingGender: "male",
  searchingFor: "Beziehung",
  bio: "",
  occupation: "",
  hobbies: [],
  personalityTraits: [],
  privatePreferredContact: defaultPrivateContact,
  profileImageUrl: "",
  profileImageUrls: [],
  profileImageSlots: { ...emptyProfileImageSlotMap },
};

function isGenderOption(value: string): value is GenderOption {
  return genderOptions.includes(value as GenderOption);
}

function isContactMethodOption(value: string): value is ContactMethodOption {
  return contactMethodOptions.includes(value as ContactMethodOption);
}

function asText(value: unknown): string {
  return String(value ?? "");
}

function asNumber(value: unknown, fallback: number): number {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : fallback;
}

function asOptionalNumber(value: unknown): number | undefined {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : undefined;
}

function asOptionalBoolean(value: unknown): boolean | undefined {
  return typeof value === "boolean" ? value : undefined;
}

function asGender(value: unknown, fallback: GenderOption): GenderOption {
  const raw = asText(value);
  return isGenderOption(raw) ? raw : fallback;
}

function asContactMethod(value: unknown, fallback: ContactMethodOption): ContactMethodOption {
  const raw = asText(value);
  return isContactMethodOption(raw) ? raw : fallback;
}

function isoDateOnly(date: Date): string {
  return date.toISOString().slice(0, 10);
}

function latestAllowedBirthDate(minimumAge = 15): string {
  const date = new Date();
  date.setFullYear(date.getFullYear() - minimumAge);
  return isoDateOnly(date);
}

function ageFromBirthDate(value: string, fallback = 30): number {
  const birthDate = new Date(`${value}T00:00:00`);
  if (Number.isNaN(birthDate.getTime())) {
    return fallback;
  }

  const today = new Date();
  let age = today.getFullYear() - birthDate.getFullYear();
  const hadBirthdayThisYear = today.getMonth() > birthDate.getMonth()
    || (today.getMonth() === birthDate.getMonth() && today.getDate() >= birthDate.getDate());

  if (!hadBirthdayThisYear) {
    age -= 1;
  }

  return age;
}

function normalizeMultiSelect(values: string[]): string[] {
  return Array.from(new Set(values.map((value) => value.trim()).filter(Boolean))).slice(0, 6);
}

function splitStreetAndHouseNumber(value: string): { privateStreet: string; privateHouseNumber: string } {
  const raw = value.trim();
  if (!raw) {
    return { privateStreet: "", privateHouseNumber: "" };
  }

  const match = raw.match(/^(.*?)(?:\s+)(\d+[\w\-/]*)$/);
  if (!match) {
    return { privateStreet: raw, privateHouseNumber: "" };
  }

  return {
    privateStreet: match[1].trim(),
    privateHouseNumber: match[2].trim(),
  };
}

function combineStreetAndHouseNumber(privateStreet: string, privateHouseNumber: string): string {
  const street = privateStreet.trim();
  const houseNumber = privateHouseNumber.trim();

  if (!street) {
    return houseNumber;
  }

  if (!houseNumber) {
    return street;
  }

  return `${street} ${houseNumber}`;
}

async function waitForOwnProfile(authUserId: string, maxAttempts = 4): Promise<DatingProfileSummary | null> {
  for (let attempt = 0; attempt < maxAttempts; attempt += 1) {
    const profile = await fetchOwnDatingProfile(authUserId);
    if (profile) {
      return profile;
    }

    if (attempt < maxAttempts - 1) {
      await new Promise((resolve) => window.setTimeout(resolve, 250));
    }
  }

  return null;
}

function firstUploadedFile(value: unknown): string {
  if (Array.isArray(value)) {
    return value.map((item) => asText(item)).find(Boolean) ?? "";
  }

  return asText(value);
}

function recordFileUrl(collectionName: string, recordId: string, value: unknown): string {
  const fileName = firstUploadedFile(value);
  return fileName ? pocketBaseFileUrl(collectionName, recordId, fileName) : "";
}

function profileImageSlotsFromRecord(record: Record<string, unknown>, collectionName: string): ProfileImageSlotMap {
  const recordId = asText(record.id);

  return {
    publicProfileImage: recordFileUrl(collectionName, recordId, record.publicProfileImage),
    profileImage: recordFileUrl(collectionName, recordId, record.profileImage),
    avatarImage: recordFileUrl(collectionName, recordId, record.avatarImage),
  };
}

function profileImageUrlsFromSlots(slots: ProfileImageSlotMap): string[] {
  return profileImageSlotOrder.map((slot) => slots[slot]).filter(Boolean);
}

function publicProfilePayload(profile: DatingProfileSummary | DatingProfileFormValues, authUserId: string, profileUUID: string, localPhotoCount: number, verificationStatus: string, location?: ProfileLocation): Record<string, unknown> {
  const name = "displayName" in profile
    ? profile.displayName.trim() || profile.firstName.trim() || "ToBeDe Mitglied"
    : profile.name.trim() || profile.firstName.trim() || "ToBeDe Mitglied";
  const age = "displayName" in profile
    ? ageFromBirthDate(profile.privateBirthDate, asNumber(profile.age, 30))
    : ageFromBirthDate(profile.privateBirthDate || defaultBirthDate, profile.age);
  const hasChildren = "hasChildren" in profile && typeof profile.hasChildren === "boolean" ? profile.hasChildren : undefined;

  return {
    authUserId,
    profileUUID,
    accountStatus: "active",
    name,
    firstName: profile.firstName.trim(),
    age: Math.max(15, age),
    city: profile.city.trim(),
    heightCm: Math.max(120, asNumber(profile.heightCm, 170)),
    weightKg: Math.max(35, asNumber(profile.weightKg, 70)),
    ...(typeof hasChildren === "boolean" ? { hasChildren } : {}),
    gender: profile.gender,
    seekingGender: profile.seekingGender,
    searchingFor: profile.searchingFor.trim(),
    bio: profile.bio.trim(),
    interests: [],
    hobbies: normalizeMultiSelect(profile.hobbies),
    personalityTraits: normalizeMultiSelect(profile.personalityTraits),
    occupation: profile.occupation.trim(),
    photoSystemName: "person.crop.square.fill",
    localPhotoCount,
    hasConfirmedNoAIImages: false,
    verificationStatus,
    distanceKm: 0,
    locationLatitude: location?.latitude,
    locationLongitude: location?.longitude,
  };
}

async function fetchMaybeFirstPublicProfileRecord(filter: string): Promise<Record<string, unknown> | null> {
  try {
    return (await pb.collection(publicProfileCollection).getFirstListItem(filter)) as unknown as Record<string, unknown>;
  } catch {
    return null;
  }
}

async function upsertPublicProfileRecord(payload: Record<string, unknown>, authUserId: string): Promise<void> {
  const existingRecord = await fetchMaybeFirstPublicProfileRecord(`authUserId=\"${authUserId}\"`);

  if (existingRecord?.id) {
    await pb.collection(publicProfileCollection).update(asText(existingRecord.id), payload);
    return;
  }

  await pb.collection(publicProfileCollection).create(payload);
}

async function syncPublicProfileRecordFromOwnProfile(profile: DatingProfileSummary, location?: ProfileLocation): Promise<void> {
  await upsertPublicProfileRecord({
    authUserId: profile.authUserId,
    profileUUID: profile.profileUUID,
    accountStatus: "active",
    name: profile.name,
    firstName: profile.firstName,
    age: profile.age,
    city: profile.city,
    heightCm: profile.heightCm,
    weightKg: profile.weightKg,
    ...(typeof profile.hasChildren === "boolean" ? { hasChildren: profile.hasChildren } : {}),
    gender: profile.gender,
    seekingGender: profile.seekingGender,
    searchingFor: profile.searchingFor,
    bio: profile.bio,
    interests: [],
    hobbies: normalizeMultiSelect(profile.hobbies),
    personalityTraits: normalizeMultiSelect(profile.personalityTraits),
    occupation: profile.occupation,
    photoSystemName: "person.crop.square.fill",
    localPhotoCount: profile.localPhotoCount,
    hasConfirmedNoAIImages: profile.profileImageUrls.length > 0,
    verificationStatus: profile.verificationStatus,
    distanceKm: 0,
    locationLatitude: location?.latitude ?? profile.locationLatitude,
    locationLongitude: location?.longitude ?? profile.locationLongitude,
  }, profile.authUserId);
}

function distanceKmBetween(viewerLocation: ProfileLocation | undefined, latitude: number | undefined, longitude: number | undefined, fallbackDistanceKm: number): number {
  const hasUsableViewerLocation = Boolean(
    viewerLocation
    && Number.isFinite(viewerLocation.latitude)
    && Number.isFinite(viewerLocation.longitude)
    && (Math.abs(viewerLocation.latitude) > 0.000001 || Math.abs(viewerLocation.longitude) > 0.000001),
  );
  const hasUsableTargetLocation = latitude !== undefined
    && longitude !== undefined
    && Number.isFinite(latitude)
    && Number.isFinite(longitude)
    && (Math.abs(latitude) > 0.000001 || Math.abs(longitude) > 0.000001);

  if (!hasUsableViewerLocation || !hasUsableTargetLocation) {
    return fallbackDistanceKm;
  }

  const currentViewerLocation = viewerLocation as ProfileLocation;
  const earthRadiusKm = 6371;
  const toRadians = (value: number) => (value * Math.PI) / 180;
  const deltaLatitude = toRadians(latitude - currentViewerLocation.latitude);
  const deltaLongitude = toRadians(longitude - currentViewerLocation.longitude);
  const viewerLatitude = toRadians(currentViewerLocation.latitude);
  const targetLatitude = toRadians(latitude);
  const haversine = Math.sin(deltaLatitude / 2) ** 2
    + Math.cos(viewerLatitude) * Math.cos(targetLatitude) * Math.sin(deltaLongitude / 2) ** 2;
  const distance = 2 * earthRadiusKm * Math.atan2(Math.sqrt(haversine), Math.sqrt(1 - haversine));
  return Math.max(0, Math.round(distance));
}

function ownProfileRecordScore(record: Record<string, unknown>): number {
  let score = 0;

  score += asText(record.name).trim() ? 20 : 0;
  score += asText(record.firstName).trim() ? 12 : 0;
  score += asText(record.lastName).trim() ? 6 : 0;
  score += asText(record.city).trim() ? 6 : 0;
  score += asText(record.privatePhoneNumber).trim() ? 10 : 0;
  score += asText(record.privatePostalCode).trim() ? 6 : 0;
  score += asText(record.privateStreetAndHouseNumber).trim() ? 6 : 0;
  score += asText(record.occupation).trim() ? 4 : 0;
  score += asText(record.profileImage).trim() ? 18 : 0;
  score += asText(record.publicProfileImage).trim() ? 18 : 0;
  score += asText(record.avatarImage).trim() ? 8 : 0;
  score += Math.max(0, asNumber(record.localPhotoCount, 0)) * 5;
  score += Math.max(0, asNumber(record.tokenBalance, 0)) * 25;
  score += asText(record.lastTokenPurchaseAt).trim() ? 60 : 0;
  score += asText(record.lastTokenPurchaseOrderID).trim() ? 40 : 0;
  score += asText(record.lastTokenPurchaseCaptureID).trim() ? 40 : 0;
  score += typeof record.hasChildren === "boolean" ? 3 : 0;

  const updatedAt = Date.parse(asText(record.updated));
  if (Number.isFinite(updatedAt)) {
    score += Math.floor(updatedAt / 1000);
  }

  return score;
}

function pickPrimaryOwnProfileRecord(records: Record<string, unknown>[]): Record<string, unknown> | null {
  if (records.length === 0) {
    return null;
  }

  return [...records].sort((left, right) => ownProfileRecordScore(right) - ownProfileRecordScore(left))[0] ?? null;
}

export async function fetchOwnDatingProfile(authUserId: string): Promise<DatingProfileSummary | null> {
  try {
    const result = await pb.collection(privateProfileCollection).getList(1, 20, {
      filter: `authUserId="${authUserId}"`,
      sort: "-updated",
    });
    const record = pickPrimaryOwnProfileRecord(result.items as unknown as Record<string, unknown>[]);

    if (!record) {
      return null;
    }

    const nextProfileImageSlots = profileImageSlotsFromRecord(record as unknown as Record<string, unknown>, privateProfileCollection);
    const nextProfileImageUrls = profileImageUrlsFromSlots(nextProfileImageSlots);

    return {
      id: String(record.id),
      authUserId: String(record.authUserId ?? authUserId),
      profileUUID: asText(record.profileUUID),
      name: asText(record.name),
      firstName: asText(record.firstName),
      lastName: asText(record.lastName),
      privateBirthDate: asText(record.privateBirthDate),
      privateBirthPlace: asText(record.privateBirthPlace),
      city: asText(record.city),
      age: asNumber(record.age, 30),
      heightCm: asNumber(record.heightCm, 170),
      weightKg: asNumber(record.weightKg, 70),
      hasChildren: asOptionalBoolean(record.hasChildren),
      gender: asGender(record.gender, defaultGender),
      seekingGender: asGender(record.seekingGender, "male"),
      verificationStatus: asText(record.verificationStatus) || "pending",
      tokenBalance: asNumber(record.tokenBalance, 0),
      privateEmail: asText(record.privateEmail),
      privatePhoneNumber: asText(record.privatePhoneNumber),
      privatePostalCode: asText(record.privatePostalCode),
      privateStreetAndHouseNumber: asText(record.privateStreetAndHouseNumber),
      privatePreferredContact: asContactMethod(record.privatePreferredContact, defaultPrivateContact),
      searchingFor: asText(record.searchingFor),
      bio: asText(record.bio),
      occupation: asText(record.occupation),
      hobbies: Array.isArray(record.hobbies) ? record.hobbies.map((item) => asText(item)).filter(Boolean) : [],
      personalityTraits: Array.isArray(record.personalityTraits) ? record.personalityTraits.map((item) => asText(item)).filter(Boolean) : [],
      localPhotoCount: asNumber(record.localPhotoCount, 0),
      profileImageUrl: nextProfileImageUrls[0] ?? "",
      profileImageUrls: nextProfileImageUrls,
      profileImageSlots: nextProfileImageSlots,
      locationLatitude: asOptionalNumber(record.locationLatitude),
      locationLongitude: asOptionalNumber(record.locationLongitude),
      chatUnlockedProfileUUIDs: Array.isArray(record.chatUnlockedProfileUUIDs) ? record.chatUnlockedProfileUUIDs.map((item) => asText(item)).filter(Boolean) : [],
      unlockedContactProfileUUIDs: Array.isArray(record.unlockedContactProfileUUIDs) ? record.unlockedContactProfileUUIDs.map((item) => asText(item)).filter(Boolean) : [],
      pendingOutgoingContactProfileUUIDs: Array.isArray(record.pendingOutgoingContactProfileUUIDs) ? record.pendingOutgoingContactProfileUUIDs.map((item) => asText(item)).filter(Boolean) : [],
      pendingIncomingContactProfileUUIDs: Array.isArray(record.pendingIncomingContactProfileUUIDs) ? record.pendingIncomingContactProfileUUIDs.map((item) => asText(item)).filter(Boolean) : [],
    };
  } catch {
    return null;
  }
}

export function profileToFormValues(profile: DatingProfileSummary | null, accountEmail: string): DatingProfileFormValues {
  if (!profile) {
    return {
      ...emptyDatingProfileFormValues,
      privateEmail: accountEmail,
    };
  }

  const addressParts = splitStreetAndHouseNumber(profile.privateStreetAndHouseNumber);

  return {
    displayName: profile.name,
    firstName: profile.firstName,
    lastName: profile.lastName,
    privateBirthDate: profile.privateBirthDate || defaultBirthDate,
    privateBirthPlace: profile.privateBirthPlace,
    privateEmail: profile.privateEmail || accountEmail,
    privatePhoneNumber: profile.privatePhoneNumber,
    privatePostalCode: profile.privatePostalCode,
    privateStreet: addressParts.privateStreet,
    privateHouseNumber: addressParts.privateHouseNumber,
    privateStreetAndHouseNumber: profile.privateStreetAndHouseNumber,
    age: String(profile.age || 30),
    heightCm: String(profile.heightCm || 170),
    weightKg: String(profile.weightKg || 70),
    city: profile.city,
    gender: profile.gender,
    seekingGender: profile.seekingGender,
    searchingFor: profile.searchingFor || "Beziehung",
    bio: profile.bio,
    occupation: profile.occupation,
    hobbies: profile.hobbies,
    personalityTraits: profile.personalityTraits,
    privatePreferredContact: profile.privatePreferredContact,
    profileImageUrl: profile.profileImageUrl,
    profileImageUrls: profile.profileImageUrls,
    profileImageSlots: profile.profileImageSlots,
    hasChildren: profile.hasChildren,
  };
}

export async function saveOwnDatingProfile(profile: DatingProfileSummary | null, formValues: DatingProfileFormValues): Promise<DatingProfileSummary> {
  const authUserId = await requireAuthenticatedUserId();
  const authEmail = asText(pb.authStore.record?.email);
  const heightCm = Math.min(230, Math.max(120, asNumber(formValues.heightCm, 170)));
  const weightKg = Math.min(300, Math.max(35, asNumber(formValues.weightKg, 70)));
  const displayName = formValues.displayName.trim() || formValues.firstName.trim() || authEmail || "ToBeDe Mitglied";
  const privateBirthDate = formValues.privateBirthDate || defaultBirthDate;
  const age = Math.max(15, ageFromBirthDate(privateBirthDate, 30));
  const privateStreetAndHouseNumber = combineStreetAndHouseNumber(formValues.privateStreet, formValues.privateHouseNumber);
  const hobbies = normalizeMultiSelect(formValues.hobbies);
  const personalityTraits = normalizeMultiSelect(formValues.personalityTraits);

  const payload = {
    authUserId,
    profileUUID: profile?.profileUUID || crypto.randomUUID(),
    name: displayName,
    firstName: formValues.firstName.trim(),
    lastName: formValues.lastName.trim(),
    privateEmail: formValues.privateEmail.trim() || authEmail,
    privatePhoneNumber: formValues.privatePhoneNumber.trim(),
    age,
    city: formValues.city.trim(),
    heightCm,
    weightKg,
    privateBirthDate,
    privateBirthPlace: formValues.privateBirthPlace.trim(),
    privatePostalCode: formValues.privatePostalCode.trim(),
    privateStreetAndHouseNumber,
    gender: formValues.gender,
    seekingGender: formValues.seekingGender,
    searchingFor: formValues.searchingFor.trim(),
    bio: formValues.bio.trim(),
    interests: [],
    hobbies,
    personalityTraits,
    occupation: formValues.occupation.trim(),
    photoSystemName: "person.crop.square.fill",
    localPhotoCount: profile?.localPhotoCount ?? 0,
    hasConfirmedNoAIImages: false,
    verificationStatus: profile?.verificationStatus || "pending",
    distanceKm: 0,
    privatePreferredContact: formValues.privatePreferredContact,
    ...(typeof formValues.hasChildren === "boolean" ? { hasChildren: formValues.hasChildren } : {}),
  };

  if (profile?.id) {
    await pb.collection(privateProfileCollection).update(profile.id, payload);
  } else {
    await pb.collection(privateProfileCollection).create({
      ...payload,
      tokenBalance: 0,
      chatUnlockedProfileUUIDs: [],
      unlockedContactProfileUUIDs: [],
      pendingOutgoingContactProfileUUIDs: [],
      pendingIncomingContactProfileUUIDs: [],
    });
  }

  await upsertPublicProfileRecord(publicProfilePayload(formValues, authUserId, payload.profileUUID, payload.localPhotoCount, payload.verificationStatus), authUserId);

  const refreshedProfile = await waitForOwnProfile(authUserId);

  if (!refreshedProfile) {
    throw new Error("Profil wurde gespeichert, konnte danach aber nicht erneut geladen werden.");
  }

  return refreshedProfile;
}

export async function ensureOwnDatingProfileExists(profile: DatingProfileSummary | null): Promise<DatingProfileSummary> {
  if (profile?.id) {
    return profile;
  }

  const authUserId = await requireAuthenticatedUserId();
  const existingProfile = await fetchOwnDatingProfile(authUserId);

  if (existingProfile?.id) {
    return existingProfile;
  }

  const authEmail = asText(pb.authStore.record?.email).trim();
  const displayName = authEmail ? authEmail.replace(/@.*$/, "") : "ToBeDe Mitglied";
  const today = isoDateOnly(new Date());

  try {
    await pb.collection(privateProfileCollection).create({
      authUserId,
      profileUUID: crypto.randomUUID(),
      name: displayName,
      firstName: displayName,
      lastName: "",
      privateEmail: authEmail,
      privatePhoneNumber: "",
      age: 30,
      city: "",
      heightCm: 170,
      weightKg: 70,
      privateBirthDate: today,
      privateBirthPlace: "",
      privatePostalCode: "",
      privateStreetAndHouseNumber: "",
      gender: defaultGender,
      seekingGender: "male",
      searchingFor: "Beziehung",
      bio: "",
      interests: [],
      hobbies: [],
      personalityTraits: [],
      occupation: "",
      photoSystemName: "person.crop.square.fill",
      localPhotoCount: 0,
      hasConfirmedNoAIImages: false,
      verificationStatus: "pending",
      distanceKm: 0,
      privatePreferredContact: defaultPrivateContact,
      tokenBalance: 0,
      chatUnlockedProfileUUIDs: [],
      unlockedContactProfileUUIDs: [],
      pendingOutgoingContactProfileUUIDs: [],
      pendingIncomingContactProfileUUIDs: [],
    });
  } catch (error) {
    const racedProfile = await fetchOwnDatingProfile(authUserId);

    if (racedProfile?.id) {
      return racedProfile;
    }

    throw error;
  }

  const refreshedProfile = await waitForOwnProfile(authUserId);

  if (!refreshedProfile) {
    throw new Error("Das Basisprofil fuer den Token-Kauf konnte danach nicht geladen werden.");
  }

  return refreshedProfile;
}

export function hasSelectedProfileImageFiles(files: Partial<Record<ProfileImageSlot, File | null>>): boolean {
  return profileImageSlotOrder.some((slot) => Boolean(files[slot]));
}

function createProfileImageFormData(profile: DatingProfileSummary, files: Partial<Record<ProfileImageSlot, File | null>>): FormData {
  const formData = new FormData();

  for (const slot of profileImageSlotOrder) {
    const file = files[slot];
    if (file) {
      formData.set(slot, file);
    }
  }

  const nextFilledSlotCount = profileImageSlotOrder.filter((slot) => profile.profileImageSlots[slot] || files[slot]).length;
  formData.set("localPhotoCount", String(nextFilledSlotCount));
  formData.set("hasConfirmedNoAIImages", "true");

  return formData;
}

export async function uploadPublicProfileImages(profile: DatingProfileSummary, files: Partial<Record<ProfileImageSlot, File | null>>): Promise<void> {
  if (!hasSelectedProfileImageFiles(files)) {
    return;
  }

  await pb.collection(privateProfileCollection).update(profile.id, createProfileImageFormData(profile, files));

  const publicRecord = await fetchMaybeFirstPublicProfileRecord(`authUserId=\"${profile.authUserId}\"`);
  if (publicRecord?.id) {
    await pb.collection(publicProfileCollection).update(asText(publicRecord.id), createProfileImageFormData(profile, files));
  }
}

export async function uploadPublicProfileImage(profile: DatingProfileSummary, file: File): Promise<void> {
  await uploadPublicProfileImages(profile, { publicProfileImage: file });
}

export async function syncOwnProfileLocation(latitude: number, longitude: number): Promise<void> {
  const authUserId = await requireAuthenticatedUserId();
  const ownProfile = await fetchOwnDatingProfile(authUserId);

  if (!ownProfile) {
    return;
  }

  try {
    await pb.collection(privateProfileCollection).update(ownProfile.id, {
      locationLatitude: latitude,
      locationLongitude: longitude,
    });
    await syncPublicProfileRecordFromOwnProfile(ownProfile, { latitude, longitude });
  } catch (error) {
    console.warn("PocketBase Standortfelder konnten nicht gespeichert werden.", error);
  }
}

export async function fetchDiscoveryProfiles(currentAuthUserId: string, requiredGender: GenderOption, viewerLocation?: ProfileLocation): Promise<PublicDatingProfile[]> {
  const result = await pb.collection(publicProfileCollection).getList(1, 100, {
    sort: "-updated",
    filter: `gender=\"${requiredGender}\"`,
  });

  return result.items
    .map((record) => {
      const profileImageSlots = profileImageSlotsFromRecord(record as unknown as Record<string, unknown>, publicProfileCollection);
      const profileImageUrls = profileImageUrlsFromSlots(profileImageSlots);
      const locationLatitude = asOptionalNumber(record.locationLatitude);
      const locationLongitude = asOptionalNumber(record.locationLongitude);
      const fallbackDistanceKm = asNumber(record.distanceKm, 0);

      return {
        id: asText(record.id),
        profileUUID: asText(record.profileUUID),
        authUserId: asText(record.authUserId),
        name: asText(record.name) || asText(record.firstName) || "Kontakt",
        firstName: asText(record.firstName),
        age: asNumber(record.age, 18),
        heightCm: asNumber(record.heightCm, 170),
        weightKg: asNumber(record.weightKg, 70),
        city: asText(record.city),
        gender: asGender(record.gender, defaultGender),
        seekingGender: asGender(record.seekingGender, "male"),
        searchingFor: asText(record.searchingFor),
        bio: asText(record.bio),
        occupation: asText(record.occupation),
        hobbies: Array.isArray(record.hobbies) ? record.hobbies.map((item) => asText(item)).filter(Boolean) : [],
        personalityTraits: Array.isArray(record.personalityTraits) ? record.personalityTraits.map((item) => asText(item)).filter(Boolean) : [],
        photoSystemName: asText(record.photoSystemName) || "person.crop.square.fill",
        localPhotoCount: asNumber(record.localPhotoCount, 0),
        profileImageUrl: profileImageUrls[0] ?? "",
        profileImageUrls,
        locationLatitude,
        locationLongitude,
        verificationStatus: asText(record.verificationStatus) || "pending",
        distanceKm: distanceKmBetween(viewerLocation, locationLatitude, locationLongitude, fallbackDistanceKm),
      };
    })
    .filter((profile) => profile.authUserId && profile.authUserId !== currentAuthUserId);
}

export async function fetchProfilesByProfileUUIDs(profileUUIDs: string[], currentAuthUserId?: string, viewerLocation?: ProfileLocation): Promise<PublicDatingProfile[]> {
  if (profileUUIDs.length === 0) {
    return [];
  }

  const filter = profileUUIDs.map((profileUUID) => `profileUUID=\"${profileUUID}\"`).join(" || ");
  const result = await pb.collection(publicProfileCollection).getList(1, Math.max(profileUUIDs.length, 1), {
    filter,
    sort: "-updated",
  });

  return result.items
    .map((record) => {
      const profileImageSlots = profileImageSlotsFromRecord(record as unknown as Record<string, unknown>, publicProfileCollection);
      const profileImageUrls = profileImageUrlsFromSlots(profileImageSlots);
      const locationLatitude = asOptionalNumber(record.locationLatitude);
      const locationLongitude = asOptionalNumber(record.locationLongitude);
      const fallbackDistanceKm = asNumber(record.distanceKm, 0);

      return {
        id: asText(record.id),
        profileUUID: asText(record.profileUUID),
        authUserId: asText(record.authUserId),
        name: asText(record.name) || asText(record.firstName) || "Kontakt",
        firstName: asText(record.firstName),
        age: asNumber(record.age, 18),
        heightCm: asNumber(record.heightCm, 170),
        weightKg: asNumber(record.weightKg, 70),
        city: asText(record.city),
        gender: asGender(record.gender, defaultGender),
        seekingGender: asGender(record.seekingGender, "male"),
        searchingFor: asText(record.searchingFor),
        bio: asText(record.bio),
        occupation: asText(record.occupation),
        hobbies: Array.isArray(record.hobbies) ? record.hobbies.map((item) => asText(item)).filter(Boolean) : [],
        personalityTraits: Array.isArray(record.personalityTraits) ? record.personalityTraits.map((item) => asText(item)).filter(Boolean) : [],
        photoSystemName: asText(record.photoSystemName) || "person.crop.square.fill",
        localPhotoCount: asNumber(record.localPhotoCount, 0),
        profileImageUrl: profileImageUrls[0] ?? "",
        profileImageUrls,
        locationLatitude,
        locationLongitude,
        verificationStatus: asText(record.verificationStatus) || "pending",
        distanceKm: distanceKmBetween(viewerLocation, locationLatitude, locationLongitude, fallbackDistanceKm),
      };
    })
    .filter((profile) => profile.authUserId && profile.authUserId !== currentAuthUserId);
}

export async function requireAuthenticatedUserId(): Promise<string> {
  const authUserId = pb.authStore.record?.id;

  if (!authUserId) {
    throw new Error("Kein eingeloggter Benutzer gefunden.");
  }

  return authUserId;
}

export function userFacingProfileErrorMessage(error: unknown): string {
  return pocketBaseErrorMessage(error, "Profil konnte gerade nicht geladen werden.");
}