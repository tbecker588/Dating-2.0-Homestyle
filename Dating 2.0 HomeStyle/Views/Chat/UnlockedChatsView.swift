import Combine
import SwiftUI

struct UnlockedChatsView: View {
    @EnvironmentObject private var unlockManager: UnlockContactManager
    @State private var supplementalProfiles: [UserProfile] = []

    let profiles: [UserProfile]

    private let profileService = PocketBaseProfileService()

    private var currentUserIsVerified: Bool {
        unlockManager.currentUserVerificationStatus() == .verified
    }

    private var trackedProfileIDs: Set<UUID> {
        unlockManager.unlockedContacts
            .union(unlockManager.chatUnlockedContacts)
            .union(unlockManager.pendingOutgoingContacts)
            .union(unlockManager.pendingIncomingContacts)
    }

    private var availableProfiles: [UserProfile] {
        _ = trackedProfileIDs
        let mergedProfiles = profiles + supplementalProfiles
        let serverVisibleProfiles = mergedProfiles.filter {
            guard let authUserId = $0.authUserId, !authUserId.isEmpty else {
                return false
            }

            return unlockManager.serverVisibleChatAuthUserIDs.contains(authUserId)
        }

        return Array(
            (mergedProfiles + serverVisibleProfiles)
                .reduce(into: [UUID: UserProfile]()) { partialResult, profile in
                    partialResult[profile.id] = profile
                }
                .values
        )
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var chatProfiles: [UserProfile] {
        availableProfiles.filter {
            currentUserIsVerified
                && $0.effectiveVerificationStatus == .verified
                && unlockManager.canChat(with: $0)
        }
    }

    private var unresolvedChatProfileIDs: [UUID] {
        let resolvedIDs = Set(chatProfiles.map(\.id))
        return unlockManager.unlockedContacts
            .union(unlockManager.chatUnlockedContacts)
            .subtracting(resolvedIDs)
            .sorted { $0.uuidString < $1.uuidString }
    }

    private var pendingProfiles: [UserProfile] {
        availableProfiles.filter { unlockManager.isPending(contactID: $0.id) }
    }

    private var unresolvedOutgoingPendingIDs: [UUID] {
        let resolvedIDs = Set(pendingProfiles.map(\.id))
        return unlockManager.pendingOutgoingContacts
            .subtracting(resolvedIDs)
            .sorted { $0.uuidString < $1.uuidString }
    }

    private var incomingPendingProfiles: [UserProfile] {
        availableProfiles.filter { unlockManager.isIncomingPending(contactID: $0.id) }
    }

    private var unresolvedIncomingPendingIDs: [UUID] {
        let resolvedIDs = Set(incomingPendingProfiles.map(\.id))
        return unlockManager.pendingIncomingContacts
            .subtracting(resolvedIDs)
            .sorted { $0.uuidString < $1.uuidString }
    }

    private var unlockedContactProfiles: [UserProfile] {
        availableProfiles.filter {
            currentUserIsVerified
                && $0.effectiveVerificationStatus == .verified
                && unlockManager.isUnlocked(contactID: $0.id)
        }
    }

    var body: some View {
        List {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Token-Guthaben")
                            .font(.headline)
                        Text("\(unlockManager.tokenBalance) Token verfuegbar")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(unlockManager.isPurchasingTokenPack ? "Kauf wird verarbeitet..." : "10 Token kaufen") {
                        Task {
                            _ = await unlockManager.purchaseTokenPack()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(unlockManager.isPurchasingTokenPack)
                }
            }

            if !currentUserIsVerified {
                Section {
                    Text("Chats und Kontaktfreigaben werden erst sichtbar, wenn dein eigenes Profil verifiziert ist.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            if !pendingProfiles.isEmpty {
                Section("Offene Freigaben") {
                    ForEach(pendingProfiles) { profile in
                        HStack(spacing: 12) {
                            ContactThumbnail(profile: profile, tint: .orange)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(profile.name)
                                    .font(.headline)
                                Text("Kontaktanfrage gesendet - 1 Token erst bei beidseitiger Freigabe")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            if !unresolvedOutgoingPendingIDs.isEmpty {
                Section("Offene Freigaben") {
                    ForEach(unresolvedOutgoingPendingIDs, id: \.self) { profileID in
                        let placeholderProfile = placeholderProfile(for: profileID)

                        HStack(spacing: 12) {
                            ContactThumbnail(profile: placeholderProfile, tint: .orange)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(placeholderProfile.name)
                                    .font(.headline)
                                Text("Kontaktanfrage gesendet. Das Profil wird noch vom Server geladen.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            if !incomingPendingProfiles.isEmpty {
                Section("Eingehende Kontaktanfragen") {
                    ForEach(incomingPendingProfiles) { profile in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 12) {
                                ContactThumbnail(profile: profile, tint: .pink)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(profile.name)
                                        .font(.headline)
                                    Text("Moechte deine Kontaktdaten freischalten. Bei Annahme wird 1 Token verbraucht.")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            HStack {
                                Button("Ablehnen") {
                                    Task {
                                        _ = await unlockManager.declineIncomingUnlock(profile: profile)
                                    }
                                }
                                .buttonStyle(.bordered)

                                Spacer()

                                NavigationLink("Annehmen") {
                                    ChatView(profile: profile, initialIncomingRequest: true)
                                }
                                .buttonStyle(.borderedProminent)
                            }

                            Text("Die Auswahl von E-Mail oder Telefonnummer erfolgt im naechsten Schritt.")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            if !currentUserIsVerified || profile.effectiveVerificationStatus != .verified {
                                Text("Die Anfrage ist sichtbar, aber die Freigabe ist erst moeglich, wenn beide Profile verifiziert sind.")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }

            if !unresolvedIncomingPendingIDs.isEmpty {
                Section("Eingehende Kontaktanfragen") {
                    ForEach(unresolvedIncomingPendingIDs, id: \.self) { profileID in
                        let placeholderProfile = placeholderProfile(for: profileID)

                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 12) {
                                ContactThumbnail(profile: placeholderProfile, tint: .pink)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(placeholderProfile.name)
                                        .font(.headline)
                                    Text("Profil wird noch vom Server geladen. Du kannst die Anfrage bereits oeffnen.")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            NavigationLink("Anfrage oeffnen") {
                                ChatView(profile: placeholderProfile, initialIncomingRequest: true)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }

            if !unresolvedChatProfileIDs.isEmpty {
                Section("Chats aktiv") {
                    ForEach(unresolvedChatProfileIDs, id: \.self) { profileID in
                        let placeholderProfile = placeholderProfile(for: profileID)

                        NavigationLink {
                            ChatView(profile: placeholderProfile)
                        } label: {
                            HStack(spacing: 12) {
                                ContactThumbnail(profile: placeholderProfile, tint: .teal)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(placeholderProfile.name)
                                        .font(.headline)
                                    Text("Chat ist freigeschaltet. Das Profil wird noch vom Server geladen.")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }

            if chatProfiles.isEmpty && unresolvedChatProfileIDs.isEmpty {
                ContentUnavailableView(
                    "Noch keine Chats",
                    systemImage: "bubble.left.and.bubble.right",
                    description: Text("Ein Chat kostet 2 Token. Kontaktdaten werden davon getrennt erst nach beidseitiger Kontaktfreigabe sichtbar.")
                )
                .listRowBackground(Color.clear)
            } else {
                Section("Chats aktiv") {
                    ForEach(chatProfiles) { profile in
                        NavigationLink {
                            ChatView(profile: profile)
                        } label: {
                            HStack(spacing: 12) {
                                ContactThumbnail(profile: profile, tint: .teal)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(profile.name)
                                        .font(.headline)
                                    Text(unlockManager.isUnlocked(contactID: profile.id) ? "Chat + Kontaktdaten freigeschaltet" : "Chat freigeschaltet")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }

            if !unlockedContactProfiles.isEmpty {
                Section("Kontaktdaten freigegeben") {
                    ForEach(unlockedContactProfiles) { profile in
                        HStack(spacing: 12) {
                            ZStack(alignment: .bottomTrailing) {
                                ContactThumbnail(profile: profile, tint: .green)

                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 16))
                                    .foregroundStyle(.white, .green)
                                    .background(Color.white, in: Circle())
                                    .offset(x: 4, y: 4)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(profile.name)
                                    .font(.headline)
                                Text("Kontaktanfrage erfolgreich - beide haben je 1 Token verbraucht")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Meine Chats")
        .task {
            await unlockManager.refreshStateFromCurrentSession()
            await loadMissingProfiles()
        }
        .refreshable {
            await unlockManager.refreshStateFromCurrentSession()
            await loadMissingProfiles()
        }
    }

    private func loadMissingProfiles() async {
        let knownIDs = Set((profiles + supplementalProfiles).map(\.id))
        let missingIDs = trackedProfileIDs.subtracting(knownIDs)

        guard !missingIDs.isEmpty else {
            return
        }

        let defaults = UserDefaults.standard
        let authToken = defaults.string(forKey: "app.authToken")
        let authUserID = defaults.string(forKey: "app.authenticatedUserID")

        guard let fetchedProfiles = try? await profileService.fetchPublicProfiles(profileIDs: missingIDs, currentAuthUserID: authUserID, authToken: authToken) else {
            return
        }

        supplementalProfiles = Array(
            (supplementalProfiles + fetchedProfiles)
                .reduce(into: [UUID: UserProfile]()) { partialResult, profile in
                    partialResult[profile.id] = profile
                }
                .values
        )
    }

    private func placeholderProfile(for profileID: UUID) -> UserProfile {
        UserProfile(
            id: profileID,
            preferredContact: .none,
            name: "Kontaktanfrage",
            firstName: "Kontaktanfrage",
            lastName: "",
            email: "",
            phoneNumber: "",
            age: 18,
            city: "",
            heightCm: 170,
            weightKg: 70,
            birthDate: Date(),
            birthPlace: "",
            postalCode: "",
            streetAndHouseNumber: "",
            gender: .diverse,
            seekingGender: .diverse,
            searchingFor: "",
            bio: "",
            interests: [],
            hobbies: [],
            personalityTraits: [],
            occupation: "",
            photoSystemName: "person.crop.circle.badge.questionmark",
            localPhotoCount: 0,
            localPhotoFileNames: [],
            hasConfirmedNoAIImages: false,
            idDataEditableByAdminOnly: true,
            accountStatus: .active,
            verificationStatus: .verified,
            distanceKm: 0
        )
    }
}

private struct ContactThumbnail: View {
    let profile: UserProfile
    let tint: Color

    var body: some View {
        Group {
            if let remoteImageURL = URL(string: profile.remoteImageURL), !profile.remoteImageURL.isEmpty {
                AsyncImage(url: remoteImageURL) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .scaledToFill()
                    } else {
                        fallbackAvatar
                    }
                }
            } else {
                fallbackAvatar
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var fallbackAvatar: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(tint)

            Image(systemName: profile.photoSystemName)
                .resizable()
                .scaledToFit()
                .padding(6)
                .foregroundStyle(.white)
        }
    }
}

#Preview {
    NavigationStack {
        UnlockedChatsView(profiles: [])
            .environmentObject(UnlockContactManager())
    }
}
