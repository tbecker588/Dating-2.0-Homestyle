import Foundation
import Combine
import UIKit

enum ContactUnlockState: String, Codable {
    case none
    case requestedByMe
    case unlocked
}

enum ContactUnlockActionResult {
    case requestSent
    case alreadyRequested
    case unlocked
    case noTokens
    case requiresVerification
    case syncFailed
    case missingContactData
}

struct SharedContactInfo: Codable, Hashable {
    let email: String?
    let phoneNumber: String?

    var hasEmail: Bool {
        !(email?.isEmpty ?? true)
    }

    var hasPhoneNumber: Bool {
        !(phoneNumber?.isEmpty ?? true)
    }

    var isEmpty: Bool {
        !hasEmail && !hasPhoneNumber
    }
}

struct ArchivedContactProfileSnapshot: Codable, Hashable {
    let id: UUID
    let name: String
    let city: String
    let photoSystemName: String
    let remoteImageURL: String
}

struct ArchivedContactEntry: Identifiable, Codable, Hashable {
    let id: UUID
    var profile: ArchivedContactProfileSnapshot
    var contactInfo: SharedContactInfo
    let archivedAt: Date
    var trashedAt: Date?

    var isInTrash: Bool {
        trashedAt != nil
    }
}

enum ChatUnlockActionResult {
    case purchased
    case alreadyUnlocked
    case noTokens
    case requiresVerification
}

enum TokenPurchaseActionFeedback {
    case purchased(grantedTokens: Int)
    case pending
    case cancelled
    case failed(String)
}

@MainActor
final class UnlockContactManager: ObservableObject {
    @Published private(set) var unlockedContacts: Set<UUID> = []
    @Published private(set) var chatUnlockedContacts: Set<UUID> = []
    @Published private(set) var serverVisibleChatAuthUserIDs: Set<String> = []
    @Published private(set) var pendingOutgoingContacts: Set<UUID> = []
    @Published private(set) var pendingIncomingContacts: Set<UUID> = []
    @Published private(set) var unreadChatCount = 0
    @Published private(set) var tokenBalance = 0
    @Published private(set) var isPurchasingTokenPack = false
    @Published private(set) var sharedContactInfoByContactID: [UUID: SharedContactInfo] = [:]
    @Published private(set) var archivedContactEntries: [ArchivedContactEntry] = []
    private var dismissedIncomingContacts: Set<UUID> = []
    private var knownProfileSnapshotsByContactID: [UUID: ArchivedContactProfileSnapshot] = [:]
    private var lastReadMessageTimestampByContactID: [UUID: Date] = [:]

    private enum StorageKeys {
        static let unlockedContacts = "unlocked_contact_ids"
        static let chatUnlockedContacts = "chat_unlocked_contact_ids"
        static let pendingContacts = "pending_contact_ids"
        static let pendingIncomingContacts = "pending_incoming_contact_ids"
        static let dismissedIncomingContacts = "dismissed_incoming_contact_ids"
        static let tokenBalance = "token_balance"
        static let lastReadMessageTimestamps = "last_read_message_timestamps"
        static let sharedContactInfo = "shared_contact_info"
        static let archivedContacts = "archived_contact_entries"
        static let knownProfileSnapshots = "known_contact_profile_snapshots"
        static let legacyUnlockedContacts = "unlocked_contact_ids"
        static let legacyChatUnlockedContacts = "chat_unlocked_contact_ids"
        static let legacyPendingContacts = "pending_contact_ids"
        static let legacyPendingIncomingContacts = "pending_incoming_contact_ids"
        static let legacyDismissedIncomingContacts = "dismissed_incoming_contact_ids"
        static let legacyTokenBalance = "token_balance"
    }

    private enum AuthKeys {
        static let authenticatedUserID = "app.authenticatedUserID"
        static let authenticatedEmail = "app.authenticatedEmail"
        static let authToken = "app.authToken"
        static let currentUser = "app.currentUser"
    }

    private let profileService = PocketBaseProfileService()
    private let chatService = PocketBaseChatService()
    private lazy var tokenStore: AppleIAPTokenStore = {
        AppleIAPTokenStore { [weak self] grantedTokens in
            guard let self else {
                return
            }

            self.tokenBalance += grantedTokens
            self.persistState()
            self.syncRemoteStateIfPossible()
        }
    }()

    init() {
        loadState()
        tokenStore.start()

        Task {
            await refreshStateFromCurrentSession()
        }
    }

    func isUnlocked(contactID: UUID) -> Bool {
        unlockedContacts.contains(contactID)
    }

    func canChat(contactID: UUID) -> Bool {
        chatUnlockedContacts.contains(contactID) || unlockedContacts.contains(contactID)
    }

    func canChat(with profile: UserProfile) -> Bool {
        unlockedContacts.contains(profile.id)
            || chatUnlockedContacts.contains(profile.id)
            || ((profile.authUserId?.isEmpty == false) && serverVisibleChatAuthUserIDs.contains(profile.authUserId ?? ""))
    }

    func currentUserVerificationStatus() -> VerificationStatus {
        guard let data = UserDefaults.standard.data(forKey: AuthKeys.currentUser),
              let profile = try? JSONDecoder().decode(UserProfile.self, from: data) else {
            return .pending
        }

        return profile.effectiveVerificationStatus
    }

    func canInteract(with profile: UserProfile) -> Bool {
        currentUserVerificationStatus() == .verified && profile.effectiveVerificationStatus == .verified
    }

    func sharedContactInfo(for profile: UserProfile) -> SharedContactInfo? {
        sharedContactInfoByContactID[profile.id]
    }

    var activeArchivedContacts: [ArchivedContactEntry] {
        archivedContactEntries
            .filter { !$0.isInTrash }
            .sorted { $0.archivedAt > $1.archivedAt }
    }

    var trashedArchivedContacts: [ArchivedContactEntry] {
        archivedContactEntries
            .filter { $0.isInTrash }
            .sorted { ($0.trashedAt ?? .distantPast) > ($1.trashedAt ?? .distantPast) }
    }

    func moveArchivedContactToTrash(contactID: UUID) {
        pruneExpiredTrashIfNeeded()
        guard let index = archivedContactEntries.firstIndex(where: { $0.id == contactID }) else {
            return
        }

        archivedContactEntries[index].trashedAt = Date()
        persistState()
    }

    func restoreArchivedContact(contactID: UUID) {
        guard let index = archivedContactEntries.firstIndex(where: { $0.id == contactID }) else {
            return
        }

        archivedContactEntries[index].trashedAt = nil
        persistState()
    }

    func resetLocalState() {
        clearPersistedState()
        unlockedContacts = []
        chatUnlockedContacts = []
        serverVisibleChatAuthUserIDs = []
        pendingOutgoingContacts = []
        pendingIncomingContacts = []
        unreadChatCount = 0
        tokenBalance = 0
        sharedContactInfoByContactID = [:]
        archivedContactEntries = []
        dismissedIncomingContacts = []
        knownProfileSnapshotsByContactID = [:]
        lastReadMessageTimestampByContactID = [:]
    }

    func markChatAsRead(contactID: UUID, messages: [ChatMessage]) {
        let latestIncomingTimestamp = messages
            .filter { $0.contactID == contactID && $0.sender == .other }
            .map(\.timestamp)
            .max()

        let referenceTimestamp = latestIncomingTimestamp ?? Date()
        if let existingTimestamp = lastReadMessageTimestampByContactID[contactID], existingTimestamp >= referenceTimestamp {
            return
        }

        lastReadMessageTimestampByContactID[contactID] = referenceTimestamp
        Task {
            await refreshUnreadChatCount()
        }
        persistState()
    }

    func permanentlyDeleteArchivedContact(contactID: UUID) {
        archivedContactEntries.removeAll { $0.id == contactID }
        persistState()
    }

    func availableContactReleaseInfo() -> SharedContactInfo? {
        guard let currentProfile = currentUserProfileFromDefaults() else {
            return nil
        }

        let email = currentProfile.email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let phoneNumber = currentProfile.phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let sharedContactInfo = SharedContactInfo(
            email: email.contains("@") && email.contains(".") ? email : nil,
            phoneNumber: !phoneNumber.isEmpty ? phoneNumber : nil
        )

        return sharedContactInfo.isEmpty ? nil : sharedContactInfo
    }

    func isPending(contactID: UUID) -> Bool {
        pendingOutgoingContacts.contains(contactID)
    }

    func isIncomingPending(contactID: UUID) -> Bool {
        pendingIncomingContacts.contains(contactID)
    }

    func state(for contactID: UUID) -> ContactUnlockState {
        if unlockedContacts.contains(contactID) {
            return .unlocked
        }
        if pendingOutgoingContacts.contains(contactID) {
            return .requestedByMe
        }
        if pendingIncomingContacts.contains(contactID) {
            return .requestedByMe
        }
        return .none
    }

    func purchaseTokenPack() async -> TokenPurchaseActionFeedback {
        guard !isPurchasingTokenPack else {
            return .pending
        }

        isPurchasingTokenPack = true
        defer { isPurchasingTokenPack = false }

        let purchaseResult = await tokenStore.purchaseTokenPack()
        switch purchaseResult {
        case .purchased(let tokens):
            return .purchased(grantedTokens: tokens)
        case .pending:
            return .pending
        case .cancelled:
            return .cancelled
        case .failed(let message):
            return .failed(message)
        }
    }

    func purchaseChat(contactID: UUID, targetVerificationStatus: VerificationStatus) -> ChatUnlockActionResult {
        if chatUnlockedContacts.contains(contactID) {
            return .alreadyUnlocked
        }
        guard currentUserVerificationStatus() == .verified, targetVerificationStatus == .verified else {
            return .requiresVerification
        }
        guard tokenBalance >= 2 else {
            return .noTokens
        }
        chatUnlockedContacts.insert(contactID)
        tokenBalance -= 2
        persistState()
        syncRemoteStateIfPossible()
        return .purchased
    }

    func requestUnlock(profile: UserProfile, targetVerificationStatus: VerificationStatus) async -> ContactUnlockActionResult {
        let contactID = profile.id
        rememberProfileSnapshot(for: profile)
        let ownSharedContactInfo = availableContactReleaseInfo()
        if unlockedContacts.contains(contactID) {
            return .unlocked
        }
        if pendingOutgoingContacts.contains(contactID) {
            return .alreadyRequested
        }
        guard currentUserVerificationStatus() == .verified, targetVerificationStatus == .verified else {
            return .requiresVerification
        }
        guard tokenBalance > 0 else {
            return .noTokens
        }

        guard let session = currentSessionCredentials() else {
            return .syncFailed
        }

        let authenticatedEmail = UserDefaults.standard.string(forKey: AuthKeys.authenticatedEmail)

        do {
            try await profileService.ensureOwnRecordIdentity(authToken: session.authToken, authUserID: session.authUserID, email: authenticatedEmail)
            let updatedState = try await profileService.requestContactUnlock(targetProfileID: contactID, authToken: session.authToken, authUserID: session.authUserID)
            try await chatService.sendContactUnlockSignal(.requested(email: ownSharedContactInfo?.email, phoneNumber: ownSharedContactInfo?.phoneNumber), to: profile)
            apply(updatedState)
            persistState()
            return .requestSent
        } catch {
            await refreshStateFromCurrentSession()
            return .syncFailed
        }
    }

    func completeMutualUnlock(contactID: UUID) {
        guard pendingOutgoingContacts.contains(contactID) else { return }
        pendingOutgoingContacts.remove(contactID)
        unlockedContacts.insert(contactID)
        chatUnlockedContacts.insert(contactID)
        persistState()
        syncRemoteStateIfPossible()
    }

    func acceptIncomingUnlock(profile: UserProfile, targetVerificationStatus: VerificationStatus, sharedContactInfo: SharedContactInfo) async -> ContactUnlockActionResult {
        let contactID = profile.id
        rememberProfileSnapshot(for: profile)
        guard pendingIncomingContacts.contains(contactID) else {
            return unlockedContacts.contains(contactID) ? .unlocked : .alreadyRequested
        }
        guard currentUserVerificationStatus() == .verified, targetVerificationStatus == .verified else {
            return .requiresVerification
        }
        guard tokenBalance > 0 else {
            return .noTokens
        }

        guard let session = currentSessionCredentials() else {
            return .syncFailed
        }

        guard var currentProfile = currentUserProfileFromDefaults() else {
            return .missingContactData
        }

        do {
            currentProfile.preferredContact = sharedContactInfo.hasPhoneNumber ? .phone : .email
            persistCurrentUserProfile(currentProfile)
            try await profileService.upsertProfile(profile: currentProfile, authToken: session.authToken, authUserID: session.authUserID)

            let updatedState = try await profileService.acceptContactUnlock(targetProfileID: contactID, authToken: session.authToken, authUserID: session.authUserID)
            dismissedIncomingContacts.remove(contactID)
            try await chatService.sendContactUnlockSignal(.accepted(email: sharedContactInfo.email, phoneNumber: sharedContactInfo.phoneNumber), to: profile)
            apply(updatedState)
            if let remoteSharedContactInfo = sharedContactInfoByContactID[contactID], !remoteSharedContactInfo.isEmpty {
                ensureArchivedContact(for: contactID, fallbackProfile: profile, sharedContactInfo: remoteSharedContactInfo)
            }
            pendingIncomingContacts.remove(contactID)
            persistState()
            return .unlocked
        } catch {
            await refreshStateFromCurrentSession()
            return .syncFailed
        }
    }

    func declineIncomingUnlock(profile: UserProfile) async -> Bool {
        let contactID = profile.id
        rememberProfileSnapshot(for: profile)
        guard pendingIncomingContacts.contains(contactID) else { return false }

        guard let session = currentSessionCredentials() else {
            return false
        }

        do {
            let updatedState = try await profileService.declineContactUnlock(targetProfileID: contactID, authToken: session.authToken, authUserID: session.authUserID)
            dismissedIncomingContacts.insert(contactID)
            try await chatService.sendContactUnlockSignal(.declined, to: profile)
            apply(updatedState)
            pendingIncomingContacts.remove(contactID)
            persistState()
            return true
        } catch {
            await refreshStateFromCurrentSession()
            return false
        }
    }

    func refreshStateFromCurrentSession() async {
        let previousPendingIncomingContacts = pendingIncomingContacts
        loadState()
        pruneExpiredTrashIfNeeded()

        guard let session = currentSessionCredentials() else {
            pendingIncomingContacts = previousPendingIncomingContacts
            return
        }

        let authenticatedEmail = UserDefaults.standard.string(forKey: AuthKeys.authenticatedEmail)
        try? await profileService.ensureOwnRecordIdentity(authToken: session.authToken, authUserID: session.authUserID, email: authenticatedEmail)

        let currentProfileID = try? await profileService.fetchProfile(authToken: session.authToken, authUserID: session.authUserID)?.id
        let events = (try? await chatService.fetchContactUnlockEvents()) ?? []

        guard let remoteState = try? await profileService.fetchUnlockSession(authToken: session.authToken, authUserID: session.authUserID) else {
            pendingIncomingContacts = previousPendingIncomingContacts
            serverVisibleChatAuthUserIDs = (try? await chatService.fetchConversationPartnerAuthUserIDs()) ?? []
            return
        }

        apply(remoteState)
        pendingIncomingContacts = remoteState.pendingIncomingContacts.subtracting(unlockedContacts)

        reconcileContactUnlockEvents(events)
        serverVisibleChatAuthUserIDs = (try? await chatService.fetchConversationPartnerAuthUserIDs()) ?? []
        await refreshUnreadChatCount()
        syncArchivedContactsFromUnlockedState()
        persistState()
    }

    private func refreshUnreadChatCount() async {
        let messages = (try? await chatService.fetchAllMessagesForCurrentUser()) ?? []
        unreadChatCount = messages.reduce(into: 0) { partialResult, message in
            guard message.sender == .other else {
                return
            }

            let lastReadTimestamp = lastReadMessageTimestampByContactID[message.contactID] ?? .distantPast
            if message.timestamp > lastReadTimestamp {
                partialResult += 1
            }
        }
    }

    private func loadState() {
        let defaults = UserDefaults.standard
        let ids = defaults.stringArray(forKey: scopedKey(StorageKeys.unlockedContacts))
            ?? defaults.stringArray(forKey: StorageKeys.legacyUnlockedContacts)
            ?? []
        unlockedContacts = Set(ids.compactMap(UUID.init(uuidString:)))

        let chatIDs = defaults.stringArray(forKey: scopedKey(StorageKeys.chatUnlockedContacts))
            ?? defaults.stringArray(forKey: StorageKeys.legacyChatUnlockedContacts)
            ?? []
        chatUnlockedContacts = Set(chatIDs.compactMap(UUID.init(uuidString:)))

        let pendingIDs = defaults.stringArray(forKey: scopedKey(StorageKeys.pendingContacts))
            ?? defaults.stringArray(forKey: StorageKeys.legacyPendingContacts)
            ?? []
        pendingOutgoingContacts = Set(pendingIDs.compactMap(UUID.init(uuidString:)))

        let incomingPendingIDs = defaults.stringArray(forKey: scopedKey(StorageKeys.pendingIncomingContacts))
            ?? defaults.stringArray(forKey: StorageKeys.legacyPendingIncomingContacts)
            ?? []
        pendingIncomingContacts = Set(incomingPendingIDs.compactMap(UUID.init(uuidString:)))

        let dismissedIncomingIDs = defaults.stringArray(forKey: scopedKey(StorageKeys.dismissedIncomingContacts))
            ?? defaults.stringArray(forKey: StorageKeys.legacyDismissedIncomingContacts)
            ?? []
        dismissedIncomingContacts = Set(dismissedIncomingIDs.compactMap(UUID.init(uuidString:)))

        if let data = defaults.data(forKey: scopedKey(StorageKeys.sharedContactInfo)),
           let decoded = try? JSONDecoder().decode([String: SharedContactInfo].self, from: data) {
            sharedContactInfoByContactID = decoded.reduce(into: [:]) { partialResult, item in
                if let uuid = UUID(uuidString: item.key) {
                    partialResult[uuid] = item.value
                }
            }
        } else {
            sharedContactInfoByContactID = [:]
        }

        if let data = defaults.data(forKey: scopedKey(StorageKeys.archivedContacts)),
           let decoded = try? JSONDecoder().decode([ArchivedContactEntry].self, from: data) {
            archivedContactEntries = decoded
        } else {
            archivedContactEntries = []
        }

        if let data = defaults.data(forKey: scopedKey(StorageKeys.knownProfileSnapshots)),
           let decoded = try? JSONDecoder().decode([String: ArchivedContactProfileSnapshot].self, from: data) {
            knownProfileSnapshotsByContactID = decoded.reduce(into: [:]) { partialResult, item in
                if let uuid = UUID(uuidString: item.key) {
                    partialResult[uuid] = item.value
                }
            }
        } else {
            knownProfileSnapshotsByContactID = [:]
        }

        if defaults.object(forKey: scopedKey(StorageKeys.tokenBalance)) != nil {
            tokenBalance = defaults.integer(forKey: scopedKey(StorageKeys.tokenBalance))
        } else {
            tokenBalance = defaults.integer(forKey: StorageKeys.legacyTokenBalance)
        }

        if let data = defaults.data(forKey: scopedKey(StorageKeys.lastReadMessageTimestamps)),
           let decoded = try? JSONDecoder().decode([String: Date].self, from: data) {
            lastReadMessageTimestampByContactID = decoded.reduce(into: [:]) { partialResult, item in
                if let uuid = UUID(uuidString: item.key) {
                    partialResult[uuid] = item.value
                }
            }
        } else {
            lastReadMessageTimestampByContactID = [:]
        }

        unreadChatCount = 0
    }

    private func persistState() {
        let defaults = UserDefaults.standard
        defaults.set(unlockedContacts.map(\.uuidString), forKey: scopedKey(StorageKeys.unlockedContacts))
        defaults.set(chatUnlockedContacts.map(\.uuidString), forKey: scopedKey(StorageKeys.chatUnlockedContacts))
        defaults.set(pendingOutgoingContacts.map(\.uuidString), forKey: scopedKey(StorageKeys.pendingContacts))
        defaults.set(pendingIncomingContacts.map(\.uuidString), forKey: scopedKey(StorageKeys.pendingIncomingContacts))
        defaults.set(dismissedIncomingContacts.map(\.uuidString), forKey: scopedKey(StorageKeys.dismissedIncomingContacts))
        defaults.set(tokenBalance, forKey: scopedKey(StorageKeys.tokenBalance))
        if let encoded = try? JSONEncoder().encode(sharedContactInfoByContactID.reduce(into: [String: SharedContactInfo]()) { partialResult, item in
            partialResult[item.key.uuidString] = item.value
        }) {
            defaults.set(encoded, forKey: scopedKey(StorageKeys.sharedContactInfo))
        }
        if let encoded = try? JSONEncoder().encode(archivedContactEntries) {
            defaults.set(encoded, forKey: scopedKey(StorageKeys.archivedContacts))
        }
        if let encoded = try? JSONEncoder().encode(knownProfileSnapshotsByContactID.reduce(into: [String: ArchivedContactProfileSnapshot]()) { partialResult, item in
            partialResult[item.key.uuidString] = item.value
        }) {
            defaults.set(encoded, forKey: scopedKey(StorageKeys.knownProfileSnapshots))
        }
        if let encoded = try? JSONEncoder().encode(lastReadMessageTimestampByContactID.reduce(into: [String: Date]()) { partialResult, item in
            partialResult[item.key.uuidString] = item.value
        }) {
            defaults.set(encoded, forKey: scopedKey(StorageKeys.lastReadMessageTimestamps))
        }
    }

    private func clearPersistedState() {
        let defaults = UserDefaults.standard
        let baseKeys = [
            StorageKeys.unlockedContacts,
            StorageKeys.chatUnlockedContacts,
            StorageKeys.pendingContacts,
            StorageKeys.pendingIncomingContacts,
            StorageKeys.dismissedIncomingContacts,
            StorageKeys.tokenBalance,
            StorageKeys.lastReadMessageTimestamps,
            StorageKeys.sharedContactInfo,
            StorageKeys.archivedContacts,
            StorageKeys.knownProfileSnapshots,
            StorageKeys.legacyUnlockedContacts,
            StorageKeys.legacyChatUnlockedContacts,
            StorageKeys.legacyPendingContacts,
            StorageKeys.legacyPendingIncomingContacts,
            StorageKeys.legacyDismissedIncomingContacts,
            StorageKeys.legacyTokenBalance
        ]

        for key in defaults.dictionaryRepresentation().keys {
            if baseKeys.contains(key) || baseKeys.contains(where: { key.hasPrefix("\($0).") }) {
                defaults.removeObject(forKey: key)
            }
        }
    }

    private func currentSessionCredentials() -> (authToken: String, authUserID: String)? {
        let defaults = UserDefaults.standard
        let authToken = defaults.string(forKey: AuthKeys.authToken) ?? ""
        let authUserID = defaults.string(forKey: AuthKeys.authenticatedUserID) ?? ""

        guard !authToken.isEmpty, !authUserID.isEmpty else {
            return nil
        }

        return (authToken, authUserID)
    }

    private func scopedKey(_ baseKey: String) -> String {
        if let authUserID = UserDefaults.standard.string(forKey: AuthKeys.authenticatedUserID), !authUserID.isEmpty {
            return "\(baseKey).\(authUserID)"
        }

        return "\(baseKey).guest"
    }

    private func apply(_ state: UnlockSessionState) {
        unlockedContacts = state.unlockedContacts
        chatUnlockedContacts = state.chatUnlockedContacts.union(state.unlockedContacts)
        pendingOutgoingContacts = state.pendingOutgoingContacts
        pendingIncomingContacts = state.pendingIncomingContacts
        tokenBalance = state.tokenBalance
    }

    private func currentState() -> UnlockSessionState {
        UnlockSessionState(
            unlockedContacts: unlockedContacts,
            chatUnlockedContacts: chatUnlockedContacts.union(unlockedContacts),
            pendingOutgoingContacts: pendingOutgoingContacts,
            pendingIncomingContacts: pendingIncomingContacts,
            tokenBalance: tokenBalance
        )
    }

    private func reconcileContactUnlockEvents(_ events: [ContactUnlockEvent]) {
        var didChange = false
        var signalBasedIncomingContacts = pendingIncomingContacts

        for event in events.sorted(by: { $0.createdAt < $1.createdAt }) {
            switch event.signal {
            case .requested(let email, let phoneNumber):
                if !event.isSentByCurrentUser,
                   !dismissedIncomingContacts.contains(event.contactID),
                   !unlockedContacts.contains(event.contactID) {
                    signalBasedIncomingContacts.insert(event.contactID)
                }
                let sharedContactInfo = SharedContactInfo(email: email, phoneNumber: phoneNumber)
                if !event.isSentByCurrentUser,
                   !sharedContactInfo.isEmpty,
                   sharedContactInfoByContactID[event.contactID] != sharedContactInfo {
                    sharedContactInfoByContactID[event.contactID] = sharedContactInfo
                }
            case .accepted(let email, let phoneNumber):
                if !event.isSentByCurrentUser {
                    let wasPendingOutgoing = pendingOutgoingContacts.contains(event.contactID)
                    let wasUnlocked = unlockedContacts.contains(event.contactID)
                    let sharedContactInfo = SharedContactInfo(email: email, phoneNumber: phoneNumber)

                    if wasPendingOutgoing {
                        pendingOutgoingContacts.remove(event.contactID)
                    }

                    if !wasUnlocked {
                        unlockedContacts.insert(event.contactID)
                        chatUnlockedContacts.insert(event.contactID)
                    }

                    if !sharedContactInfo.isEmpty,
                       sharedContactInfoByContactID[event.contactID] != sharedContactInfo {
                        sharedContactInfoByContactID[event.contactID] = sharedContactInfo
                        ensureArchivedContact(for: event.contactID, fallbackProfile: nil, sharedContactInfo: sharedContactInfo)
                    }

                    if wasPendingOutgoing || !wasUnlocked {
                        didChange = true
                    }
                }
                signalBasedIncomingContacts.remove(event.contactID)
            case .acceptedLegacy:
                if !event.isSentByCurrentUser,
                   pendingOutgoingContacts.contains(event.contactID) {
                    pendingOutgoingContacts.remove(event.contactID)
                    unlockedContacts.insert(event.contactID)
                    chatUnlockedContacts.insert(event.contactID)
                    didChange = true
                }
                signalBasedIncomingContacts.remove(event.contactID)
            case .declined:
                if !event.isSentByCurrentUser,
                   pendingOutgoingContacts.contains(event.contactID) {
                    pendingOutgoingContacts.remove(event.contactID)
                    tokenBalance += 1
                    didChange = true
                }
                signalBasedIncomingContacts.remove(event.contactID)
            }
        }

        pendingIncomingContacts = signalBasedIncomingContacts.subtracting(unlockedContacts)

        if didChange {
            syncRemoteStateIfPossible()
        }
    }

    private func currentUserProfileFromDefaults() -> UserProfile? {
        guard let data = UserDefaults.standard.data(forKey: AuthKeys.currentUser),
              let profile = try? JSONDecoder().decode(UserProfile.self, from: data) else {
            return nil
        }

        return profile
    }

    private func persistCurrentUserProfile(_ profile: UserProfile) {
        guard let encoded = try? JSONEncoder().encode(profile) else {
            return
        }

        UserDefaults.standard.set(encoded, forKey: AuthKeys.currentUser)
    }

    private func syncRemoteStateIfPossible() {
        guard let session = currentSessionCredentials() else {
            return
        }

        let state = currentState()
        Task {
            try? await profileService.updateUnlockSession(state, authToken: session.authToken, authUserID: session.authUserID)
        }
    }

    private func rememberProfileSnapshot(for profile: UserProfile) {
        knownProfileSnapshotsByContactID[profile.id] = ArchivedContactProfileSnapshot(
            id: profile.id,
            name: profile.name,
            city: profile.city,
            photoSystemName: profile.photoSystemName,
            remoteImageURL: profile.remoteImageURL
        )
    }

    private func ensureArchivedContact(for contactID: UUID, fallbackProfile: UserProfile?, sharedContactInfo: SharedContactInfo) {
        if let fallbackProfile {
            rememberProfileSnapshot(for: fallbackProfile)
        }

        let snapshot = fallbackProfile.map {
            ArchivedContactProfileSnapshot(id: $0.id, name: $0.name, city: $0.city, photoSystemName: $0.photoSystemName, remoteImageURL: $0.remoteImageURL)
        } ?? knownProfileSnapshotsByContactID[contactID]

        guard let snapshot else {
            return
        }

        if let index = archivedContactEntries.firstIndex(where: { $0.id == contactID }) {
            archivedContactEntries[index].profile = snapshot
            archivedContactEntries[index].contactInfo = sharedContactInfo
            archivedContactEntries[index].trashedAt = nil
        } else {
            archivedContactEntries.append(
                ArchivedContactEntry(
                    id: contactID,
                    profile: snapshot,
                    contactInfo: sharedContactInfo,
                    archivedAt: Date(),
                    trashedAt: nil
                )
            )
        }
    }

    private func syncArchivedContactsFromUnlockedState() {
        for contactID in unlockedContacts {
            guard let sharedContactInfo = sharedContactInfoByContactID[contactID] else {
                continue
            }

            ensureArchivedContact(for: contactID, fallbackProfile: nil, sharedContactInfo: sharedContactInfo)
        }
    }

    private func pruneExpiredTrashIfNeeded() {
        let expiryDate = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? .distantPast
        archivedContactEntries.removeAll { entry in
            guard let trashedAt = entry.trashedAt else {
                return false
            }

            return trashedAt <= expiryDate
        }
    }
}

struct LocalProfileStorage {
    private let profileFileName = "user-profile.json"
    private let imageDirectoryName = "profile-images"

    func save(profile: UserProfile, imageDatas: [Data]) throws -> UserProfile {
        var updatedProfile = profile
        let imageDirectoryURL = try ensureImageDirectory()

        if !imageDatas.isEmpty {
            for fileName in profile.localPhotoFileNames {
                let oldURL = imageDirectoryURL.appendingPathComponent(fileName)
                try? FileManager.default.removeItem(at: oldURL)
            }

            var fileNames: [String] = []
            for (index, data) in imageDatas.enumerated() {
                let fileName = "profile-photo-\(updatedProfile.id.uuidString)-\(index).jpg"
                let fileURL = imageDirectoryURL.appendingPathComponent(fileName)
                try data.write(to: fileURL, options: .atomic)
                fileNames.append(fileName)
            }
            updatedProfile.localPhotoFileNames = fileNames
            updatedProfile.localPhotoCount = fileNames.count
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        let data = try encoder.encode(updatedProfile)
        try data.write(to: profileURL(), options: .atomic)
        return updatedProfile
    }

    func loadProfile() -> UserProfile? {
        guard let data = try? Data(contentsOf: profileURL()) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(UserProfile.self, from: data)
    }

    func loadFirstImage(for profile: UserProfile) -> UIImage? {
        guard let fileName = profile.localPhotoFileNames.first else { return nil }
        let imageURL = imagesDirectoryURL().appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: imageURL) else { return nil }
        return UIImage(data: data)
    }

    func loadFirstImageData(for profile: UserProfile) -> Data? {
        guard let fileName = profile.localPhotoFileNames.first else { return nil }
        let imageURL = imagesDirectoryURL().appendingPathComponent(fileName)
        return try? Data(contentsOf: imageURL)
    }

    func loadImageDatas(for profile: UserProfile, limit: Int? = nil) -> [Data] {
        let fileNames = limit.map { Array(profile.localPhotoFileNames.prefix($0)) } ?? profile.localPhotoFileNames

        return fileNames.compactMap { fileName in
            let imageURL = imagesDirectoryURL().appendingPathComponent(fileName)
            return try? Data(contentsOf: imageURL)
        }
    }

    func loadImages(for profile: UserProfile) -> [UIImage] {
        profile.localPhotoFileNames.compactMap { fileName in
            let imageURL = imagesDirectoryURL().appendingPathComponent(fileName)
            guard let data = try? Data(contentsOf: imageURL) else { return nil }
            return UIImage(data: data)
        }
    }

    func deleteAll() {
        let fileManager = FileManager.default
        let profileURL = profileURL()
        let imageDirectoryURL = imagesDirectoryURL()

        if fileManager.fileExists(atPath: profileURL.path) {
            try? fileManager.removeItem(at: profileURL)
        }

        if fileManager.fileExists(atPath: imageDirectoryURL.path) {
            try? fileManager.removeItem(at: imageDirectoryURL)
        }
    }

    private func profileURL() -> URL {
        documentsDirectory().appendingPathComponent(profileFileName)
    }

    private func ensureImageDirectory() throws -> URL {
        let url = imagesDirectoryURL()
        if !FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    private func imagesDirectoryURL() -> URL {
        documentsDirectory().appendingPathComponent(imageDirectoryName, isDirectory: true)
    }

    private func documentsDirectory() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    }
}
