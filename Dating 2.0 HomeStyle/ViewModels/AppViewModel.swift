import Foundation
import Combine

@MainActor
final class AppViewModel: ObservableObject {
    private enum StorageKeys {
        static let isLoggedIn = "app.isLoggedIn"
        static let hasCompletedProfileSetup = "app.hasCompletedProfileSetup"
        static let currentUser = "app.currentUser"
        static let registeredEmail = "app.registeredEmail"
        static let registeredPassword = "app.registeredPassword"
    }

    @Published var isLoggedIn: Bool
    @Published var hasCompletedProfileSetup: Bool
    @Published var currentUser: UserProfile?
    @Published private(set) var hasRegisteredAccount: Bool

    private var registeredEmail: String
    private var registeredPassword: String
    private let localProfileStorage = LocalProfileStorage()

    var registrationEmail: String {
        registeredEmail
    }

    init() {
        let defaults = UserDefaults.standard
        isLoggedIn = defaults.bool(forKey: StorageKeys.isLoggedIn)
        hasCompletedProfileSetup = defaults.bool(forKey: StorageKeys.hasCompletedProfileSetup)
        registeredEmail = defaults.string(forKey: StorageKeys.registeredEmail) ?? ""
        registeredPassword = defaults.string(forKey: StorageKeys.registeredPassword) ?? ""
        hasRegisteredAccount = !registeredEmail.isEmpty && !registeredPassword.isEmpty

        if let fileProfile = localProfileStorage.loadProfile() {
            currentUser = fileProfile
            hasCompletedProfileSetup = true
        } else if let data = defaults.data(forKey: StorageKeys.currentUser),
                  let user = try? JSONDecoder().decode(UserProfile.self, from: data) {
            currentUser = user
        } else {
            currentUser = nil
        }
    }

    func login(email: String, password: String) -> String? {
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !normalizedEmail.isEmpty, !normalizedPassword.isEmpty else {
            return "Bitte E-Mail und Passwort eingeben."
        }
        guard hasRegisteredAccount else {
            return "Kein Konto vorhanden. Bitte zuerst registrieren."
        }
        guard normalizedEmail == registeredEmail, normalizedPassword == registeredPassword else {
            return "E-Mail oder Passwort ist falsch."
        }
        guard hasCompletedProfileSetup, currentUser != nil else {
            return "Profil noch nicht vollstaendig. Bitte Registrierung abschliessen."
        }

        isLoggedIn = true
        persistState()
        return nil
    }

    func registerAccount(email: String, password: String) -> String? {
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)

        guard normalizedEmail.contains("@"), normalizedEmail.contains(".") else {
            return "Bitte eine gueltige E-Mail angeben."
        }
        guard normalizedPassword.count >= 6 else {
            return "Das Passwort muss mindestens 6 Zeichen haben."
        }

        registeredEmail = normalizedEmail
        registeredPassword = normalizedPassword
        hasRegisteredAccount = true
        isLoggedIn = false
        hasCompletedProfileSetup = false
        currentUser = nil
        persistState()
        return nil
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
        persistState()
    }

    func updateEditableProfile(profile draft: UserProfile, imageDatas: [Data]) {
        guard var mergedProfile = currentUser else {
            completeProfileSetup(profile: draft, imageDatas: imageDatas)
            return
        }

        mergedProfile.preferredContact = draft.preferredContact
        mergedProfile.seekingGender = draft.seekingGender
        mergedProfile.bio = draft.bio
        mergedProfile.interests = draft.interests
        mergedProfile.hobbies = draft.hobbies
        mergedProfile.attachmentStyle = draft.attachmentStyle
        mergedProfile.personalityTraits = draft.personalityTraits
        mergedProfile.occupation = draft.occupation
        mergedProfile.hasConfirmedNoAIImages = draft.hasConfirmedNoAIImages

        completeProfileSetup(profile: mergedProfile, imageDatas: imageDatas)
    }

    private func persistState() {
        let defaults = UserDefaults.standard
        defaults.set(isLoggedIn, forKey: StorageKeys.isLoggedIn)
        defaults.set(hasCompletedProfileSetup, forKey: StorageKeys.hasCompletedProfileSetup)
        defaults.set(registeredEmail, forKey: StorageKeys.registeredEmail)
        defaults.set(registeredPassword, forKey: StorageKeys.registeredPassword)

        if let currentUser,
           let encoded = try? JSONEncoder().encode(currentUser) {
            defaults.set(encoded, forKey: StorageKeys.currentUser)
        } else {
            defaults.removeObject(forKey: StorageKeys.currentUser)
        }
    }
}
