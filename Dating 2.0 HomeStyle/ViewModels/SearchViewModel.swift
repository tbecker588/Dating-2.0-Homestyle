import Foundation
import Combine

@MainActor
final class SearchViewModel: ObservableObject {
    private enum FilterBounds {
        static let minAge = 15
        static let maxAge = 70
        static let minHeightCm = 140
        static let maxHeightCm = 220
        static let minDistanceKm = 1
        static let maxDistanceKm = 200
    }

    private enum FilterKeys {
        static let minAge             = "search.minAge"
        static let maxAge             = "search.maxAge"
        static let minHeightCm        = "search.minHeightCm"
        static let maxHeightCm        = "search.maxHeightCm"
        static let maxDistanceKm      = "search.maxDistanceKm"
        static let selectedGender     = "search.selectedGender"
        static let selectedZodiacSign = "search.selectedZodiacSign"
        static let cityQuery          = "search.cityQuery"
        static let occupationQuery    = "search.occupationQuery"
        static let verifiedOnly       = "search.verifiedOnly"
        static let selectedHobbies    = "search.selectedHobbies"
        static let selectedTraits     = "search.selectedTraits"
    }

    static let allZodiacSigns: [(name: String, symbol: String)] = [
        ("Widder",     "♈"),
        ("Stier",      "♉"),
        ("Zwillinge",  "♊"),
        ("Krebs",      "♋"),
        ("Löwe",       "♌"),
        ("Jungfrau",   "♍"),
        ("Waage",      "♎"),
        ("Skorpion",   "♏"),
        ("Schütze",    "♐"),
        ("Steinbock",  "♑"),
        ("Wassermann", "♒"),
        ("Fische",     "♓")
    ]

    @Published var profiles: [UserProfile]
    @Published var minAge = FilterBounds.minAge
    @Published var maxAge = FilterBounds.maxAge
    @Published var minHeightCm = FilterBounds.minHeightCm
    @Published var maxHeightCm = FilterBounds.maxHeightCm
    @Published var maxDistanceKm = FilterBounds.maxDistanceKm
    @Published var selectedGender: Gender? = nil
    @Published var selectedZodiacSign: String? = nil
    @Published var cityQuery = ""
    @Published var occupationQuery = ""
    @Published var verifiedOnly = false
    @Published var selectedHobbies: Set<HobbyOption> = []
    @Published var selectedTraits: Set<PersonalityTrait> = []
    let requiredGender: Gender

    init(profiles: [UserProfile], requiredGender: Gender) {
        self.profiles = profiles
        self.requiredGender = requiredGender
        loadFilters()
        selectedGender = requiredGender
        normalizeFilters()
    }

    func setProfiles(_ profiles: [UserProfile]) {
        self.profiles = profiles
    }

    func saveFilters() {
        normalizeFilters()
        let d = UserDefaults.standard
        d.set(minAge,              forKey: FilterKeys.minAge)
        d.set(maxAge,              forKey: FilterKeys.maxAge)
        d.set(minHeightCm,         forKey: FilterKeys.minHeightCm)
        d.set(maxHeightCm,         forKey: FilterKeys.maxHeightCm)
        d.set(maxDistanceKm,       forKey: FilterKeys.maxDistanceKm)
        d.set(selectedGender?.rawValue,          forKey: FilterKeys.selectedGender)
        d.set(selectedZodiacSign,                forKey: FilterKeys.selectedZodiacSign)
        d.set(cityQuery,           forKey: FilterKeys.cityQuery)
        d.set(occupationQuery,     forKey: FilterKeys.occupationQuery)
        d.set(verifiedOnly,        forKey: FilterKeys.verifiedOnly)
        d.set(selectedHobbies.map(\.rawValue),   forKey: FilterKeys.selectedHobbies)
        d.set(selectedTraits.map(\.rawValue),    forKey: FilterKeys.selectedTraits)
    }

    private func loadFilters() {
        let d = UserDefaults.standard
        guard d.object(forKey: FilterKeys.minAge) != nil else { return }
        minAge         = d.integer(forKey: FilterKeys.minAge)
        maxAge         = d.integer(forKey: FilterKeys.maxAge)
        minHeightCm    = d.integer(forKey: FilterKeys.minHeightCm)
        maxHeightCm    = d.integer(forKey: FilterKeys.maxHeightCm)
        maxDistanceKm  = d.integer(forKey: FilterKeys.maxDistanceKm)
        if let raw = d.string(forKey: FilterKeys.selectedGender) {
            selectedGender = Gender(rawValue: raw)
        }
        selectedZodiacSign = d.string(forKey: FilterKeys.selectedZodiacSign)
        cityQuery      = d.string(forKey: FilterKeys.cityQuery) ?? ""
        occupationQuery = d.string(forKey: FilterKeys.occupationQuery) ?? ""
        verifiedOnly   = d.bool(forKey: FilterKeys.verifiedOnly)
        if let raws = d.stringArray(forKey: FilterKeys.selectedHobbies) {
            selectedHobbies = Set(raws.compactMap { HobbyOption(rawValue: $0) })
        }
        if let raws = d.stringArray(forKey: FilterKeys.selectedTraits) {
            selectedTraits = Set(raws.compactMap { PersonalityTrait(rawValue: $0) })
        }

        normalizeFilters()
    }

    var filteredProfiles: [UserProfile] {
        profiles
            .filter { profile in
                let ageMatch = profile.age >= minAge && profile.age <= maxAge
                let heightMatch = profile.heightCm >= minHeightCm && profile.heightCm <= maxHeightCm
                let distanceMatch = profile.distanceKm <= maxDistanceKm
                let genderMatch = profile.gender == requiredGender
                let zodiacMatch = selectedZodiacSign == nil || profile.zodiacSign == selectedZodiacSign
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
        clearSavedFilters()
        minAge = FilterBounds.minAge
        maxAge = FilterBounds.maxAge
        minHeightCm = FilterBounds.minHeightCm
        maxHeightCm = FilterBounds.maxHeightCm
        maxDistanceKm = FilterBounds.maxDistanceKm
        selectedGender = requiredGender
        selectedZodiacSign = nil
        cityQuery = ""
        occupationQuery = ""
        verifiedOnly = false
        selectedHobbies = []
        selectedTraits = []
        normalizeFilters()
    }

    private func score(for profile: UserProfile) -> Int {
        var value = 0

        value += max(0, 100 - abs(profile.age - midpoint(of: minAge...maxAge)) * 2)
        value += max(0, 80 - abs(profile.heightCm - midpoint(of: minHeightCm...maxHeightCm)))
        value += max(0, 120 - profile.distanceKm)
        value += profile.verificationStatus == .verified ? 50 : 0
        value += selectedZodiacSign == nil || profile.zodiacSign == selectedZodiacSign ? 25 : 0
        value += Set(profile.hobbies).intersection(selectedHobbies).count * 30
        value += Set(profile.personalityTraits).intersection(selectedTraits).count * 25
        return value
    }

    private func midpoint(of range: ClosedRange<Int>) -> Int {
        (range.lowerBound + range.upperBound) / 2
    }

    private func normalizeFilters() {
        minAge = min(max(minAge, FilterBounds.minAge), FilterBounds.maxAge)
        maxAge = min(max(maxAge, FilterBounds.minAge), FilterBounds.maxAge)
        if minAge > maxAge {
            swap(&minAge, &maxAge)
        }

        minHeightCm = min(max(minHeightCm, FilterBounds.minHeightCm), FilterBounds.maxHeightCm)
        maxHeightCm = min(max(maxHeightCm, FilterBounds.minHeightCm), FilterBounds.maxHeightCm)
        if minHeightCm > maxHeightCm {
            swap(&minHeightCm, &maxHeightCm)
        }

        maxDistanceKm = min(max(maxDistanceKm, FilterBounds.minDistanceKm), FilterBounds.maxDistanceKm)
    }

    private func clearSavedFilters() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: FilterKeys.minAge)
        defaults.removeObject(forKey: FilterKeys.maxAge)
        defaults.removeObject(forKey: FilterKeys.minHeightCm)
        defaults.removeObject(forKey: FilterKeys.maxHeightCm)
        defaults.removeObject(forKey: FilterKeys.maxDistanceKm)
        defaults.removeObject(forKey: FilterKeys.selectedGender)
        defaults.removeObject(forKey: FilterKeys.selectedZodiacSign)
        defaults.removeObject(forKey: FilterKeys.cityQuery)
        defaults.removeObject(forKey: FilterKeys.occupationQuery)
        defaults.removeObject(forKey: FilterKeys.verifiedOnly)
        defaults.removeObject(forKey: FilterKeys.selectedHobbies)
        defaults.removeObject(forKey: FilterKeys.selectedTraits)
    }
}
