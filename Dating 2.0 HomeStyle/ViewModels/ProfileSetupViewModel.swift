import Foundation
import Combine

@MainActor
final class ProfileSetupViewModel: ObservableObject {
    static let searchingForOptions = ["Beziehung", "Lockere Partnerschaft", "Freundschaftlich, vielleicht mehr"]
    static let minimumRegistrationAge = 15

    @Published private(set) var isEditMode = false
    @Published var displayName = ""
    @Published var firstName = ""
    @Published var lastName = ""
    @Published var email = ""
    @Published var phoneNumber = ""
    @Published var ageValue = 30
    @Published var heightCm = 170
    @Published var weightKg = 70
    @Published var hasChildren: Bool? = nil
    @Published var birthDate = Calendar.current.date(byAdding: .year, value: -30, to: Date()) ?? Date()
    @Published var birthPlace = ""
    @Published var postalCode = ""
    @Published var city = ""
    @Published var street = ""
    @Published var houseNumber = ""
    @Published var streetAndHouseNumber = ""
    @Published var gender: Gender = .female
    @Published var seekingGender: Gender = .male
    @Published var searchingFor = ProfileSetupViewModel.searchingForOptions[0]
    @Published var bio = ""
    @Published var selectedInterests: Set<InterestOption> = []
    @Published var selectedHobbies: Set<HobbyOption> = []
    @Published var selectedPersonalityTraits: Set<PersonalityTrait> = []
    @Published var occupation = ""
    @Published var photoCount = 0
    @Published var hasConfirmedNoAIImages = false
    @Published var hasAcceptedPrivacyNotice = false
    @Published var preferredContact: UserProfile.ContactMethod = .none

    private var profileID: UUID = UUID()
    private var existingPhotoFileNames: [String] = []
    private var existingPhotoSystemName = "person.crop.square.fill"

    var canSave: Bool {
        hasValidFormFields
    }

    func toggleHobby(_ hobby: HobbyOption) {
        if selectedHobbies.contains(hobby) {
            selectedHobbies.remove(hobby)
            return
        }
        guard selectedHobbies.count < 6 else { return }
        selectedHobbies.insert(hobby)
    }

    func toggleInterest(_ interest: InterestOption) {
        if selectedInterests.contains(interest) {
            selectedInterests.remove(interest)
            return
        }
        selectedInterests.insert(interest)
    }

    func togglePersonalityTrait(_ trait: PersonalityTrait) {
        if selectedPersonalityTraits.contains(trait) {
            selectedPersonalityTraits.remove(trait)
            return
        }
        guard selectedPersonalityTraits.count < 6 else { return }
        selectedPersonalityTraits.insert(trait)
    }

    func updatePhotoCount(_ count: Int) {
        photoCount = min(8, max(0, count))
    }

    func setRegistrationEmail(_ value: String) {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !normalized.isEmpty {
            email = normalized
        }
    }

    func applyExistingProfile(_ profile: UserProfile) {
        isEditMode = true
        profileID = profile.id
        existingPhotoFileNames = profile.localPhotoFileNames
        existingPhotoSystemName = profile.photoSystemName
        displayName = profile.name
        firstName = profile.firstName
        lastName = profile.lastName
        email = profile.email
        phoneNumber = profile.phoneNumber
        ageValue = Self.age(from: profile.birthDate)
        heightCm = profile.heightCm
        weightKg = profile.weightKg
        hasChildren = profile.hasChildren
        birthDate = profile.birthDate
        birthPlace = profile.birthPlace
        postalCode = profile.postalCode
        city = profile.city
        streetAndHouseNumber = profile.streetAndHouseNumber
        let addressParts = Self.splitStreetAndHouseNumber(profile.streetAndHouseNumber)
        street = addressParts.street
        houseNumber = addressParts.houseNumber
        gender = profile.gender
        seekingGender = profile.seekingGender
        searchingFor = Self.searchingForOptions.contains(profile.searchingFor) ? profile.searchingFor : Self.searchingForOptions[0]
        bio = profile.bio
        selectedInterests = Set(profile.interests.compactMap { title in
            InterestOption.allCases.first(where: { $0.title == title })
        })
        selectedHobbies = Set(profile.hobbies)
        selectedPersonalityTraits = Set(profile.personalityTraits)
        occupation = profile.occupation
        preferredContact = profile.preferredContact
        photoCount = max(profile.localPhotoCount, profile.localPhotoFileNames.count)
        hasConfirmedNoAIImages = profile.hasConfirmedNoAIImages
        hasAcceptedPrivacyNotice = true
    }

    func enforceBioLimit() {
        if bio.count > 1000 {
            bio = String(bio.prefix(1000))
        }
    }

    func normalizePostalCode() {
        let digits = postalCode.filter(\.isNumber)
        postalCode = String(digits.prefix(5))
    }

    func normalizePhoneNumber() {
        let digits = phoneNumber.filter(\.isNumber)
        phoneNumber = String(digits.prefix(15))
    }

    func syncAgeWithBirthDate() {
        let nextAge = Self.age(from: birthDate)
        if ageValue != nextAge {
            ageValue = nextAge
        }
    }

    private static func splitStreetAndHouseNumber(_ value: String) -> (street: String, houseNumber: String) {
        let raw = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return ("", "") }

        let pattern = #"^(.*?)(?:\s+)(\d+[\w\-/]*)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return (raw, "")
        }

        let range = NSRange(location: 0, length: raw.utf16.count)
        guard let match = regex.firstMatch(in: raw, range: range),
              let streetRange = Range(match.range(at: 1), in: raw),
              let houseRange = Range(match.range(at: 2), in: raw) else {
            return (raw, "")
        }

        return (
            String(raw[streetRange]).trimmingCharacters(in: .whitespacesAndNewlines),
            String(raw[houseRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    private static func combineStreetAndHouseNumber(_ street: String, _ houseNumber: String) -> String {
        let normalizedStreet = street.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedHouseNumber = houseNumber.trimmingCharacters(in: .whitespacesAndNewlines)

        if normalizedStreet.isEmpty { return normalizedHouseNumber }
        if normalizedHouseNumber.isEmpty { return normalizedStreet }
        return "\(normalizedStreet) \(normalizedHouseNumber)"
    }

    private static func age(from birthDate: Date) -> Int {
        max(0, Calendar.current.dateComponents([.year], from: birthDate, to: Date()).year ?? 0)
    }

    private static var latestAllowedBirthDate: Date {
        Calendar.current.date(byAdding: .year, value: -minimumRegistrationAge, to: Date()) ?? Date()
    }

    var latestAllowedBirthDate: Date {
        Self.latestAllowedBirthDate
    }

    func buildProfile() -> UserProfile {
        let interests = selectedInterests.sorted { $0.title < $1.title }
        let hobbies = selectedHobbies.sorted { $0.title < $1.title }
        let traits = selectedPersonalityTraits.sorted { $0.title < $1.title }
        let normalizedDisplayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedFirstName = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedLastName = lastName.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedBirthDate = min(birthDate, Date())
        let normalizedAge = Self.age(from: normalizedBirthDate)
        let combinedStreetAndHouseNumber = Self.combineStreetAndHouseNumber(street, houseNumber)

        var profile = UserProfile(
            id: profileID,
            name: normalizedDisplayName.isEmpty ? (normalizedFirstName.isEmpty ? "ToBeDe Mitglied" : normalizedFirstName) : normalizedDisplayName,
            firstName: normalizedFirstName,
            lastName: normalizedLastName,
            email: email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            phoneNumber: phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines),
            age: normalizedAge,
            city: city.trimmingCharacters(in: .whitespacesAndNewlines),
            heightCm: heightCm,
            weightKg: weightKg,
            hasChildren: hasChildren,
            birthDate: normalizedBirthDate,
            birthPlace: birthPlace.trimmingCharacters(in: .whitespacesAndNewlines),
            postalCode: postalCode,
            streetAndHouseNumber: combinedStreetAndHouseNumber,
            gender: gender,
            seekingGender: seekingGender,
            searchingFor: searchingFor.trimmingCharacters(in: .whitespacesAndNewlines),
            bio: bio,
            interests: interests.map(\.title),
            hobbies: hobbies,
            personalityTraits: traits,
            occupation: occupation.trimmingCharacters(in: .whitespacesAndNewlines),
            photoSystemName: existingPhotoSystemName,
            localPhotoCount: photoCount,
            localPhotoFileNames: existingPhotoFileNames,
            hasConfirmedNoAIImages: photoCount >= 3 || hasConfirmedNoAIImages,
            idDataEditableByAdminOnly: true,
            verificationStatus: .pending,
            distanceKm: 0
        )
        profile.preferredContact = preferredContact
        return profile
    }

    private var phoneDigits: String {
        phoneNumber.filter(\.isNumber)
    }

    private var hasValidFormFields: Bool {
        !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !firstName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !lastName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && email.contains("@")
            && email.contains(".")
            && !birthPlace.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && birthDate <= Self.latestAllowedBirthDate
            && hasChildren != nil
            && !street.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !houseNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !occupation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !bio.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (3...6).contains(selectedHobbies.count)
            && (3...6).contains(selectedPersonalityTraits.count)
            && bio.count <= 1000
            && photoCount >= 3
            && heightCm >= 120
            && heightCm <= 230
            && weightKg >= 35
            && weightKg <= 300
            && postalCode.count == 5
            && Int(postalCode) != nil
            && phoneDigits.count >= 6
            && preferredContact != .none
    }
}
