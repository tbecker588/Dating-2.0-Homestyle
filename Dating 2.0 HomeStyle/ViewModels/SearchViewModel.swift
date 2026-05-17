import Foundation
import Combine

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var profiles: [UserProfile]
    @Published var minAge = 18
    @Published var maxAge = 60
    @Published var minHeightCm = 150
    @Published var maxHeightCm = 210
    @Published var maxDistanceKm = 100
    @Published var selectedGender: Gender? = nil
    @Published var selectedZodiacSign: String? = nil
    @Published var selectedAttachmentStyle: AttachmentStyle? = nil
    @Published var cityQuery = ""
    @Published var occupationQuery = ""
    @Published var verifiedOnly = false
    @Published var selectedHobbies: Set<HobbyOption> = []
    @Published var selectedTraits: Set<PersonalityTrait> = []

    init(profiles: [UserProfile]) {
        self.profiles = profiles
    }

    var availableZodiacSigns: [String] {
        Array(Set(profiles.map(\.zodiacSign))).filter { !$0.isEmpty }.sorted()
    }

    var filteredProfiles: [UserProfile] {
        profiles
            .filter { profile in
                let ageMatch = profile.age >= minAge && profile.age <= maxAge
                let heightMatch = profile.heightCm >= minHeightCm && profile.heightCm <= maxHeightCm
                let distanceMatch = profile.distanceKm <= maxDistanceKm
                let genderMatch = selectedGender == nil || profile.gender == selectedGender
                let zodiacMatch = selectedZodiacSign == nil || profile.zodiacSign == selectedZodiacSign
                let attachmentMatch = selectedAttachmentStyle == nil || profile.attachmentStyle == selectedAttachmentStyle
                let cityMatch = cityQuery.isEmpty || profile.city.localizedCaseInsensitiveContains(cityQuery.trimmingCharacters(in: .whitespacesAndNewlines))
                let occupationMatch = occupationQuery.isEmpty || profile.occupation.localizedCaseInsensitiveContains(occupationQuery.trimmingCharacters(in: .whitespacesAndNewlines))
                let verificationMatch = !verifiedOnly || profile.verificationStatus == .verified
                let hobbyMatch = selectedHobbies.isEmpty || !Set(profile.hobbies).intersection(selectedHobbies).isEmpty
                let traitMatch = selectedTraits.isEmpty || !Set(profile.personalityTraits).intersection(selectedTraits).isEmpty

                return ageMatch
                    && heightMatch
                    && distanceMatch
                    && genderMatch
                    && zodiacMatch
                    && attachmentMatch
                    && cityMatch
                    && occupationMatch
                    && verificationMatch
                    && hobbyMatch
                    && traitMatch
            }
            .sorted { lhs, rhs in
                score(for: lhs) > score(for: rhs)
            }
    }

    func toggleHobby(_ hobby: HobbyOption) {
        if selectedHobbies.contains(hobby) {
            selectedHobbies.remove(hobby)
        } else {
            selectedHobbies.insert(hobby)
        }
    }

    func toggleTrait(_ trait: PersonalityTrait) {
        if selectedTraits.contains(trait) {
            selectedTraits.remove(trait)
        } else {
            selectedTraits.insert(trait)
        }
    }

    func resetFilters() {
        minAge = 18
        maxAge = 60
        minHeightCm = 150
        maxHeightCm = 210
        maxDistanceKm = 100
        selectedGender = nil
        selectedZodiacSign = nil
        selectedAttachmentStyle = nil
        cityQuery = ""
        occupationQuery = ""
        verifiedOnly = false
        selectedHobbies = []
        selectedTraits = []
    }

    private func score(for profile: UserProfile) -> Int {
        var value = 0

        value += max(0, 100 - abs(profile.age - midpoint(of: minAge...maxAge)) * 2)
        value += max(0, 80 - abs(profile.heightCm - midpoint(of: minHeightCm...maxHeightCm)))
        value += max(0, 120 - profile.distanceKm)
        value += profile.verificationStatus == .verified ? 50 : 0
        value += selectedZodiacSign == nil || profile.zodiacSign == selectedZodiacSign ? 25 : 0
        value += selectedAttachmentStyle == nil || profile.attachmentStyle == selectedAttachmentStyle ? 25 : 0
        value += Set(profile.hobbies).intersection(selectedHobbies).count * 30
        value += Set(profile.personalityTraits).intersection(selectedTraits).count * 25
        return value
    }

    private func midpoint(of range: ClosedRange<Int>) -> Int {
        (range.lowerBound + range.upperBound) / 2
    }
}
