"use client";

import Image from "next/image";
import Link from "next/link";
import { type ReactNode, useCallback, useEffect, useMemo, useState } from "react";
import { useRouter } from "next/navigation";
import { AppShell } from "@/components/app-shell";
import { ChatWorkspace } from "@/components/chat-workspace";
import { ContactUnlockPanel } from "@/components/contact-unlock-panel";
import { DiscoveryFeed } from "@/components/discovery-feed";
import { NativeImage } from "@/components/native-image";
import { ProfileForm, type ProfileFormSubmitPayload } from "@/components/profile-form";
import { TokenShopPanel } from "@/components/token-shop-panel";
import { VerificationPanel } from "@/components/verification-panel";
import { fetchChatConversations, sendChatMessage, userFacingChatErrorMessage, type ChatConversation } from "@/lib/chat";
import { purchaseChatUnlock, type ChatUnlockPurchaseResult } from "@/lib/chat-unlock";
import {
  acceptIncomingUnlock,
  declineIncomingUnlock,
  fetchContactUnlockOverview,
  requestContactUnlock,
  type ContactUnlockOverview,
} from "@/lib/contact-unlock";
import {
  fetchDiscoveryProfiles,
  ensureOwnDatingProfileExists,
  fetchOwnDatingProfile,
  fetchProfilesByProfileUUIDs,
  hasSelectedProfileImageFiles,
  profileToFormValues,
  requireAuthenticatedUserId,
  saveOwnDatingProfile,
  syncOwnProfileLocation,
  uploadPublicProfileImages,
  userFacingProfileErrorMessage,
  type DatingProfileSummary,
  type ProfileLocation,
  type PublicDatingProfile,
} from "@/lib/dating-profile";
import { pb, pocketBaseErrorMessage, requestPocketBaseVerification } from "@/lib/pocketbase";
import type { DashboardPanel } from "@/lib/app-panels";

const emailVerificationRequiredMessage = "Bitte bestätige zuerst Deine E-Mail-Adresse. Solange Dein Konto nicht bestätigt ist, bleibt die Seite im Read-only-Modus.";

type AppDashboardPageContentProps = {
  initialPanel: DashboardPanel;
};

function ensureStringSet(value: unknown): Set<string> {
  if (value instanceof Set) {
    return new Set(Array.from(value).map((entry) => String(entry)).filter(Boolean));
  }

  if (Array.isArray(value)) {
    return new Set(value.map((entry) => String(entry)).filter(Boolean));
  }

  return new Set<string>();
}

function normalizeContactUnlockOverview(overview: ContactUnlockOverview): ContactUnlockOverview {
  return {
    tokenBalance: typeof overview.tokenBalance === "number" ? overview.tokenBalance : 0,
    unlockedProfileUUIDs: ensureStringSet(overview.unlockedProfileUUIDs),
    chatUnlockedProfileUUIDs: ensureStringSet(overview.chatUnlockedProfileUUIDs),
    pendingOutgoingProfileUUIDs: ensureStringSet(overview.pendingOutgoingProfileUUIDs),
    pendingIncomingProfileUUIDs: ensureStringSet(overview.pendingIncomingProfileUUIDs),
    sharedContactInfoByProfileUUID: overview.sharedContactInfoByProfileUUID instanceof Map ? overview.sharedContactInfoByProfileUUID : new Map(),
  };
}

function sortedSetValues(values: Set<string>): string[] {
  return Array.from(values).sort((left, right) => left.localeCompare(right));
}

function sameStringArray(left: string[], right: string[]): boolean {
  if (left.length !== right.length) {
    return false;
  }

  return left.every((value, index) => value === right[index]);
}

function sharedContactInfoSignature(overview: ContactUnlockOverview | null): string {
  if (!overview) {
    return "";
  }

  return Array.from(overview.sharedContactInfoByProfileUUID.entries())
    .sort(([left], [right]) => left.localeCompare(right))
    .map(([profileUUID, value]) => `${profileUUID}:${value.email ?? ""}:${value.phoneNumber ?? ""}`)
    .join("|");
}

function sameUnlockOverview(left: ContactUnlockOverview | null, right: ContactUnlockOverview | null): boolean {
  if (!left || !right) {
    return left === right;
  }

  return left.tokenBalance === right.tokenBalance
    && sameStringArray(sortedSetValues(left.unlockedProfileUUIDs), sortedSetValues(right.unlockedProfileUUIDs))
    && sameStringArray(sortedSetValues(left.chatUnlockedProfileUUIDs), sortedSetValues(right.chatUnlockedProfileUUIDs))
    && sameStringArray(sortedSetValues(left.pendingOutgoingProfileUUIDs), sortedSetValues(right.pendingOutgoingProfileUUIDs))
    && sameStringArray(sortedSetValues(left.pendingIncomingProfileUUIDs), sortedSetValues(right.pendingIncomingProfileUUIDs))
    && sharedContactInfoSignature(left) === sharedContactInfoSignature(right);
}

function conversationSignature(conversations: ChatConversation[]): string {
  return conversations
    .map((conversation) => {
      const lastMessage = conversation.lastMessage;
      return [
        conversation.contact.profileUUID,
        conversation.messages.length,
        lastMessage?.id ?? "",
        lastMessage?.timestamp ?? "",
        lastMessage?.text ?? "",
      ].join(":");
    })
    .join("|");
}

function contactListSignature(contacts: PublicDatingProfile[]): string {
  return contacts
    .map((contact) => [contact.profileUUID, contact.authUserId, contact.profileImageUrl, contact.city].join(":"))
    .join("|");
}

export function AppDashboardPageContent({ initialPanel }: AppDashboardPageContentProps) {
  const router = useRouter();
  const [homeOverlay, setHomeOverlay] = useState<"archive" | "trash" | "info" | null>(null);
  const [profile, setProfile] = useState<DatingProfileSummary | null>(null);
  const [authSession, setAuthSession] = useState({
    isAuthenticated: false,
    authUserId: "",
    authLabel: "Nicht eingeloggt",
    isVerified: false,
  });
  const [discoveryProfiles, setDiscoveryProfiles] = useState<PublicDatingProfile[]>([]);
  const [conversations, setConversations] = useState<ChatConversation[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [feedback, setFeedback] = useState("");
  const [discoveryFeedback, setDiscoveryFeedback] = useState("");
  const [chatFeedback, setChatFeedback] = useState("");
  const [selectedChatProfileUUID, setSelectedChatProfileUUID] = useState("");
  const [selectedDiscoveryProfileUUID, setSelectedDiscoveryProfileUUID] = useState("");
  const [contactUnlockOverview, setContactUnlockOverview] = useState<ContactUnlockOverview | null>(null);
  const [supplementalChatContacts, setSupplementalChatContacts] = useState<PublicDatingProfile[]>([]);
  const [activePanel, setActivePanel] = useState<DashboardPanel>(initialPanel);
  const [viewerLocation, setViewerLocation] = useState<ProfileLocation | null>(null);
  const [postRegisterNotice, setPostRegisterNotice] = useState("");
  const [isResendingVerification, setIsResendingVerification] = useState(false);

  useEffect(() => {
    setActivePanel(initialPanel);
  }, [initialPanel]);

  useEffect(() => {
    if (typeof document === "undefined") {
      return;
    }

    const previousOverflow = document.body.style.overflow;

    if (homeOverlay) {
      document.body.style.overflow = "hidden";
    }

    return () => {
      document.body.style.overflow = previousOverflow;
    };
  }, [homeOverlay]);

  useEffect(() => {
    if (typeof window === "undefined" || !("geolocation" in navigator)) {
      return;
    }

    navigator.geolocation.getCurrentPosition(
      (position) => {
        setViewerLocation({
          latitude: position.coords.latitude,
          longitude: position.coords.longitude,
        });
      },
      () => undefined,
      {
        enableHighAccuracy: true,
        maximumAge: 300000,
        timeout: 10000,
      },
    );
  }, []);

  useEffect(() => {
    if (typeof window === "undefined") {
      return;
    }

    const nextNotice = window.sessionStorage.getItem("postRegisterNotice") ?? "";
    if (nextNotice) {
      setPostRegisterNotice(nextNotice);
      window.sessionStorage.removeItem("postRegisterNotice");
    }
  }, []);

  const effectiveViewerLocation = useCallback((nextProfile?: DatingProfileSummary | null): ProfileLocation | undefined => {
    if (viewerLocation && (Math.abs(viewerLocation.latitude) > 0.000001 || Math.abs(viewerLocation.longitude) > 0.000001)) {
      return viewerLocation;
    }

    const latitude = nextProfile?.locationLatitude;
    const longitude = nextProfile?.locationLongitude;
    if (latitude === undefined || longitude === undefined) {
      return undefined;
    }

    if (Math.abs(latitude) <= 0.000001 && Math.abs(longitude) <= 0.000001) {
      return undefined;
    }

    return { latitude, longitude };
  }, [viewerLocation]);

  const syncAuthSession = useCallback(() => {
    const authRecord = pb.authStore.record as { id?: string; email?: string; verified?: boolean } | null;

    setAuthSession({
      isAuthenticated: pb.authStore.isValid,
      authUserId: String(authRecord?.id ?? ""),
      authLabel: authRecord?.email ?? "Nicht eingeloggt",
      isVerified: Boolean(authRecord?.verified),
    });
  }, []);

  useEffect(() => {
    syncAuthSession();
  }, [syncAuthSession]);

  const refreshProfileState = useCallback(async (): Promise<DatingProfileSummary | null> => {
    const authUserId = await requireAuthenticatedUserId();
    const refreshedProfile = await fetchOwnDatingProfile(authUserId);
    setProfile(refreshedProfile);
    return refreshedProfile;
  }, []);

  const refreshContactUnlocks = useCallback(async (nextProfile: DatingProfileSummary | null): Promise<ContactUnlockOverview | null> => {
    if (!nextProfile) {
      setContactUnlockOverview(null);
      return null;
    }

    const nextOverview = await fetchContactUnlockOverview(nextProfile);
    const normalizedOverview = normalizeContactUnlockOverview(nextOverview);
    setProfile((current) => {
      if (!current || current.id !== nextProfile.id) {
        return current;
      }

      const nextChatUnlockedProfileUUIDs = Array.from(normalizedOverview.chatUnlockedProfileUUIDs);
      const nextUnlockedContactProfileUUIDs = Array.from(normalizedOverview.unlockedProfileUUIDs);
      const nextPendingOutgoingProfileUUIDs = Array.from(normalizedOverview.pendingOutgoingProfileUUIDs);
      const nextPendingIncomingProfileUUIDs = Array.from(normalizedOverview.pendingIncomingProfileUUIDs);

      if (current.tokenBalance === normalizedOverview.tokenBalance
        && sameStringArray(current.chatUnlockedProfileUUIDs, nextChatUnlockedProfileUUIDs)
        && sameStringArray(current.unlockedContactProfileUUIDs, nextUnlockedContactProfileUUIDs)
        && sameStringArray(current.pendingOutgoingContactProfileUUIDs, nextPendingOutgoingProfileUUIDs)
        && sameStringArray(current.pendingIncomingContactProfileUUIDs, nextPendingIncomingProfileUUIDs)) {
        return current;
      }

      return {
        ...current,
        tokenBalance: normalizedOverview.tokenBalance,
        chatUnlockedProfileUUIDs: nextChatUnlockedProfileUUIDs,
        unlockedContactProfileUUIDs: nextUnlockedContactProfileUUIDs,
        pendingOutgoingContactProfileUUIDs: nextPendingOutgoingProfileUUIDs,
        pendingIncomingContactProfileUUIDs: nextPendingIncomingProfileUUIDs,
      };
    });
    setContactUnlockOverview((current) => (sameUnlockOverview(current, normalizedOverview) ? current : normalizedOverview));
    return normalizedOverview;
  }, []);

  const refreshChats = useCallback(async (nextProfile: DatingProfileSummary | null, nextOverview?: ContactUnlockOverview | null) => {
    if (!nextProfile) {
      setConversations([]);
      setSupplementalChatContacts([]);
      setChatFeedback("Chats starten, sobald dein Profil vollständig mit dem Server verbunden ist.");
      return;
    }

    try {
      const authUserId = await requireAuthenticatedUserId();
      const overview = nextOverview ?? contactUnlockOverview;
      const surfacedProfileUUIDs = Array.from(new Set([
        ...nextProfile.chatUnlockedProfileUUIDs,
        ...nextProfile.unlockedContactProfileUUIDs,
        ...nextProfile.pendingIncomingContactProfileUUIDs,
        ...nextProfile.pendingOutgoingContactProfileUUIDs,
        ...(overview ? Array.from(overview.unlockedProfileUUIDs) : []),
        ...(overview ? Array.from(overview.pendingIncomingProfileUUIDs) : []),
        ...(overview ? Array.from(overview.pendingOutgoingProfileUUIDs) : []),
      ]));
      const nextConversations = await fetchChatConversations(nextProfile.profileUUID, authUserId, surfacedProfileUUIDs);
      const conversationProfileUUIDs = new Set(nextConversations.map((conversation) => conversation.contact.profileUUID));
      const missingSurfaceUUIDs = surfacedProfileUUIDs.filter((profileUUID) => !conversationProfileUUIDs.has(profileUUID));
      const fetchedSupplementalContacts = missingSurfaceUUIDs.length > 0 ? await fetchProfilesByProfileUUIDs(missingSurfaceUUIDs, authUserId, effectiveViewerLocation(nextProfile)) : [];
      const fetchedSupplementalByUUID = new Map(fetchedSupplementalContacts.map((contact) => [contact.profileUUID, contact]));
      const placeholderContacts = missingSurfaceUUIDs
        .filter((profileUUID) => !fetchedSupplementalByUUID.has(profileUUID))
        .map((profileUUID) => ({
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
          bio: "Profil wird noch vom Server geladen.",
          occupation: "",
          hobbies: [],
          personalityTraits: [],
          photoSystemName: "person.crop.circle.badge.questionmark",
          localPhotoCount: 0,
          profileImageUrl: "",
          profileImageUrls: [],
          verificationStatus: "verified",
          distanceKm: 0,
        }) satisfies PublicDatingProfile);
      const nextSupplementalContacts = [...fetchedSupplementalContacts, ...placeholderContacts];
      setConversations((current) => (conversationSignature(current) === conversationSignature(nextConversations) ? current : nextConversations));
      setSupplementalChatContacts((current) => (contactListSignature(current) === contactListSignature(nextSupplementalContacts) ? current : nextSupplementalContacts));
      setChatFeedback("");
    } catch (error) {
      setConversations([]);
      setSupplementalChatContacts([]);
      setChatFeedback(userFacingChatErrorMessage(error));
    }
  }, [contactUnlockOverview, effectiveViewerLocation]);

  useEffect(() => {
    let isMounted = true;

    async function load() {
      if (!pb.authStore.isValid) {
        if (!isMounted) {
          return;
        }

        setProfile(null);
        setDiscoveryProfiles([]);
        setConversations([]);
        setSupplementalChatContacts([]);
        setContactUnlockOverview(null);
        setFeedback("Deine Browser-Sitzung ist nicht mehr aktiv. Bitte melde Dich erneut an.");
        setDiscoveryFeedback("Bitte melde Dich an, damit Discovery geladen werden kann.");
        setChatFeedback("Bitte melde Dich an, damit Chats geladen werden können.");
        setIsLoading(false);
        router.replace("/login");
        return;
      }

      setIsLoading(true);

      try {
        const authUserId = await requireAuthenticatedUserId();
        const ownProfile = await fetchOwnDatingProfile(authUserId);

        if (!isMounted) {
          return;
        }

        setProfile(ownProfile);
        setFeedback(ownProfile ? "" : "Für diesen Login existiert noch kein Dating2_0-Profil. Als nächstes bauen wir genau dafür das Profil-Setup im Browser.");

        if (ownProfile) {
          const profiles = await fetchDiscoveryProfiles(authUserId, ownProfile.seekingGender, effectiveViewerLocation(ownProfile));

          if (!isMounted) {
            return;
          }

          setDiscoveryProfiles(profiles);
          setDiscoveryFeedback("");
          setIsLoading(false);
          const nextOverview = await refreshContactUnlocks(ownProfile);
          await refreshChats(ownProfile, nextOverview);
        } else {
          setDiscoveryProfiles([]);
          setDiscoveryFeedback("Discovery startet, sobald dein eigenes Profil gespeichert ist.");
          setConversations([]);
          setChatFeedback("Chats starten, sobald dein Profil gespeichert ist.");
          setContactUnlockOverview(null);
          setIsLoading(false);
        }
      } catch (error) {
        if (!isMounted) {
          return;
        }

        setFeedback(userFacingProfileErrorMessage(error));
        setDiscoveryFeedback("Discovery konnte gerade nicht geladen werden.");
        setChatFeedback("Chat konnte gerade nicht geladen werden.");
      } finally {
        if (isMounted) {
          setIsLoading(false);
        }
      }
    }

    load();

    const unsubscribe = pb.authStore.onChange(() => {
      syncAuthSession();
      if (!pb.authStore.isValid) {
        router.replace("/login");
      }
    });

    return () => {
      isMounted = false;
      unsubscribe();
    };
  }, [effectiveViewerLocation, refreshChats, refreshContactUnlocks, router, syncAuthSession]);

  useEffect(() => {
    if (!viewerLocation || !profile?.id || !pb.authStore.isValid) {
      return;
    }

    void (async () => {
      await syncOwnProfileLocation(viewerLocation.latitude, viewerLocation.longitude);
      setProfile((current) => current ? {
        ...current,
        locationLatitude: viewerLocation.latitude,
        locationLongitude: viewerLocation.longitude,
        distanceKm: 0,
      } : current);

      const authUserId = await requireAuthenticatedUserId();
      const seekingGender = profile.seekingGender;
      const nextDiscoveryProfiles = await fetchDiscoveryProfiles(authUserId, seekingGender, viewerLocation);
      setDiscoveryProfiles(nextDiscoveryProfiles);
    })();
  }, [viewerLocation, profile?.id, profile?.seekingGender, refreshChats]);

  useEffect(() => {
    if (activePanel !== "chat" || !profile?.profileUUID || !pb.authStore.isValid) {
      return;
    }

    const intervalId = window.setInterval(() => {
      void (async () => {
        if (typeof document !== "undefined" && document.visibilityState !== "visible") {
          return;
        }

        const nextOverview = await refreshContactUnlocks(profile);
        await refreshChats(profile, nextOverview);
      })();
    }, 6000);

    return () => {
      window.clearInterval(intervalId);
    };
  }, [activePanel, profile, refreshChats, refreshContactUnlocks]);

  function handleLogout() {
    pb.authStore.clear();
    router.replace("/");
  }

  async function handleProfileSave({ values, profileImageFiles }: ProfileFormSubmitPayload): Promise<string | null> {
    if (!authSession.isVerified) {
      return emailVerificationRequiredMessage;
    }

    try {
      const savedProfile = await saveOwnDatingProfile(profile, values);

      if (hasSelectedProfileImageFiles(profileImageFiles)) {
        await uploadPublicProfileImages(savedProfile, profileImageFiles);
      }

      const authUserId = await requireAuthenticatedUserId();
      const refreshedProfile = await fetchOwnDatingProfile(authUserId);

      if (!refreshedProfile) {
        throw new Error("Profil wurde gespeichert, konnte danach aber nicht erneut geladen werden.");
      }

      const refreshedDiscovery = await fetchDiscoveryProfiles(authUserId, refreshedProfile.seekingGender, effectiveViewerLocation(refreshedProfile));

      setProfile(refreshedProfile);
      setDiscoveryProfiles(refreshedDiscovery);
      setFeedback("");
      setDiscoveryFeedback("");
      await refreshContactUnlocks(refreshedProfile);
      await refreshChats(refreshedProfile);
      return null;
    } catch (error) {
      return userFacingProfileErrorMessage(error);
    }
  }

  async function handleChatRefresh() {
    const nextOverview = await refreshContactUnlocks(profile);
    await refreshChats(profile, nextOverview);
  }

  async function handleRequestUnlock(contact: PublicDatingProfile) {
    if (!profile) {
      return "syncFailed" as const;
    }

    if (!authSession.isVerified) {
      return "requiresEmailVerification" as const;
    }

    const result = await requestContactUnlock(profile, contact);
    const refreshedProfile = await refreshProfileState();
    if (refreshedProfile) {
      const nextOverview = await refreshContactUnlocks(refreshedProfile);
      await refreshChats(refreshedProfile, nextOverview);
    }
    return result;
  }

  async function handleAcceptUnlock(contact: PublicDatingProfile) {
    if (!profile) {
      return "syncFailed" as const;
    }

    if (!authSession.isVerified) {
      return "requiresEmailVerification" as const;
    }

    const result = await acceptIncomingUnlock(profile, contact);
    const refreshedProfile = await refreshProfileState();
    if (refreshedProfile) {
      const nextOverview = await refreshContactUnlocks(refreshedProfile);
      await refreshChats(refreshedProfile, nextOverview);
    }
    return result;
  }

  async function handleDeclineUnlock(contact: PublicDatingProfile) {
    if (!profile) {
      return false;
    }

    if (!authSession.isVerified) {
      return false;
    }

    const result = await declineIncomingUnlock(profile, contact);
    const refreshedProfile = await refreshProfileState();
    if (refreshedProfile) {
      const nextOverview = await refreshContactUnlocks(refreshedProfile);
      await refreshChats(refreshedProfile, nextOverview);
    }
    return result;
  }

  async function handleVerificationSubmitted() {
    if (!authSession.isVerified) {
      setFeedback(emailVerificationRequiredMessage);
      return;
    }

    const refreshedProfile = await refreshProfileState();
    if (refreshedProfile) {
      const nextOverview = await refreshContactUnlocks(refreshedProfile);
      await refreshChats(refreshedProfile, nextOverview);
    }
  }

  async function handleUnlockChat(contact: PublicDatingProfile): Promise<ChatUnlockPurchaseResult> {
    if (!profile) {
      return "syncFailed";
    }

    if (!authSession.isVerified) {
      return "requiresEmailVerification";
    }

    const result = await purchaseChatUnlock(profile, contact);
    const refreshedProfile = await refreshProfileState();
    if (refreshedProfile) {
      const nextOverview = await refreshContactUnlocks(refreshedProfile);
      await refreshChats(refreshedProfile, nextOverview);
    }

    return result;
  }

  async function handleSendMessage(contactProfileUUID: string, text: string): Promise<string | null> {
    if (!profile) {
      return "Dein Profil ist noch nicht geladen.";
    }

    if (!authSession.isVerified) {
      return emailVerificationRequiredMessage;
    }

    const conversation = conversations.find((item) => item.contact.profileUUID === contactProfileUUID);
    const contact = conversation?.contact ?? discoveryProfiles.find((item) => item.profileUUID === contactProfileUUID);
    if (!contact) {
      return "Der ausgewaehlte Chat konnte nicht gefunden werden.";
    }

    const hasExistingConversation = Boolean(conversation?.messages.length);
    let activeProfile = profile;
    let hasUnlockedChat = activeProfile.chatUnlockedProfileUUIDs.includes(contact.profileUUID)
      || activeProfile.unlockedContactProfileUUIDs.includes(contact.profileUUID);

    if (!hasExistingConversation && !hasUnlockedChat) {
      const refreshedProfile = await refreshProfileState();

      if (refreshedProfile) {
        activeProfile = refreshedProfile;
        hasUnlockedChat = refreshedProfile.chatUnlockedProfileUUIDs.includes(contact.profileUUID)
          || refreshedProfile.unlockedContactProfileUUIDs.includes(contact.profileUUID);
      }
    }

    if (!hasExistingConversation && !hasUnlockedChat) {
      return "Dieser Chat muss erst für 2 Token freigeschaltet werden.";
    }

    try {
      const authUserId = await requireAuthenticatedUserId();
      await sendChatMessage(text, activeProfile.profileUUID, authUserId, contact);
      await refreshChats(activeProfile);
      setSelectedChatProfileUUID(contactProfileUUID);
      return null;
    } catch (error) {
      return userFacingChatErrorMessage(error);
    }
  }

  function panelHref(panel: DashboardPanel): string {
    return panel === "home" ? "/app" : `/app/${panel}`;
  }

  function openPanel(panel: DashboardPanel) {
    setActivePanel(panel);
    router.push(panelHref(panel));
  }

  function handleOpenDiscoveryChat(profileUUID: string) {
    setSelectedChatProfileUUID(profileUUID);
    openPanel("chat");
  }

  function handleOpenDiscoveryProfile(profileUUID: string) {
    setSelectedDiscoveryProfileUUID(profileUUID);
    openPanel("discovery");
  }

  async function handlePurchaseDiscoveryChat(contact: PublicDatingProfile) {
    const result = await handleUnlockChat(contact);

    switch (result) {
      case "purchased":
      case "alreadyUnlocked":
        setDiscoveryFeedback("");
        setSelectedChatProfileUUID(contact.profileUUID);
        openPanel("chat");
        return;
      case "noTokens":
        openPanel("tokens");
        return;
      case "requiresEmailVerification":
        setDiscoveryFeedback(emailVerificationRequiredMessage);
        return;
      case "syncFailed":
        setDiscoveryFeedback("Die Chatfreigabe konnte serverseitig nicht gespeichert werden.");
        return;
    }
  }

  const isAuthenticated = authSession.isAuthenticated;
  const hasProfile = Boolean(profile?.id && profile.profileUUID);
  const authLabel = authSession.authLabel;
  const displayName = profile?.firstName || profile?.name || "Dein Profil";
  const accountStatusTitle = isAuthenticated ? "Eingeloggt" : "Nicht verbunden";
  const accountStatusDetail = !isAuthenticated
    ? "Bitte erneut anmelden."
    : hasProfile
      ? `${displayName} · ${profile?.verificationStatus ?? "offen"}`
      : `${authLabel} · Profil noch nicht angelegt.`;
  const verificationStatusLabel = hasProfile
    ? (profile?.verificationStatus ?? (isLoading ? "wird geladen" : "offen"))
    : isAuthenticated
      ? "Profil fehlt"
      : isLoading
        ? "wird geladen"
        : "offen";
  const verificationStatusDetail = hasProfile
    ? "Verifizierung aus Dating2_0"
    : isAuthenticated
      ? "Lege zuerst Dein Dating2_0-Profil an."
      : "Bitte zuerst einloggen.";
  const profileFormValues = profileToFormValues(profile, authLabel);
  const requiredGenderLabel = profile?.seekingGender === "female" ? "Frauen" : profile?.seekingGender === "male" ? "Männer" : "diversen Profilen";
  const selectedContact = conversations.find((item) => item.contact.profileUUID === selectedChatProfileUUID)?.contact
    ?? supplementalChatContacts.find((item) => item.profileUUID === selectedChatProfileUUID)
    ?? discoveryProfiles.find((item) => item.profileUUID === selectedChatProfileUUID)
    ?? null;
  const pendingIncomingCount = contactUnlockOverview?.pendingIncomingProfileUUIDs.size ?? 0;
  const pendingOutgoingCount = contactUnlockOverview?.pendingOutgoingProfileUUIDs.size ?? 0;
  const spotlightProfiles = useMemo(() => {
    return discoveryProfiles.slice(0, Math.min(discoveryProfiles.length, 6));
  }, [discoveryProfiles]);
  const knownContactsByProfileUUID = useMemo(() => {
    const contacts = [
      ...conversations.map((conversation) => conversation.contact),
      ...supplementalChatContacts,
      ...discoveryProfiles,
    ];

    return new Map(contacts.map((contact) => [contact.profileUUID, contact]));
  }, [conversations, supplementalChatContacts, discoveryProfiles]);
  const archivedContacts = useMemo(() => {
    if (!contactUnlockOverview) {
      return [];
    }

    return Array.from(contactUnlockOverview.unlockedProfileUUIDs)
      .map((profileUUID) => {
        const contact = knownContactsByProfileUUID.get(profileUUID);
        const sharedContactInfo = contactUnlockOverview.sharedContactInfoByProfileUUID.get(profileUUID) ?? null;

        if (!contact || !sharedContactInfo) {
          return null;
        }

        return {
          contact,
          sharedContactInfo,
        };
      })
      .filter((entry): entry is { contact: PublicDatingProfile; sharedContactInfo: NonNullable<ContactUnlockOverview["sharedContactInfoByProfileUUID"] extends Map<string, infer T> ? T : never> } => entry !== null)
      .sort((left, right) => left.contact.firstName.localeCompare(right.contact.firstName, "de", { sensitivity: "base" }));
  }, [contactUnlockOverview, knownContactsByProfileUUID]);
  const defaultPayPalCheckoutUrl = "/paypal-checkout";
  const payPalCheckoutUrl = process.env.NEXT_PUBLIC_PAYPAL_CHECKOUT_URL?.trim() || defaultPayPalCheckoutUrl;
  const appTiles = [
    { title: "Singles entdecken", subtitle: "Suche, Filter und neue Begegnungen", icon: "❤", accentClass: "rose", panel: "discovery" },
    { title: "Chats & Freigaben", subtitle: "Offene Anfragen, Token und Kontakte", icon: "✉", accentClass: "sky", panel: "chat" },
    { title: "Mein Profil", subtitle: "Sichtbarkeit, Angaben und Kontaktkanal", icon: "◉", accentClass: "rose", panel: "profile" },
    { title: "Verifizierung", subtitle: "Ausweise, Echtheit und Status", icon: "✓", accentClass: "sky", panel: "verification" },
    { title: "Kontaktfreigaben", subtitle: "Anfragen, Annahmen und freigegebene Daten", icon: "⇄", accentClass: "rose", panel: "unlock" },
    { title: "Token-Shop", subtitle: "10 Token fuer 5 € per PayPal kaufen", icon: "€", accentClass: "sky", panel: "tokens" },
  ] as const;
  const sectionNavigation = [
    { href: "/app", label: "Home" },
    { href: "/app/discovery", label: "Suche" },
    { href: "/app/chat", label: "Chats" },
    { href: "/app/profile", label: "Profil" },
    { href: "/app/verification", label: "Verifizierung" },
    { href: "/app/unlock", label: "Freigaben" },
    { href: "/app/tokens", label: "Token" },
  ] as const;
  const quickActions = [
    { key: "archive", label: "Archiv", icon: "□", accentClass: "sky" },
    { key: "info", label: "Info", icon: "i", accentClass: "rose" },
    { key: "trash", label: "Papierkorb", icon: "×", accentClass: "rose" },
  ] as const;

  function closePanel() {
    openPanel("home");
  }

  function closeHomeOverlay() {
    setHomeOverlay(null);
  }

  function panelTitle(panel: Exclude<DashboardPanel, "home">): string {
    switch (panel) {
      case "discovery": return "Singles entdecken";
      case "chat": return "Chats";
      case "profile": return "Mein Profil";
      case "verification": return "Verifizierung";
      case "unlock": return "Kontaktfreigaben";
      case "tokens": return "Token-Shop";
    }
  }

  function panelSubtitle(panel: DashboardPanel): string {
    switch (panel) {
      case "home":
        return "Singles entdecken, Chats verwalten und Dein Profil pflegen.";
      case "discovery":
        return "Suche mit denselben Grundfiltern wie in der iPhone-App.";
      case "chat":
        return "Alle laufenden Unterhaltungen und Chat-Freischaltungen.";
      case "profile":
        return "Dein Profil getrennt von Suche und Chat pflegen.";
      case "verification":
        return "Status und Dokumente als eigener Bereich.";
      case "unlock":
        return "Kontaktanfragen und Freigaben sauber getrennt.";
      case "tokens":
        return "Token kaufen und Guthaben aktualisieren.";
    }
  }

  async function handleRefreshAll() {
    const refreshedProfile = await refreshProfileState();
    if (refreshedProfile) {
      const nextOverview = await refreshContactUnlocks(refreshedProfile);
      await refreshChats(refreshedProfile, nextOverview);
    }
  }

  async function handleEnsureProfileForTokens() {
    if (!authSession.isVerified) {
      throw new Error(emailVerificationRequiredMessage);
    }

    const ensuredProfile = await ensureOwnDatingProfileExists(profile);
    setProfile(ensuredProfile);
    setFeedback("");
    const nextOverview = await refreshContactUnlocks(ensuredProfile);
    await refreshChats(ensuredProfile, nextOverview);
  }

  function openArchivedProfile(profileUUID: string) {
    closeHomeOverlay();
    handleOpenDiscoveryProfile(profileUUID);
  }

  const privacyInfoContent = (
    <>
      <div className="unlock-state-box sky-surface">
        <strong>Datenschutzerklaerung und freiwillige Freigabe</strong>
        <p>Die Nutzung von Dating 2.0 HomeStyle erfolgt freiwillig. Angaben in deinem Profil sowie freigegebene Kontaktinformationen werden von dir eigenverantwortlich eingegeben und nur im Rahmen der von dir genutzten App-Funktionen verarbeitet.</p>
      </div>
      <div className="home-overlay-copy">
        <p>Personenbezogene Daten wie Profilangaben, Nachrichten, Verifizierungsdaten und freiwillig hinterlegte Kontaktinformationen werden ausschliesslich fuer die Bereitstellung der App, die Vermittlung von Kontakten, die technische Sicherheit sowie fuer von dir ausgeloeste Funktionen wie Chat, Verifizierung, Tokenkauf und Kontaktfreigaben verwendet.</p>
        <p>Eine Weitergabe deiner Daten an unbeteiligte Dritte erfolgt nicht. Eine Uebermittlung findet nur statt, wenn sie fuer den technischen Betrieb, fuer eine von dir veranlasste Zahlungsabwicklung, fuer eine von dir bewusst ausgeloeste Kontaktfreigabe oder aufgrund einer gesetzlichen Verpflichtung erforderlich ist.</p>
        <p>Wenn du Kontaktdaten gegenueber anderen Nutzern freigibst, geschieht das bewusst und auf freiwilliger Basis. Ab dem Zeitpunkt der Freigabe kann Tom&apos;s Software 2.0 nicht mehr kontrollieren, wie diese Angaben durch den jeweiligen Empfaenger verwendet, gespeichert oder weitergegeben werden. Fuer die Nutzung freiwillig freigegebener Kontaktdaten zwischen Nutzern wird daher, soweit gesetzlich zulaessig, keine Verantwortung uebernommen.</p>
        <p>Du kannst deine Angaben jederzeit in deinem Profil aendern. Bereits bestaetigte Kontaktfreigaben bleiben fuer die beteiligten Nutzer im Archiv sichtbar, damit freigegebene Kontakte jederzeit nachvollziehbar bleiben.</p>
        <div className="home-overlay-actions">
          <Link className="secondary-button" href="/impressum">Zum Impressum</Link>
        </div>
      </div>
    </>
  );

  function renderHomeOverlay(): { title: string; body: ReactNode } | null {
    switch (homeOverlay) {
      case "archive":
        return {
          title: "Archiv",
          body: (
            <>
              <div className="unlock-state-box sky-surface">
                <strong>{archivedContacts.length} Kontakte archiviert</strong>
                <p>Jede bestätigte Kontaktfreigabe bleibt hier mit Profil und freigegebenen Kontaktdaten verfügbar.</p>
              </div>

              {archivedContacts.length > 0 ? (
                <div className="chat-list">
                  {archivedContacts.map(({ contact, sharedContactInfo }) => (
                    <button className="chat-list-item" key={contact.profileUUID} onClick={() => openArchivedProfile(contact.profileUUID)} type="button">
                      <div className="chat-list-avatar">
                        {contact.profileImageUrl ? <NativeImage alt={`${contact.firstName || contact.name} Profilbild`} src={contact.profileImageUrl} /> : <span>{(contact.firstName || contact.name).slice(0, 1).toUpperCase()}</span>}
                      </div>
                      <div className="chat-list-copy">
                        <strong>{contact.firstName || contact.name}</strong>
                        <span>{contact.city || "Ort offen"}</span>
                        {sharedContactInfo.email ? <small>E-Mail: {sharedContactInfo.email}</small> : null}
                        {sharedContactInfo.phoneNumber ? <small>Telefon: {sharedContactInfo.phoneNumber}</small> : null}
                      </div>
                      <div className="chat-list-badge">Archiv</div>
                    </button>
                  ))}
                </div>
              ) : (
                <div className="chat-list-empty-card">
                  <strong>Noch keine Kontakte im Archiv</strong>
                  <p>Sobald eine Kontaktfreigabe beidseitig bestätigt wurde, erscheint der Kontakt hier automatisch mit Profil und Kontaktdaten.</p>
                </div>
              )}
            </>
          ),
        };
      case "trash":
        return {
          title: "Papierkorb",
          body: <p>Gelöschte oder ausgeblendete Kontakte bekommen im Web dieselbe schnelle Ablage wie in iOS. Der Navigationsanker ist jetzt vorbereitet, die eigentliche Datenansicht folgt im nächsten Slice.</p>,
        };
      case "info":
        return {
          title: "Tom's Software 2.0",
          body: privacyInfoContent,
        };
      case null:
        return null;
    }
  }

  const homeOverlayContent = renderHomeOverlay();
  const appTitle = activePanel === "home" ? `Willkommen ${displayName}` : "";
  const appSubtitle = activePanel === "home" ? panelSubtitle(activePanel) : "";
  const activeHref = activePanel === "home" ? "/app" : `/app/${activePanel}`;
  const authEmailVerified = authSession.isVerified;

  async function handleResendEmailVerification(): Promise<void> {
    const authEmail = String((pb.authStore.record as { email?: string } | null)?.email ?? "").trim();
    if (!authEmail) {
      setPostRegisterNotice("Deine Konto-E-Mail fehlt gerade. Bitte melde Dich einmal neu an.");
      setFeedback("Deine Konto-E-Mail fehlt gerade. Bitte melde Dich einmal neu an.");
      return;
    }

    setIsResendingVerification(true);
    setPostRegisterNotice("Wir senden Deine Bestaetigungs-Mail gerade erneut.");

    try {
      await requestPocketBaseVerification(authEmail);
      setPostRegisterNotice("Die Bestaetigungs-Mail wurde erneut versendet. Bitte pruefe Postfach und Spam-Ordner.");
      setFeedback("Die Bestaetigungs-Mail wurde erneut versendet. Bitte pruefe Postfach und Spam-Ordner.");
    } catch (error) {
      const message = pocketBaseErrorMessage(error, "Die Bestaetigungs-Mail konnte gerade nicht neu versendet werden.");
      setPostRegisterNotice(message);
      setFeedback(message);
    } finally {
      setIsResendingVerification(false);
    }
  }

  function renderActivePanel() {
    switch (activePanel) {
      case "profile":
        return <ProfileForm initialValues={profileFormValues} authEmailVerified={authEmailVerified} onSubmit={handleProfileSave} />;
      case "discovery":
        return <DiscoveryFeed profiles={discoveryProfiles} requiredGenderLabel={requiredGenderLabel} isLoading={isLoading} feedback={discoveryFeedback} authEmailVerified={authEmailVerified} unlockedChatProfileUUIDs={profile?.chatUnlockedProfileUUIDs ?? []} currentTokenBalance={profile?.tokenBalance ?? 0} onPurchaseChat={handlePurchaseDiscoveryChat} onOpenChat={handleOpenDiscoveryChat} onOpenTokenShop={() => openPanel("tokens")} selectedProfileUUID={selectedDiscoveryProfileUUID} onSelectedProfileUUIDChange={setSelectedDiscoveryProfileUUID} />;
      case "unlock":
        return <ContactUnlockPanel currentProfile={profile} authEmailVerified={authEmailVerified} selectableContacts={supplementalChatContacts} selectedContact={selectedContact} overview={contactUnlockOverview} onSelectContact={(profileUUID) => setSelectedChatProfileUUID(profileUUID)} onRequestUnlock={handleRequestUnlock} onAcceptUnlock={handleAcceptUnlock} onDeclineUnlock={handleDeclineUnlock} onOpenTokenShop={() => openPanel("tokens")} />;
      case "verification":
        return <VerificationPanel profile={profile} authEmailVerified={authEmailVerified} onVerificationSubmitted={handleVerificationSubmitted} />;
      case "chat":
        return <ChatWorkspace currentProfile={profile} authEmailVerified={authEmailVerified} conversations={conversations} supplementalContacts={supplementalChatContacts} isLoading={isLoading} feedback={chatFeedback} onRefresh={handleChatRefresh} onSendMessage={handleSendMessage} onUnlockChat={handleUnlockChat} onAcceptUnlock={handleAcceptUnlock} onDeclineUnlock={handleDeclineUnlock} onOpenTokenShop={() => openPanel("tokens")} unlockOverview={contactUnlockOverview} selectedProfileUUID={selectedChatProfileUUID} onSelectedProfileUUIDChange={setSelectedChatProfileUUID} discoveryFallbackContact={discoveryProfiles.find((item) => item.profileUUID === selectedChatProfileUUID) ?? null} />;
      case "tokens":
        return <TokenShopPanel isAuthenticated={isAuthenticated} authEmailVerified={authEmailVerified} hasProfile={hasProfile} authUserId={profile?.authUserId ?? authSession.authUserId} tokenBalance={profile?.tokenBalance ?? 0} payPalUrl={payPalCheckoutUrl} onEnsureProfile={handleEnsureProfileForTokens} onRefreshBalance={handleRefreshAll} onOpenProfile={() => openPanel("profile")} />;
      case "home":
        return null;
    }
  }

  return (
    <AppShell title={appTitle} subtitle={appSubtitle} authLabel={authLabel} tokenBalance={profile?.tokenBalance} onLogout={handleLogout} navigationItems={[...sectionNavigation]} activeHref={activeHref}>
      {activePanel === "home" ? (
        <>
      <section className="server-chip-row">
        <article className={`server-chip-card ${isAuthenticated ? "online" : "offline"}`}>
          <div>
            <p className="server-chip-kicker">Konto</p>
            <strong>{accountStatusTitle}</strong>
            <p>{accountStatusDetail}</p>
          </div>
          <button className="chip-action" onClick={handleLogout} type="button">Logout</button>
        </article>
        {profile && !authEmailVerified ? <article className="server-chip-card offline"><div><p className="server-chip-kicker">E-Mail</p><strong>Bitte bestaetigen</strong><p>{postRegisterNotice || "Wir haben Deinem Konto eine Bestaetigungs-Mail geschickt. Bitte pruefe Postfach und Spam-Ordner."}</p></div><button className="chip-action" disabled={isResendingVerification} onClick={handleResendEmailVerification} type="button">{isResendingVerification ? "Wird gesendet..." : "Mail erneut senden"}</button></article> : null}
        {pendingIncomingCount > 0 ? <button className="incoming-request-card" onClick={() => openPanel("unlock")} type="button"><div className="incoming-request-icon">↘</div><div><strong>{pendingIncomingCount === 1 ? "Neue Kontaktanfrage" : "Neue Kontaktanfragen"}</strong><p>{pendingIncomingCount === 1 ? "Eine Person wartet auf deine Freigabe." : `${pendingIncomingCount} Personen warten auf deine Freigabe.`}</p></div></button> : null}
        {profile?.verificationStatus !== "verified" ? <button className="verification-warning-card" onClick={() => openPanel("verification")} type="button"><strong>Verifizierung noch offen</strong><p>Reiche jetzt deine Unterlagen ein, damit alle Funktionen vollständig freigeschaltet werden.</p></button> : null}
      </section>

      <section className="ios-hero-card">
        <div className="hero-orb hero-orb-left" aria-hidden="true" />
        <div className="hero-orb hero-orb-right" aria-hidden="true" />
        <div className="app-home-brand-stage">
          <div className="hero-copy-block">
            <p className="section-kicker rose">HomeStyle</p>
            <h2>Neue Matches, klarer Fokus</h2>
            <p>Entdecke Singles, verwalte Freigaben und halte dein Profil aktuell. Die Web-App spiegelt jetzt den Aufbau deiner iPhone-App deutlich enger und trägt dieselbe Markenoptik.</p>
            <div className="hero-badges"><span>{discoveryProfiles.length} Singles</span><span>{conversations.length} aktive Chats</span><span>{isAuthenticated ? (hasProfile ? "Aktiv" : "Profil fehlt") : "Offline"}</span></div>
          </div>

          <div className="app-home-brand-stack">
            <Image alt="Dating 2.0 HomeStyle Logo" className="app-home-brand-badge" height={96} src="/brand/dating-badge.svg" width={96} />
            <div className="app-home-brand-copy">
              <strong>APP.TOBEDE.COM</strong>
              <span>Dein Match. Dein Style. Dein Moment.</span>
            </div>
          </div>
        </div>
      </section>

      <section className="home-quick-actions-row" aria-label="Schnellaktionen">
        {quickActions.map((action) => (
          <button className={`home-quick-action ${action.accentClass}`} key={action.key} onClick={() => setHomeOverlay(action.key)} type="button">
            <span className="home-quick-action-icon" aria-hidden="true">{action.icon}</span>
            <strong>{action.label}</strong>
          </button>
        ))}
      </section>

      <div className="app-grid home-stats-grid">
        <article className="dashboard-card stat-card red"><span>Status</span><strong>{verificationStatusLabel}</strong><p>{verificationStatusDetail}</p></article>
        <button className="dashboard-card stat-card blue stat-card-button" onClick={() => openPanel("tokens")} type="button"><span>Token</span><strong>{profile?.tokenBalance ?? 0}</strong><p>Aktueller Serverstand</p></button>
        <article className="dashboard-card stat-card amber"><span>Offen</span><strong>{pendingIncomingCount + pendingOutgoingCount}</strong><p>Freigaben im Umlauf</p></article>
        <article className="dashboard-card stat-card neutral"><span>Chats</span><strong>{conversations.length}</strong><p>Aktive Unterhaltungen</p></article>
      </div>

      {!isLoading && !hasProfile ? <section className="setup-journey-card"><div><p className="section-kicker rose">Startklar machen</p><h2>Dein Profil ist noch nicht komplett</h2><p>Ohne gespeichertes Dating-Profil bleiben Discovery und Chats unpersönlich. Token kannst Du trotzdem schon kaufen; Dein privates Profil wird bei Bedarf serverseitig vorbereitet.</p></div><div className="setup-journey-actions"><button className="primary-button setup-action-button" onClick={() => openPanel("profile")} type="button">Profil anlegen</button><button className="secondary-button" onClick={() => openPanel("verification")} type="button">Verifizierung öffnen</button></div></section> : null}

      <section className="spotlight-section-card">
        <div className="section-heading"><div><h2>Heute spannend</h2><p>{spotlightProfiles.length} zufällige Picks aus deinem aktuellen Discovery-Feed.</p></div></div>
        <div className="spotlight-grid" aria-label="Heute spannende Profile">
            {spotlightProfiles.map((candidate) => (
              <button className="spotlight-card" key={candidate.profileUUID} onClick={() => handleOpenDiscoveryProfile(candidate.profileUUID)} type="button">
                <div className="spotlight-media" aria-hidden="true">{candidate.profileImageUrl ? <NativeImage alt="" className="spotlight-photo" decoding="sync" loading="eager" src={candidate.profileImageUrl} /> : <div className="spotlight-avatar">{(candidate.firstName || candidate.name || "?").slice(0, 1).toUpperCase()}</div>}</div>
                <div className="spotlight-gradient" aria-hidden="true" />
                <div className="spotlight-content"><strong>{candidate.firstName || candidate.name}, {candidate.age}</strong><span>{candidate.city || "Ort offen"} · {candidate.heightCm} cm · {candidate.weightKg} kg</span><p>{candidate.searchingFor || candidate.bio || "Mehr Details im Profil."}</p><div className="hero-badges compact"><span>{candidate.gender}</span><span>{candidate.distanceKm} km</span></div></div>
              </button>
            ))}
        </div>
        {!isLoading && spotlightProfiles.length === 0 ? <div className="home-empty-callout"><div><strong>Noch keine Spotlight-Profile sichtbar</strong><p>{hasProfile ? "Sobald passende Profile aus Dating2_0 geladen sind, erscheinen sie hier mit Bild und Direktzugang ins Profil." : "Lege zuerst dein Profil an. Danach kann die Suche passende Profile mit Bildern und Distanzen laden."}</p></div><button className="secondary-button" onClick={() => openPanel(hasProfile ? "discovery" : "profile")} type="button">{hasProfile ? "Zur Suche" : "Profil öffnen"}</button></div> : null}
      </section>

      <section className="tiles-stack">
        {appTiles.map((tile) => (
          <button className={`home-tile ${tile.accentClass}`} key={tile.title} onClick={() => openPanel(tile.panel)} type="button">
            <div className="home-tile-icon">{tile.icon}</div>
            <div className="home-tile-copy"><strong>{tile.title}</strong><span>{tile.subtitle}</span></div>
            <div className="home-tile-arrow">→</div>
          </button>
        ))}
      </section>

      <button className="footer-info-card" onClick={() => setHomeOverlay("info")} type="button">
        <div className="footer-info-badge" aria-hidden="true">⌘</div>
        <div className="footer-info-copy"><strong>Tom&apos;s Software 2.0</strong><span>Datenschutz, freiwillige Freigaben und Hinweise zur Datenverwendung</span></div>
        <div className="footer-info-arrow" aria-hidden="true">i</div>
      </button>

      {homeOverlayContent ? <div className="home-overlay-backdrop" onClick={closeHomeOverlay} role="presentation"><section className="home-overlay-card" onClick={(event) => event.stopPropagation()} role="dialog" aria-modal="true"><header className="home-overlay-header"><div><p className="section-kicker sky">HomeStyle</p><h2>{homeOverlayContent.title}</h2></div><button className="secondary-button" onClick={closeHomeOverlay} type="button">Schließen</button></header>{homeOverlayContent.body}</section></div> : null}
        </>
      ) : null}

      {activePanel !== "home" ? <section className="panel-route-shell"><div className="panel-route-body">{renderActivePanel()}</div></section> : null}

      <nav className="tab-bar-web" aria-label="Schnellnavigation">
        <button className={activePanel === "home" ? "active" : undefined} onClick={() => openPanel("home")} type="button"><span>⌂</span><strong>Home</strong></button>
        <button className={activePanel === "discovery" ? "active" : undefined} onClick={() => openPanel("discovery")} type="button"><span>◌</span><strong>Suche</strong></button>
        <button className={activePanel === "chat" ? "active" : undefined} onClick={() => openPanel("chat")} type="button"><span>✉</span><strong>Chats</strong></button>
        <button className={activePanel === "profile" ? "active" : undefined} onClick={() => openPanel("profile")} type="button"><span>◉</span><strong>Profil</strong></button>
      </nav>
    </AppShell>
  );
}