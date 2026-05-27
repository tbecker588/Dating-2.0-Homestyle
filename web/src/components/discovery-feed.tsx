"use client";

import { useEffect, useMemo, useState } from "react";
import type { PublicDatingProfile } from "@/lib/dating-profile";
import { NativeImage } from "@/components/native-image";

type DiscoveryFeedProps = {
  profiles: PublicDatingProfile[];
  requiredGenderLabel: string;
  isLoading: boolean;
  feedback: string;
  authEmailVerified: boolean;
  unlockedChatProfileUUIDs: string[];
  currentTokenBalance: number;
  onPurchaseChat: (profile: PublicDatingProfile) => Promise<void>;
  onOpenChat: (profileUUID: string) => void;
  onOpenTokenShop: () => void;
  selectedProfileUUID?: string;
  onSelectedProfileUUIDChange?: (profileUUID: string) => void;
};

function verificationLabel(status: string): string {
  return status === "verified" ? "Verifiziert" : "Offen";
}

export function DiscoveryFeed({ profiles, requiredGenderLabel, isLoading, feedback, authEmailVerified, unlockedChatProfileUUIDs, currentTokenBalance, onPurchaseChat, onOpenChat, onOpenTokenShop, selectedProfileUUID, onSelectedProfileUUIDChange }: DiscoveryFeedProps) {
  const [cityQuery, setCityQuery] = useState("");
  const [occupationQuery, setOccupationQuery] = useState("");
  const [verifiedOnly, setVerifiedOnly] = useState(false);
  const [minAge, setMinAge] = useState("15");
  const [maxAge, setMaxAge] = useState("60");
  const [maxDistanceKm, setMaxDistanceKm] = useState("150");
  const [minHeightCm, setMinHeightCm] = useState("140");
  const [selectedHobby, setSelectedHobby] = useState("");
  const [selectedTrait, setSelectedTrait] = useState("");
  const [sortMode, setSortMode] = useState<"match" | "distance" | "recent">("match");
  const [selectedProfile, setSelectedProfile] = useState<PublicDatingProfile | null>(null);
  const [fullscreenImageProfile, setFullscreenImageProfile] = useState<PublicDatingProfile | null>(null);
  const [selectedProfileImageIndex, setSelectedProfileImageIndex] = useState(0);
  const [pendingChatProfileUUID, setPendingChatProfileUUID] = useState("");
  const [actionFeedback, setActionFeedback] = useState("");
  const [hasCompletedInitialLoad, setHasCompletedInitialLoad] = useState(false);
  const unlockedChatSet = useMemo(() => new Set(unlockedChatProfileUUIDs), [unlockedChatProfileUUIDs]);

  const selectedProfileImages = selectedProfile?.profileImageUrls?.filter(Boolean) ?? [];
  const fullscreenImageURL = fullscreenImageProfile?.profileImageUrls?.[selectedProfileImageIndex] ?? fullscreenImageProfile?.profileImageUrl ?? "";
  const fullscreenImageLabel = fullscreenImageProfile?.firstName || fullscreenImageProfile?.name || "Profil";

  useEffect(() => {
    if (!isLoading) {
      setHasCompletedInitialLoad(true);
    }
  }, [isLoading]);

  useEffect(() => {
    if (!selectedProfileUUID) {
      return;
    }

    const matchedProfile = profiles.find((profile) => profile.profileUUID === selectedProfileUUID);
    if (!matchedProfile) {
      return;
    }

    setSelectedProfile(matchedProfile);
    setSelectedProfileImageIndex(0);
  }, [profiles, selectedProfileUUID]);

  function closeSelectedProfile() {
    setSelectedProfile(null);
    setFullscreenImageProfile(null);
    onSelectedProfileUUIDChange?.("");
  }

  function openProfile(profile: PublicDatingProfile) {
    setSelectedProfile(profile);
    setSelectedProfileImageIndex(0);
  }

  function openFullscreen(profile: PublicDatingProfile, imageIndex: number) {
    setFullscreenImageProfile(profile);
    setSelectedProfileImageIndex(imageIndex);
  }

  function showPreviousImage() {
    if (!selectedProfileImages.length) {
      return;
    }

    setSelectedProfileImageIndex((current) => (current - 1 + selectedProfileImages.length) % selectedProfileImages.length);
  }

  function showNextImage() {
    if (!selectedProfileImages.length) {
      return;
    }

    setSelectedProfileImageIndex((current) => (current + 1) % selectedProfileImages.length);
  }

  function chatButtonLabel(profile: PublicDatingProfile): string {
    if (unlockedChatSet.has(profile.profileUUID)) {
      return "Chat öffnen";
    }

    return currentTokenBalance >= 2 ? "Chat fuer 2 Token" : "10 Token fuer 5,00 EUR kaufen";
  }

  async function handleChatEntry(profile: PublicDatingProfile) {
    if (!authEmailVerified) {
      setActionFeedback("Bitte bestätige zuerst Deine E-Mail-Adresse. Solange Dein Konto nicht bestätigt ist, bleibt die Seite im Read-only-Modus.");
      return;
    }

    const profileUUID = profile.profileUUID;

    if (unlockedChatSet.has(profileUUID) || currentTokenBalance >= 2) {
      if (unlockedChatSet.has(profileUUID)) {
        setActionFeedback("");
        onOpenChat(profileUUID);
        return;
      }

      setPendingChatProfileUUID(profileUUID);
      await onPurchaseChat(profile);
      setPendingChatProfileUUID("");
      return;
    }

    setActionFeedback("");
    onOpenTokenShop();
  }

  function resetFilters() {
    setCityQuery("");
    setOccupationQuery("");
    setVerifiedOnly(false);
    setMinAge("15");
    setMaxAge("60");
    setMaxDistanceKm("150");
    setMinHeightCm("140");
    setSelectedHobby("");
    setSelectedTrait("");
    setSortMode("match");
  }

  const hasActiveFilters = cityQuery.trim().length > 0
    || occupationQuery.trim().length > 0
    || verifiedOnly
    || minAge !== "15"
    || maxAge !== "60"
    || maxDistanceKm !== "150"
    || minHeightCm !== "140"
    || selectedHobby !== ""
    || selectedTrait !== ""
    || sortMode !== "match";

  const hobbyOptions = useMemo(
    () => Array.from(new Set(profiles.flatMap((profile) => profile.hobbies))).sort((left, right) => left.localeCompare(right, "de")),
    [profiles],
  );
  const traitOptions = useMemo(
    () => Array.from(new Set(profiles.flatMap((profile) => profile.personalityTraits))).sort((left, right) => left.localeCompare(right, "de")),
    [profiles],
  );

  const visibleProfiles = useMemo(() => {
    const normalizedCity = cityQuery.trim().toLowerCase();
    const normalizedOccupation = occupationQuery.trim().toLowerCase();
    const parsedMinAge = Number(minAge);
    const parsedMaxAge = Number(maxAge);
    const parsedMaxDistance = Number(maxDistanceKm);
    const parsedMinHeight = Number(minHeightCm);
    const minAgeLimit = Number.isFinite(parsedMinAge) ? parsedMinAge : 15;
    const maxAgeLimit = Number.isFinite(parsedMaxAge) ? parsedMaxAge : 60;
    const maxDistanceLimit = Number.isFinite(parsedMaxDistance) ? parsedMaxDistance : 150;
    const minHeightLimit = Number.isFinite(parsedMinHeight) ? parsedMinHeight : 140;

    return profiles
      .filter((profile) => {
        const cityMatch = !normalizedCity || profile.city.toLowerCase().includes(normalizedCity);
        const occupationMatch = !normalizedOccupation || profile.occupation.toLowerCase().includes(normalizedOccupation);
        const verificationMatch = !verifiedOnly || profile.verificationStatus === "verified";
        const ageMatch = profile.age >= minAgeLimit && profile.age <= maxAgeLimit;
        const distanceMatch = profile.distanceKm <= maxDistanceLimit;
        const heightMatch = profile.heightCm >= minHeightLimit;
        const hobbyMatch = !selectedHobby || profile.hobbies.includes(selectedHobby);
        const traitMatch = !selectedTrait || profile.personalityTraits.includes(selectedTrait);

        return cityMatch && occupationMatch && verificationMatch && ageMatch && distanceMatch && heightMatch && hobbyMatch && traitMatch;
      })
      .sort((left, right) => {
        if (sortMode === "distance") {
          return left.distanceKm - right.distanceKm;
        }

        if (sortMode === "recent") {
          return left.age - right.age;
        }

        const leftScore = (left.verificationStatus === "verified" ? 40 : 0) + Math.max(0, 150 - left.distanceKm) + left.hobbies.length * 3 + left.personalityTraits.length * 2;
        const rightScore = (right.verificationStatus === "verified" ? 40 : 0) + Math.max(0, 150 - right.distanceKm) + right.hobbies.length * 3 + right.personalityTraits.length * 2;
        return rightScore - leftScore;
      });
  }, [cityQuery, maxAge, maxDistanceKm, minAge, minHeightCm, occupationQuery, profiles, selectedHobby, selectedTrait, sortMode, verifiedOnly]);

  const showLoading = isLoading && !hasCompletedInitialLoad;
  const showNoResults = hasCompletedInitialLoad && !showLoading && !feedback && profiles.length > 0 && visibleProfiles.length === 0;

  return (
    <section className="dashboard-card detail-card discovery-section">
      <div className="section-heading">
        <div>
          <p className="section-kicker rose">Heute spannend</p>
          <h2>Discovery</h2>
          <p>Der Feed zieht Profile aus Dating2_0. Jetzt mit echter Suche nach {requiredGenderLabel}, Stadt, Beruf, Verifizierung, Distanz, Alter, Groesse, Hobbys und Charakter.</p>
        </div>

        <div className="section-header-pill rose">{visibleProfiles.length} sichtbar</div>
      </div>

      <div className="discovery-filterbar surface-panel rose-surface">
        <label className="field compact-field">
          <span>Min. Alter</span>
          <input min="15" max="99" name="minAge" type="number" value={minAge} onChange={(event) => setMinAge(event.target.value)} />
        </label>

        <label className="field compact-field">
          <span>Stadt</span>
          <input
            name="cityQuery"
            type="text"
            value={cityQuery}
            onChange={(event) => setCityQuery(event.target.value)}
            placeholder="Hamburg"
          />
        </label>

        <label className="field compact-field">
          <span>Max. Alter</span>
          <input
            min="15"
            max="99"
            name="maxAge"
            type="number"
            value={maxAge}
            onChange={(event) => setMaxAge(event.target.value)}
          />
        </label>

        <label className="field compact-field">
          <span>Max. Distanz</span>
          <input min="1" max="500" name="maxDistanceKm" type="number" value={maxDistanceKm} onChange={(event) => setMaxDistanceKm(event.target.value)} />
        </label>

        <label className="field compact-field">
          <span>Min. Groesse</span>
          <input min="120" max="230" name="minHeightCm" type="number" value={minHeightCm} onChange={(event) => setMinHeightCm(event.target.value)} />
        </label>

        <label className="field compact-field">
          <span>Beruf</span>
          <input name="occupationQuery" type="text" value={occupationQuery} onChange={(event) => setOccupationQuery(event.target.value)} placeholder="Design, Pflege, Technik" />
        </label>

        <label className="field compact-field">
          <span>Hobby</span>
          <select name="selectedHobby" onChange={(event) => setSelectedHobby(event.target.value)} value={selectedHobby}>
            <option value="">Alle</option>
            {hobbyOptions.map((option) => (
              <option key={option} value={option}>{option}</option>
            ))}
          </select>
        </label>

        <label className="field compact-field">
          <span>Charakter</span>
          <select name="selectedTrait" onChange={(event) => setSelectedTrait(event.target.value)} value={selectedTrait}>
            <option value="">Alle</option>
            {traitOptions.map((option) => (
              <option key={option} value={option}>{option}</option>
            ))}
          </select>
        </label>

        <label className="field compact-field">
          <span>Sortierung</span>
          <select name="sortMode" onChange={(event) => setSortMode(event.target.value as "match" | "distance" | "recent")} value={sortMode}>
            <option value="match">Bester Match</option>
            <option value="distance">Naechste zuerst</option>
            <option value="recent">Juenger zuerst</option>
          </select>
        </label>

        <label className="checkbox-field">
          <input checked={verifiedOnly} onChange={(event) => setVerifiedOnly(event.target.checked)} type="checkbox" />
          <span>Nur verifiziert</span>
        </label>

        <button className="secondary-button discovery-reset-button" disabled={!hasActiveFilters} onClick={resetFilters} type="button">
          Filter zurücksetzen
        </button>
      </div>

      {!authEmailVerified ? <p className="feedback info">Discovery bleibt sichtbar. Aktionen wie Chat-Freischaltung sind erst nach bestätigter E-Mail möglich.</p> : null}
      {showLoading ? <p>Discovery wird geladen...</p> : null}
      {feedback ? <p className="feedback info">{feedback}</p> : null}
      {actionFeedback ? <p className="feedback error">{actionFeedback}</p> : null}
      {showNoResults ? <p>Gerade passt kein Profil auf diese Filter.</p> : null}

      <div className="discovery-grid">
        {visibleProfiles.map((profile) => (
          <article className="discovery-card" key={profile.id}>
            <div className="discovery-card-hero">
              <div className="profile-visual-shell discovery-card-image-shell">
                {profile.profileImageUrl ? (
                  <NativeImage
                    alt={`${profile.firstName || profile.name} Profilbild`}
                    className="profile-photo discovery-card-photo"
                    src={profile.profileImageUrl}
                  />
                ) : (
                  <div className="profile-avatar">{(profile.firstName || profile.name || "?").slice(0, 1).toUpperCase()}</div>
                )}
              </div>
              <div className="discovery-chip-stack">
                <span>{verificationLabel(profile.verificationStatus)}</span>
                <span>{profile.distanceKm} km</span>
              </div>
            </div>

            <div className="discovery-card-body">
              <div className="discovery-headline">
                <h3>{profile.firstName || profile.name}</h3>
                <span>{profile.age}</span>
              </div>

              <div className="meta-row">
                <span>{profile.city || "Ort offen"}</span>
                <span>{profile.gender}</span>
                <span>{profile.heightCm} cm</span>
                <span>{profile.weightKg} kg</span>
                <span>{profile.distanceKm} km</span>
              </div>

              <p className="discovery-copy">{profile.searchingFor || "Ohne Suchtext"}</p>
              <p className="discovery-copy soft">{profile.bio || profile.occupation || "Mehr Felder folgen im nächsten Web-Schritt."}</p>
              {profile.hobbies.length > 0 ? (
                <div className="tag-row">
                  {profile.hobbies.slice(0, 3).map((hobby) => (
                    <span className="profile-tag" key={hobby}>{hobby}</span>
                  ))}
                </div>
              ) : null}

              <div className="discovery-actions">
                <button className="secondary-button" onClick={() => openProfile(profile)} type="button">
                  Profil ansehen
                </button>
                <button className="primary-button discovery-chat-button" disabled={pendingChatProfileUUID === profile.profileUUID} onClick={() => void handleChatEntry(profile)} type="button">
                  {chatButtonLabel(profile)}
                </button>
              </div>
            </div>
          </article>
        ))}
      </div>

      {selectedProfile ? (
        <div className="profile-modal-backdrop" onClick={closeSelectedProfile} role="presentation">
          <div className="profile-modal" onClick={(event) => event.stopPropagation()} role="dialog" aria-modal="true">
            <div className="profile-modal-header">
              <div>
                <p className="eyebrow">Discovery-Profil</p>
                <h3>{selectedProfile.firstName || selectedProfile.name}</h3>
                <p className="profile-modal-subline">
                  {selectedProfile.age} Jahre · {selectedProfile.city || "Ort offen"} · {selectedProfile.heightCm} cm · {selectedProfile.weightKg} kg · {verificationLabel(selectedProfile.verificationStatus)}
                </p>
              </div>

              <button className="secondary-button" onClick={closeSelectedProfile} type="button">
                Schließen
              </button>
            </div>

            <div className="profile-modal-grid">
              <div className="profile-modal-hero">
                <button
                  className="profile-modal-image-button"
                  onClick={() => selectedProfileImages.length > 0 && openFullscreen(selectedProfile, selectedProfileImageIndex)}
                  type="button"
                >
                  <div className="profile-visual-shell large profile-modal-image-shell">
                    {selectedProfileImages.length > 0 ? (
                      <NativeImage alt={`${selectedProfile.firstName || selectedProfile.name} Profilbild`} className="profile-photo large profile-modal-image" src={selectedProfileImages[selectedProfileImageIndex]} />
                    ) : (
                      <div className="profile-avatar large">{(selectedProfile.firstName || selectedProfile.name || "?").slice(0, 1).toUpperCase()}</div>
                    )}
                  </div>
                </button>
                {selectedProfileImages.length > 1 ? (
                  <div className="profile-modal-gallery-controls">
                    <button className="secondary-button" onClick={showPreviousImage} type="button">
                      Zurück
                    </button>
                    <span className="profile-modal-gallery-count">{selectedProfileImageIndex + 1} / {selectedProfileImages.length}</span>
                    <button className="secondary-button" onClick={showNextImage} type="button">
                      Weiter
                    </button>
                  </div>
                ) : null}
                {selectedProfileImages.length > 1 ? (
                  <div className="profile-modal-gallery-dots" role="tablist" aria-label="Profilbilder">
                    {selectedProfileImages.map((imageUrl, index) => (
                      <button
                        aria-label={`Profilbild ${index + 1}`}
                        className={index === selectedProfileImageIndex ? "profile-modal-gallery-dot active" : "profile-modal-gallery-dot"}
                        key={imageUrl}
                        onClick={() => setSelectedProfileImageIndex(index)}
                        type="button"
                      />
                    ))}
                  </div>
                ) : null}
                <div className="meta-row">
                  <span>{selectedProfile.distanceKm} km</span>
                  <span>{selectedProfile.gender}</span>
                  <span>sucht {selectedProfile.seekingGender}</span>
                </div>
              </div>

              <div className="profile-modal-content">
                <div className="profile-fact-grid">
                  <div>
                    <strong>Suche</strong>
                    <p>{selectedProfile.searchingFor || "Noch offen"}</p>
                  </div>
                  <div>
                    <strong>Beruf</strong>
                    <p>{selectedProfile.occupation || "Keine Angabe"}</p>
                  </div>
                  <div>
                    <strong>Hobbys</strong>
                    <p>{selectedProfile.hobbies.length > 0 ? selectedProfile.hobbies.join(", ") : "Keine Angabe"}</p>
                  </div>
                  <div>
                    <strong>Charakter</strong>
                    <p>{selectedProfile.personalityTraits.length > 0 ? selectedProfile.personalityTraits.join(", ") : "Keine Angabe"}</p>
                  </div>
                  <div>
                    <strong>Bio</strong>
                    <p>{selectedProfile.bio || "Noch kein Beschreibungstext vorhanden."}</p>
                  </div>
                </div>

                <div className="discovery-actions modal-actions">
                  <button className="primary-button discovery-chat-button" disabled={pendingChatProfileUUID === selectedProfile.profileUUID} onClick={() => void handleChatEntry(selectedProfile)} type="button">
                    {unlockedChatSet.has(selectedProfile.profileUUID) ? `Chat mit ${selectedProfile.firstName || selectedProfile.name}` : chatButtonLabel(selectedProfile)}
                  </button>
                </div>
                {actionFeedback ? <p className="feedback error">{actionFeedback}</p> : null}
              </div>
            </div>
          </div>
        </div>
      ) : null}

      {fullscreenImageURL ? (
        <div className="profile-image-lightbox-backdrop" onClick={() => setFullscreenImageProfile(null)} role="presentation">
          <div className="profile-image-lightbox" onClick={(event) => event.stopPropagation()} role="dialog" aria-modal="true" aria-label="Profilbild Vollansicht">
            <button className="secondary-button profile-image-lightbox-close" onClick={() => setFullscreenImageProfile(null)} type="button">
              Schließen
            </button>
            {fullscreenImageProfile && fullscreenImageProfile.profileImageUrls.length > 1 ? (
              <div className="profile-image-lightbox-nav">
                <button className="secondary-button" onClick={showPreviousImage} type="button">
                  Zurück
                </button>
                <span className="profile-image-lightbox-count">{selectedProfileImageIndex + 1} / {fullscreenImageProfile.profileImageUrls.length}</span>
                <button className="secondary-button" onClick={showNextImage} type="button">
                  Weiter
                </button>
              </div>
            ) : null}
            <NativeImage alt={`${fullscreenImageLabel} Profilbild Vollansicht`} className="profile-image-lightbox-photo" src={fullscreenImageURL} />
          </div>
        </div>
      ) : null}
    </section>
  );
}