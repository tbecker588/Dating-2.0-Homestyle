import Foundation

enum MockProfiles {
    static let currentUser = UserProfile(
        id: UUID(),
        name: "Du",
        age: 31,
        city: "Hamburg",
        gender: .male,
        seekingGender: .female,
        bio: "Ich mag ehrliche Gespraeche, spontane Trips und gute Kaffee-Spots.",
        interests: ["Reisen", "Kochen", "Musik", "Wandern", "Fotografie"],
        hobbies: [.reisen, .kochen, .musik, .wandern, .fotografie],
        attachmentStyle: .secure,
        personalityTraits: [.humorvoll, .ehrlich, .zuverlaessig],
        occupation: "Produktmanager",
        photoSystemName: "person.crop.square.fill",
        verificationStatus: .verified,
        distanceKm: 0
    )

    static let singles: [UserProfile] = {
        let namesMale = ["Lukas", "Jonas", "Leon", "Finn", "Paul", "Noah", "Ben", "Elias", "Max", "Tim"]
        let namesFemale = ["Lena", "Mia", "Emma", "Hannah", "Sofia", "Lea", "Anna", "Marie", "Laura", "Julia"]
        let cities = ["Hamburg", "Berlin", "München", "Köln", "Frankfurt", "Stuttgart", "Düsseldorf", "Leipzig", "Dresden", "Bremen"]
        let bios = [
            "Ich liebe gute Gespräche und Abenteuer.",
            "Sportlich, spontan und immer für einen Kaffee zu haben.",
            "Reisen, Musik und Kochen sind meine Leidenschaften.",
            "Auf der Suche nach echten Verbindungen.",
            "Kunst, Natur und lange Spaziergänge am Wasser.",
            "Tech-Fan, Serienjunkie und Genießer.",
            "Ich mag ehrliche Menschen und neue Erfahrungen.",
            "Bücherwurm, Hobbykoch und immer neugierig."
        ]
        let interests = [
            ["Reisen", "Sport", "Musik", "Kochen", "Kino"],
            ["Lesen", "Fotografie", "Wandern", "Podcasts", "Yoga"],
            ["Gaming", "Brettspiele", "Tech", "Science", "Filme"],
            ["Tauchen", "Angeln", "Schwimmen", "Camping", "Natur"],
            ["Kunst", "Theater", "Zeichnen", "Schreiben", "Musik"],
            ["Fussball", "Laufen", "Radfahren", "Klettern", "Fitness"],
            ["Kochen", "Backen", "Fernsehen", "Serien", "Reisen"],
            ["Mode", "Fotografie", "Sprachen", "Ehrenamt", "Tiere"]
        ]
        let hobbies: [HobbyOption] = HobbyOption.allCases
        let attachmentStyles: [AttachmentStyle] = AttachmentStyle.allCases
        let allTraits: [PersonalityTrait] = PersonalityTrait.allCases
        let occupations = [
            "Softwareentwickler", "Lehrerin", "Krankenpfleger", "Ingenieur", "Designer",
            "Vertrieb", "Arzt", "Physiotherapeut", "Pilot", "Juristin",
            "Polizist", "Architektin", "Friseur", "Mechaniker", "Studentin"
        ]
        let verificationStates: [VerificationStatus] = [.verified, .pending, .unverified]
        var singles = [UserProfile]()
        let calendar = Calendar.current
        for i in 0..<5000 {
            let isMale = i % 2 == 0
            let name = isMale ? namesMale[i % namesMale.count] : namesFemale[i % namesFemale.count]
            let city = cities[i % cities.count]
            let age = Int.random(in: 18...55)
            let year = calendar.component(.year, from: Date()) - age
            let month = Int.random(in: 1...12)
            let day = Int.random(in: 1...28)
            let birthDate = calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? Date()
            let height = Int.random(in: 155...200)
            let weight = Int.random(in: 50...110)
            let bio = bios[i % bios.count]
            let userInterests = interests[i % interests.count]
            let hobbyCount = Int.random(in: 5...10)
            var userHobbies: [HobbyOption] = []
            for offset in 0..<hobbyCount {
                userHobbies.append(hobbies[(i + offset * 3) % hobbies.count])
            }
            userHobbies = Array(Set(userHobbies)).sorted { $0.title < $1.title }
            let traitCount = Int.random(in: 2...5)
            var userTraits: [PersonalityTrait] = []
            for offset in 0..<traitCount {
                userTraits.append(allTraits[(i + offset * 5) % allTraits.count])
            }
            userTraits = Array(Set(userTraits)).sorted { $0.title < $1.title }
            let photo = isMale ? "person.crop.square.fill" : "person.crop.square"
            let verification = verificationStates[i % verificationStates.count]
            let distance = Int.random(in: 1...120)
            let email = "testuser\(i)@mail.de"
            let phone = "+49151\(1000000 + i)"
            let attachmentStyle = attachmentStyles[i % attachmentStyles.count]
            let occupation = occupations[i % occupations.count]
            let profile = UserProfile(
                id: UUID(),
                name: name,
                firstName: name,
                lastName: "Test",
                email: email,
                phoneNumber: phone,
                age: age,
                city: city,
                heightCm: height,
                weightKg: weight,
                birthDate: birthDate,
                birthPlace: city,
                postalCode: String(format: "%05d", Int.random(in: 10000...99999)),
                streetAndHouseNumber: "Hauptstr. \(i % 100 + 1)",
                gender: isMale ? .male : .female,
                seekingGender: isMale ? .female : .male,
                bio: bio,
                interests: userInterests,
                hobbies: userHobbies,
                attachmentStyle: attachmentStyle,
                personalityTraits: userTraits,
                occupation: occupation,
                photoSystemName: photo,
                localPhotoCount: Int.random(in: 1...3),
                hasConfirmedNoAIImages: Bool.random(),
                idDataEditableByAdminOnly: false,
                verificationStatus: verification,
                distanceKm: distance
            )
            singles.append(profile)
        }
        return singles
    }()
}
