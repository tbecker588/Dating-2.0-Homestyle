import Foundation
import Combine
import CoreLocation

@MainActor
final class AppViewModel: ObservableObject {
    private enum StorageKeys {
        static let isLoggedIn = "app.isLoggedIn"
        static let hasCompletedProfileSetup = "app.hasCompletedProfileSetup"
        static let currentUser = "app.currentUser"
        static let authenticatedEmail = "app.authenticatedEmail"
        static let authenticatedUserID = "app.authenticatedUserID"
        static let authToken = "app.authToken"
    }

    @Published var isLoggedIn: Bool
    @Published var hasCompletedProfileSetup: Bool
    @Published var currentUser: UserProfile?
    @Published private(set) var currentUserLoadError: String?
    @Published private(set) var isMissingRemoteProfile: Bool
    @Published private(set) var discoveryProfiles: [UserProfile]
    @Published private(set) var hasRegisteredAccount: Bool
    @Published private(set) var rootViewResetID = UUID()

    private var authenticatedEmail: String
    private var authenticatedUserID: String
    private var authToken: String
    private let localProfileStorage = LocalProfileStorage()
    private let verificationDocumentStorage = VerificationDocumentStorage()
    private let authService = PocketBaseAuthService()
    private let profileService = PocketBaseProfileService()
    private let currentLocationService = CurrentLocationService()
    private var viewerCoordinate: CLLocationCoordinate2D?

    var registrationEmail: String {
        authenticatedEmail
    }

    init() {
        let defaults = UserDefaults.standard
        let restoredToken = defaults.string(forKey: StorageKeys.authToken) ?? ""
        isLoggedIn = defaults.bool(forKey: StorageKeys.isLoggedIn) && !restoredToken.isEmpty
        hasCompletedProfileSetup = defaults.bool(forKey: StorageKeys.hasCompletedProfileSetup)
        discoveryProfiles = []
        authenticatedEmail = defaults.string(forKey: StorageKeys.authenticatedEmail) ?? ""
        authenticatedUserID = defaults.string(forKey: StorageKeys.authenticatedUserID) ?? ""
        authToken = restoredToken
        hasRegisteredAccount = !authenticatedEmail.isEmpty
        currentUserLoadError = nil
        isMissingRemoteProfile = false

        if isLoggedIn,
           let data = defaults.data(forKey: StorageKeys.currentUser),
           let user = try? JSONDecoder().decode(UserProfile.self, from: data) {
            currentUser = user
        } else if let fileProfile = localProfileStorage.loadProfile() {
            currentUser = fileProfile
            hasCompletedProfileSetup = true
        } else if let data = defaults.data(forKey: StorageKeys.currentUser),
                  let user = try? JSONDecoder().decode(UserProfile.self, from: data) {
            currentUser = user
        } else {
            currentUser = nil
        }

        Task {
            await refreshCurrentLocation()
            if isLoggedIn {
                await loadRemoteProfileIfAvailable()
            }
            await loadPublicProfiles()
        }
    }

    func login(email: String, password: String) async -> String? {
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !normalizedEmail.isEmpty, !normalizedPassword.isEmpty else {
            return "Bitte E-Mail und Passwort eingeben."
        }
        guard normalizedPassword.count >= 8 else {
            return "Passwort muss mindestens 8 Stellen haben."
        }

        do {
            let response = try await authService.login(email: normalizedEmail, password: normalizedPassword)
            authenticatedEmail = response.record.email
            authenticatedUserID = response.record.id
            authToken = response.token
            hasRegisteredAccount = true
            isLoggedIn = true
            currentUser = nil
            hasCompletedProfileSetup = false
            currentUserLoadError = nil
            isMissingRemoteProfile = false
            persistState()
            await refreshCurrentLocation()
            await loadRemoteProfileIfAvailable()
            await loadPublicProfiles()
            persistState()
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    func registerAccount(email: String, password: String) async -> String? {
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)

        guard normalizedEmail.contains("@"), normalizedEmail.contains(".") else {
            return "Bitte eine gueltige E-Mail angeben."
        }
        guard normalizedPassword.count >= 8 else {
            return "Passwort muss mindestens 8 Stellen haben."
        }

        do {
            let response = try await authService.registerAndLogin(email: normalizedEmail, password: normalizedPassword)
            authenticatedEmail = response.record.email
            authenticatedUserID = response.record.id
            authToken = response.token
            hasRegisteredAccount = true
            isLoggedIn = false
            hasCompletedProfileSetup = false
            currentUser = nil
            currentUserLoadError = nil
            isMissingRemoteProfile = false
            persistState()
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    func completeProfileSetup(profile: UserProfile, imageDatas: [Data]) {
        let savedProfile: UserProfile
        if let locallySaved = try? localProfileStorage.save(profile: profile, imageDatas: imageDatas) {
            savedProfile = locallySaved
        } else {
            savedProfile = profile
        }

        currentUser = savedProfile
        isLoggedIn = true
        hasCompletedProfileSetup = true
        currentUserLoadError = nil
        isMissingRemoteProfile = false
        persistState()

        Task {
            await refreshCurrentLocation()
            await syncProfileToServer(savedProfile)
            await loadPublicProfiles()
        }
    }

    func updateEditableProfile(profile draft: UserProfile, imageDatas: [Data]) {
        guard var mergedProfile = currentUser else {
            completeProfileSetup(profile: draft, imageDatas: imageDatas)
            return
        }

        mergedProfile.name = draft.name
        mergedProfile.firstName = draft.firstName
        mergedProfile.lastName = draft.lastName
        mergedProfile.email = draft.email
        mergedProfile.phoneNumber = draft.phoneNumber
        mergedProfile.age = draft.age
        mergedProfile.city = draft.city
        mergedProfile.heightCm = draft.heightCm
        mergedProfile.weightKg = draft.weightKg
        mergedProfile.hasChildren = draft.hasChildren
        mergedProfile.birthDate = draft.birthDate
        mergedProfile.birthPlace = draft.birthPlace
        mergedProfile.postalCode = draft.postalCode
        mergedProfile.streetAndHouseNumber = draft.streetAndHouseNumber
        mergedProfile.gender = draft.gender
        mergedProfile.preferredContact = draft.preferredContact
        mergedProfile.seekingGender = draft.seekingGender
        mergedProfile.searchingFor = draft.searchingFor
        mergedProfile.bio = draft.bio
        mergedProfile.interests = draft.interests
        mergedProfile.hobbies = draft.hobbies
        mergedProfile.personalityTraits = draft.personalityTraits
        mergedProfile.occupation = draft.occupation
        mergedProfile.hasConfirmedNoAIImages = draft.hasConfirmedNoAIImages

        completeProfileSetup(profile: mergedProfile, imageDatas: imageDatas)
    }

    func updateProfileImages(imageDatas: [Data]) {
        guard !imageDatas.isEmpty else {
            return
        }

        guard let currentUser else {
            return
        }

        completeProfileSetup(profile: currentUser, imageDatas: imageDatas)
    }

    func submitVerificationDocuments(frontData: Data, backData: Data, hologramData: Data, selfieData: Data, precheckResult: VerificationPrecheckResult) async -> String? {
        guard var profile = currentUser else {
            return "Profil konnte nicht geladen werden."
        }

        do {
            try verificationDocumentStorage.saveDocuments(
                frontData: frontData,
                backData: backData,
                hologramData: hologramData,
                selfieData: selfieData,
                profileID: profile.id
            )
        } catch {
            return "Die Verifizierungsbilder konnten nicht gespeichert werden."
        }

        guard !authToken.isEmpty, !authenticatedUserID.isEmpty else {
            return "Du bist derzeit nicht mit dem Server verbunden."
        }

        do {
            try await profileService.submitVerificationDocuments(
                frontData: frontData,
                backData: backData,
                hologramData: hologramData,
                selfieData: selfieData,
                precheckResult: precheckResult,
                authToken: authToken,
                authUserID: authenticatedUserID
            )
        } catch {
            return userFacingVerificationUploadMessage(for: error.localizedDescription)
        }

        profile.verificationStatus = .verified
        currentUser = profile
        currentUserLoadError = nil
        persistState()

        Task {
            await syncProfileToServer(profile)
            await loadPublicProfiles()
        }

        return nil
    }

    func markCurrentUserVerifiedForTesting() async -> String? {
        guard var profile = currentUser else {
            return "Profil konnte nicht geladen werden."
        }

        guard !authToken.isEmpty, !authenticatedUserID.isEmpty else {
            return "Du bist derzeit nicht mit dem Server verbunden."
        }

        profile.verificationStatus = .verified

        do {
            try await profileService.upsertProfile(profile: profile, authToken: authToken, authUserID: authenticatedUserID)
        } catch {
            return error.localizedDescription
        }

        currentUser = profile
        currentUserLoadError = nil
        isMissingRemoteProfile = false
        persistState()

        await loadPublicProfiles()
        return nil
    }

    func logout() {
        isLoggedIn = false
        hasCompletedProfileSetup = false
        currentUser = nil
        authenticatedEmail = ""
        authenticatedUserID = ""
        authToken = ""
        hasRegisteredAccount = false
        currentUserLoadError = nil
        isMissingRemoteProfile = false
        rootViewResetID = UUID()
        persistState()

        Task {
            await loadPublicProfiles()
        }
    }

    func resetLocalAppState() {
        localProfileStorage.deleteAll()
        verificationDocumentStorage.deleteAllDocuments()

        let defaults = UserDefaults.standard
        if let bundleIdentifier = Bundle.main.bundleIdentifier {
            defaults.removePersistentDomain(forName: bundleIdentifier)
        }

        isLoggedIn = false
        hasCompletedProfileSetup = false
        currentUser = nil
        currentUserLoadError = nil
        isMissingRemoteProfile = false
        discoveryProfiles = []
        hasRegisteredAccount = false
        authenticatedEmail = ""
        authenticatedUserID = ""
        authToken = ""
        rootViewResetID = UUID()

        Task {
            await loadPublicProfiles()
        }
    }

    func refreshFromServer() async {
        await refreshCurrentLocation()

        if isLoggedIn {
            await loadRemoteProfileIfAvailable()
        }

        await loadPublicProfiles()
    }

    private func persistState() {
        let defaults = UserDefaults.standard
        defaults.set(isLoggedIn, forKey: StorageKeys.isLoggedIn)
        defaults.set(hasCompletedProfileSetup, forKey: StorageKeys.hasCompletedProfileSetup)
        defaults.set(authenticatedEmail, forKey: StorageKeys.authenticatedEmail)
        defaults.set(authenticatedUserID, forKey: StorageKeys.authenticatedUserID)
        if authToken.isEmpty {
            defaults.removeObject(forKey: StorageKeys.authToken)
        } else {
            defaults.set(authToken, forKey: StorageKeys.authToken)
        }

        if let currentUser,
           let encoded = try? JSONEncoder().encode(currentUser) {
            defaults.set(encoded, forKey: StorageKeys.currentUser)
        } else {
            defaults.removeObject(forKey: StorageKeys.currentUser)
        }
    }

    private func loadRemoteProfileIfAvailable() async {
        guard !authToken.isEmpty, !authenticatedUserID.isEmpty else {
            return
        }

        let cachedProfile = currentUser ?? localProfileStorage.loadProfile()

        do {
            guard let remoteProfile = try await profileService.fetchProfile(authToken: authToken, authUserID: authenticatedUserID, email: authenticatedEmail) else {
                if let cachedProfile {
                    currentUser = cachedProfile
                    hasCompletedProfileSetup = true
                    currentUserLoadError = "PocketBase hat gerade kein Dating2_0-Profil geliefert. Es werden vorerst die zuletzt geladenen Profildaten angezeigt."
                    isMissingRemoteProfile = true
                    return
                }

                currentUser = nil
                hasCompletedProfileSetup = false
                currentUserLoadError = "Kein Dating2_0-Record fuer diesen Benutzer gefunden."
                isMissingRemoteProfile = true
                UserDefaults.standard.removeObject(forKey: StorageKeys.currentUser)
                return
            }

            let mergedProfile = mergeLocalPhotos(into: remoteProfile)

            if let viewerCoordinate {
                currentUser = updatedProfileLocation(mergedProfile, coordinate: viewerCoordinate)
            } else {
                currentUser = mergedProfile
            }
            hasCompletedProfileSetup = true
            currentUserLoadError = nil
            isMissingRemoteProfile = false

            if let currentUser,
               let encoded = try? JSONEncoder().encode(currentUser) {
                UserDefaults.standard.set(encoded, forKey: StorageKeys.currentUser)
            }
        } catch {
            if let cachedProfile {
                currentUser = cachedProfile
                hasCompletedProfileSetup = true
                currentUserLoadError = "PocketBase konnte das Profil gerade nicht aktualisieren: \(error.localizedDescription)"
                isMissingRemoteProfile = false
                return
            }

            currentUser = nil
            hasCompletedProfileSetup = false
            currentUserLoadError = error.localizedDescription
            isMissingRemoteProfile = false
            UserDefaults.standard.removeObject(forKey: StorageKeys.currentUser)
        }
    }

    private func mergeLocalPhotos(into remoteProfile: UserProfile) -> UserProfile {
        var mergedProfile = remoteProfile

        if let existingProfile = currentUser,
           !existingProfile.localPhotoFileNames.isEmpty,
           existingProfile.id == remoteProfile.id {
            mergedProfile.localPhotoFileNames = existingProfile.localPhotoFileNames
            mergedProfile.localPhotoCount = existingProfile.localPhotoCount
            return mergedProfile
        }

        if let localProfile = localProfileStorage.loadProfile(),
           !localProfile.localPhotoFileNames.isEmpty,
           localProfile.id == remoteProfile.id {
            mergedProfile.localPhotoFileNames = localProfile.localPhotoFileNames
            mergedProfile.localPhotoCount = localProfile.localPhotoCount
        }

        return mergedProfile
    }

    private func syncProfileToServer(_ profile: UserProfile) async {
        guard !authToken.isEmpty, !authenticatedUserID.isEmpty else {
            return
        }

        do {
            try await profileService.upsertProfile(profile: profile, authToken: authToken, authUserID: authenticatedUserID)

            let imageDatas = localProfileStorage.loadImageDatas(for: profile, limit: 3)
            if !imageDatas.isEmpty {
                try await profileService.uploadPublicProfileImages(imageDatas, authToken: authToken, authUserID: authenticatedUserID)
            }
        } catch {
            return
        }
    }

    private func refreshCurrentLocation() async {
        guard let coordinate = await currentLocationService.requestCurrentLocation() else {
            return
        }

        viewerCoordinate = coordinate

        if var currentUser {
            currentUser = updatedProfileLocation(currentUser, coordinate: coordinate)
            persistState()
        }

        guard isLoggedIn, !authToken.isEmpty, !authenticatedUserID.isEmpty else {
            return
        }

        try? await profileService.updateCurrentLocation(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            authToken: authToken,
            authUserID: authenticatedUserID
        )
    }

    private func updatedProfileLocation(_ profile: UserProfile, coordinate: CLLocationCoordinate2D) -> UserProfile {
        var updatedProfile = profile
        updatedProfile.locationLatitude = coordinate.latitude
        updatedProfile.locationLongitude = coordinate.longitude
        updatedProfile.distanceKm = 0
        return updatedProfile
    }

    private func applyViewerDistances(to profiles: [UserProfile]) -> [UserProfile] {
        guard let viewerCoordinate = viewerCoordinate ?? currentUserCoordinate() else {
            return profiles
        }

        return profiles.map { profile in
            guard let latitude = profile.locationLatitude,
                  let longitude = profile.locationLongitude,
                  isUsableCoordinate(latitude: latitude, longitude: longitude) else {
                return profile
            }

            var updatedProfile = profile
            let viewerLocation = CLLocation(latitude: viewerCoordinate.latitude, longitude: viewerCoordinate.longitude)
            let targetLocation = CLLocation(latitude: latitude, longitude: longitude)
            updatedProfile.distanceKm = max(0, Int((viewerLocation.distance(from: targetLocation) / 1000).rounded()))
            return updatedProfile
        }
    }

    private func currentUserCoordinate() -> CLLocationCoordinate2D? {
        guard let latitude = currentUser?.locationLatitude,
              let longitude = currentUser?.locationLongitude,
              isUsableCoordinate(latitude: latitude, longitude: longitude) else {
            return nil
        }

        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    private func isUsableCoordinate(latitude: Double, longitude: Double) -> Bool {
        let epsilon = 0.000001
        return latitude.isFinite
            && longitude.isFinite
            && (abs(latitude) > epsilon || abs(longitude) > epsilon)
    }

    private func loadPublicProfiles() async {
        let token = authToken.isEmpty ? nil : authToken
        let currentAuthUserID = authenticatedUserID.isEmpty ? nil : authenticatedUserID
        let primaryProfiles = (try? await profileService.fetchPublicProfiles(currentAuthUserID: currentAuthUserID, authToken: token)) ?? []

        if !primaryProfiles.isEmpty {
            discoveryProfiles = applyViewerDistances(to: primaryProfiles)
            return
        }

        let publicFallbackProfiles = (try? await profileService.fetchPublicProfiles(currentAuthUserID: currentAuthUserID, authToken: nil)) ?? []

        if !publicFallbackProfiles.isEmpty {
            discoveryProfiles = applyViewerDistances(to: publicFallbackProfiles)
            return
        }

        if !discoveryProfiles.isEmpty {
            return
        }

        discoveryProfiles = fallbackDiscoveryProfiles()
    }

    private func fallbackDiscoveryProfiles() -> [UserProfile] {
        [
            UserProfile(id: UUID(), name: "Lisa B.", firstName: "Lisa", lastName: "Becker", email: "", phoneNumber: "", age: 31, city: "Cottbus", heightCm: 168, weightKg: 61, birthDate: Date(), birthPlace: "Cottbus", postalCode: "03042", streetAndHouseNumber: "", gender: .female, seekingGender: .male, searchingFor: "Feste Beziehung", bio: "Ich mag ehrliche Gespraeche, Reisen und gemeinsame Wochenenden.", interests: ["Tiefe Gespraeche", "Kulinarik", "Familie"], hobbies: [.reisen, .kochen, .wandern], personalityTraits: [.ehrlich, .humorvoll, .zuverlaessig], occupation: "Projektassistenz", photoSystemName: "person.crop.square", localPhotoCount: 1, hasConfirmedNoAIImages: true, idDataEditableByAdminOnly: false, verificationStatus: .verified, distanceKm: 12),
            UserProfile(id: UUID(), name: "Anna M.", firstName: "Anna", lastName: "Meyer", email: "", phoneNumber: "", age: 29, city: "Berlin", heightCm: 172, weightKg: 64, birthDate: Date(), birthPlace: "Berlin", postalCode: "10115", streetAndHouseNumber: "", gender: .female, seekingGender: .male, searchingFor: "Etwas Ernstes", bio: "Kunst, Kaffee und spontane Trips an die See.", interests: ["Kultur", "Kreativitaet", "Reiseplaene"], hobbies: [.kunst, .lesen, .fotografie], personalityTraits: [.kreativ, .neugierig, .positiv], occupation: "Designerin", photoSystemName: "person.crop.square", localPhotoCount: 1, hasConfirmedNoAIImages: true, idDataEditableByAdminOnly: false, verificationStatus: .verified, distanceKm: 54),
            UserProfile(id: UUID(), name: "Marie S.", firstName: "Marie", lastName: "Schulz", email: "", phoneNumber: "", age: 34, city: "Leipzig", heightCm: 165, weightKg: 58, birthDate: Date(), birthPlace: "Leipzig", postalCode: "04109", streetAndHouseNumber: "", gender: .female, seekingGender: .male, searchingFor: "Freundschaft und mehr", bio: "Natur, Musik und lange Spaziergaenge gefallen mir mehr als laute Clubs.", interests: ["Naturverbunden", "Achtsamkeit", "Musik"], hobbies: [.musik, .wandern, .yoga], personalityTraits: [.ruhig, .empathisch, .loyal], occupation: "Ergotherapeutin", photoSystemName: "person.crop.square", localPhotoCount: 1, hasConfirmedNoAIImages: true, idDataEditableByAdminOnly: false, verificationStatus: .verified, distanceKm: 83),
        ]
    }

    private func userFacingVerificationUploadMessage(for serverMessage: String) -> String {
        if serverMessage.localizedCaseInsensitiveContains("PocketBase-Schema")
            || serverMessage.localizedCaseInsensitiveContains("fehlen folgende Verifizierungsfelder") {
            return "Der PocketBase-Server ist noch nicht vollstaendig fuer die Verifizierung eingerichtet. Bitte lege in Dating2_0 alle Verifizierungsfelder an, besonders verificationFrontImage, verificationBackImage, verificationHologramImage, verificationSelfieImage, verificationSubmittedAt, verificationPrecheckSummary und verificationPrecheckDetails."
        }

        if serverMessage.localizedCaseInsensitiveContains("verificationHologramImage") {
            return "Der Server hat das Hologramm-Bild noch nicht gespeichert. Bitte pruefe das Hologramm-Feld in PocketBase oder versuche die Aufnahme noch einmal mit etwas Abstand und weniger Spiegelung."
        }

        if serverMessage.localizedCaseInsensitiveContains("nicht gespeichert") {
            return "Der Server hat mindestens ein Verifizierungsfeld nicht gespeichert. Bitte pruefe die Verifizierungsfelder in Dating2_0."
        }

        if serverMessage.localizedCaseInsensitiveContains("verificationFrontImage")
            || serverMessage.localizedCaseInsensitiveContains("verificationBackImage")
            || serverMessage.localizedCaseInsensitiveContains("verificationHologramImage")
            || serverMessage.localizedCaseInsensitiveContains("verificationSelfieImage")
            || serverMessage.localizedCaseInsensitiveContains("verificationSubmittedAt") {
            return "Der PocketBase-Server ist noch nicht fuer Verifizierungsuploads vorbereitet. Bitte lege zuerst die Verifizierungsfelder in Dating2_0 an."
        }

        if serverMessage.localizedCaseInsensitiveContains("nicht bestaetigt") {
            return "Der Server hat den Upload nicht sauber bestaetigt. Bitte versuche es direkt noch einmal."
        }

        return serverMessage
    }
}
