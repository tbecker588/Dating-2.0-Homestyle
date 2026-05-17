import Foundation
import Combine

@MainActor
final class ProfileSetupViewModel: ObservableObject {
    @Published private(set) var isEditMode = false
    @Published var firstName = ""
    @Published var lastName = ""
    @Published var email = ""
    @Published var phoneNumber = ""
    @Published var heightCm = 170
    @Published var weightKg = 70
    @Published var birthDate = Calendar.current.date(byAdding: .year, value: -30, to: Date()) ?? Date()
    @Published var birthPlace = ""
    @Published var postalCode = ""
    @Published var city = ""
    @Published var streetAndHouseNumber = ""
    @Published var gender: Gender = .female
    @Published var seekingGender: Gender = .male
    @Published var bio = ""
    @Published var selectedHobbies: Set<HobbyOption> = []
    @Published var selectedPersonalityTraits: Set<PersonalityTrait> = []
    @Published var attachmentStyle: AttachmentStyle = .secure
    @Published var occupation = ""
    @Published var photoCount = 0
    @Published var hasConfirmedNoAIImages = false
    @Published var hasAcceptedPrivacyNotice = false
    @Published var preferredContact: UserProfile.ContactMethod = .none

    private var profileID: UUID = MockProfiles.currentUser.id
    private var existingPhotoFileNames: [String] = []
    private var existingPhotoSystemName = "person.crop.square.fill"

    var canSave: Bool {
        !firstName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !lastName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && email.contains("@")
            && email.contains(".")
            && phoneDigits.count >= 6
            && !birthPlace.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !postalCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !streetAndHouseNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !bio.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && bio.count <= 1000
            && selectedHobbies.count >= 5
            && selectedHobbies.count <= 10
            && selectedPersonalityTraits.count <= 5
            && !occupation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && photoCount >= 3
            && photoCount <= 8
            && hasConfirmedNoAIImages
            && hasAcceptedPrivacyNotice
            && heightCm >= 120
            && heightCm <= 230
            && weightKg >= 35
            && weightKg <= 300
            && postalCode.count == 5
            && Int(postalCode) != nil
    }

    var age: Int {
        max(18, Calendar.current.dateComponents([.year], from: birthDate, to: Date()).year ?? 18)
    }

    func toggleHobby(_ hobby: HobbyOption) {
        if selectedHobbies.contains(hobby) {
            selectedHobbies.remove(hobby)
            return
        }
        guard selectedHobbies.count < 10 else { return }
        selectedHobbies.insert(hobby)
    }

    func togglePersonalityTrait(_ trait: PersonalityTrait) {
        if selectedPersonalityTraits.contains(trait) {
            selectedPersonalityTraits.remove(trait)
            return
        }
        guard selectedPersonalityTraits.count < 5 else { return }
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
        firstName = profile.firstName
        lastName = profile.lastName
        email = profile.email
        phoneNumber = profile.phoneNumber
        heightCm = profile.heightCm
        weightKg = profile.weightKg
        birthDate = profile.birthDate
        birthPlace = profile.birthPlace
        postalCode = profile.postalCode
        city = profile.city
        streetAndHouseNumber = profile.streetAndHouseNumber
        gender = profile.gender
        seekingGender = profile.seekingGender
        bio = profile.bio
        selectedHobbies = Set(profile.hobbies)
        selectedPersonalityTraits = Set(profile.personalityTraits)
        attachmentStyle = profile.attachmentStyle
        occupation = profile.occupation
        preferredContact = profile.preferredContact
        photoCount = profile.localPhotoCount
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

    func buildProfile() -> UserProfile {
        let hobbies = selectedHobbies.sorted { $0.title < $1.title }
        let traits = selectedPersonalityTraits.sorted { $0.title < $1.title }
        let fullName = "\(firstName.trimmingCharacters(in: .whitespacesAndNewlines)) \(lastName.trimmingCharacters(in: .whitespacesAndNewlines))"
            .trimmingCharacters(in: .whitespacesAndNewlines)

        var profile = UserProfile(
            id: profileID,
            name: fullName,
            firstName: firstName.trimmingCharacters(in: .whitespacesAndNewlines),
            lastName: lastName.trimmingCharacters(in: .whitespacesAndNewlines),
            email: email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            phoneNumber: phoneNumber,
            age: age,
            city: city,
            heightCm: heightCm,
            weightKg: weightKg,
            birthDate: birthDate,
            birthPlace: birthPlace.trimmingCharacters(in: .whitespacesAndNewlines),
            postalCode: postalCode,
            streetAndHouseNumber: streetAndHouseNumber.trimmingCharacters(in: .whitespacesAndNewlines),
            gender: gender,
            seekingGender: seekingGender,
            bio: bio,
            interests: hobbies.map(\.title),
            hobbies: hobbies,
            attachmentStyle: attachmentStyle,
            personalityTraits: traits,
            occupation: occupation.trimmingCharacters(in: .whitespacesAndNewlines),
            photoSystemName: existingPhotoSystemName,
            localPhotoCount: photoCount,
            localPhotoFileNames: existingPhotoFileNames,
            hasConfirmedNoAIImages: hasConfirmedNoAIImages,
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
}
