import Foundation

enum HobbyOption: String, Codable, CaseIterable, Identifiable {
    case reisen
    case sport
    case kochen
    case musik
    case lesen
    case gaming
    case fotografie
    case kunst
    case wandern
    case kino
    case tauchen
    case angeln
    case fussball
    case fernsehen
    case yoga
    case laufen
    case radfahren
    case schwimmen
    case klettern
    case tanzen
    case zeichnen
    case schreiben
    case gartenarbeit
    case backen
    case theater
    case podcasts
    case camping
    case skifahren
    case mode
    case ehrenamt
    case sprachen
    case handwerken
    case autos
    case sammeln
    case science
    case meditation
    case brettspiele
    case eSport
    case astrologie
    case tiere

    var id: String { rawValue }

    var title: String {
        switch self {
        case .reisen: return "Reisen"
        case .sport: return "Sport"
        case .kochen: return "Kochen"
        case .musik: return "Musik"
        case .lesen: return "Lesen"
        case .gaming: return "Gaming"
        case .fotografie: return "Fotografie"
        case .kunst: return "Kunst"
        case .wandern: return "Wandern"
        case .kino: return "Kino"
        case .tauchen: return "Tauchen"
        case .angeln: return "Angeln"
        case .fussball: return "Fussball"
        case .fernsehen: return "Fernsehen"
        case .yoga: return "Yoga"
        case .laufen: return "Laufen"
        case .radfahren: return "Radfahren"
        case .schwimmen: return "Schwimmen"
        case .klettern: return "Klettern"
        case .tanzen: return "Tanzen"
        case .zeichnen: return "Zeichnen"
        case .schreiben: return "Schreiben"
        case .gartenarbeit: return "Gartenarbeit"
        case .backen: return "Backen"
        case .theater: return "Theater"
        case .podcasts: return "Podcasts"
        case .camping: return "Camping"
        case .skifahren: return "Skifahren"
        case .mode: return "Mode"
        case .ehrenamt: return "Ehrenamt"
        case .sprachen: return "Sprachen"
        case .handwerken: return "Handwerken"
        case .autos: return "Autos"
        case .sammeln: return "Sammeln"
        case .science: return "Science"
        case .meditation: return "Meditation"
        case .brettspiele: return "Brettspiele"
        case .eSport: return "E-Sport"
        case .astrologie: return "Astrologie"
        case .tiere: return "Tiere"
        }
    }
}

enum InterestOption: String, Codable, CaseIterable, Identifiable {
    case tiefgang
    case familienleben
    case karriere
    case achtsamkeit
    case kultur
    case reisenPlanen
    case technik
    case psychologie
    case kulinarik
    case naturverbundenheit
    case fitnessLifestyle
    case kreativitaet
    case spiritualitaet
    case nachhaltigkeit
    case tierschutz
    case sozialesEngagement

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tiefgang: return "Tiefe Gespraeche"
        case .familienleben: return "Familie"
        case .karriere: return "Karriere"
        case .achtsamkeit: return "Achtsamkeit"
        case .kultur: return "Kultur"
        case .reisenPlanen: return "Reiseplaene"
        case .technik: return "Technik"
        case .psychologie: return "Psychologie"
        case .kulinarik: return "Kulinarik"
        case .naturverbundenheit: return "Naturverbunden"
        case .fitnessLifestyle: return "Lifestyle"
        case .kreativitaet: return "Kreativitaet"
        case .spiritualitaet: return "Spiritualitaet"
        case .nachhaltigkeit: return "Nachhaltigkeit"
        case .tierschutz: return "Tierschutz"
        case .sozialesEngagement: return "Engagement"
        }
    }
}

enum PersonalityTrait: String, Codable, CaseIterable, Identifiable {
    case empathisch
    case humorvoll
    case loyal
    case abenteuerlustig
    case kreativ
    case ruhig
    case kommunikativ
    case spontan
    case zielstrebig
    case romantisch
    case reflektiert
    case familienmensch
    case tierlieb
    case sportlich
    case geduldig
    case ehrlich
    case neugierig
    case zuverlaessig
    case tiefgruendig
    case positiv

    var id: String { rawValue }

    var title: String {
        switch self {
        case .empathisch: return "Empathisch"
        case .humorvoll: return "Humorvoll"
        case .loyal: return "Loyal"
        case .abenteuerlustig: return "Abenteuerlustig"
        case .kreativ: return "Kreativ"
        case .ruhig: return "Ruhig"
        case .kommunikativ: return "Kommunikativ"
        case .spontan: return "Spontan"
        case .zielstrebig: return "Zielstrebig"
        case .romantisch: return "Romantisch"
        case .reflektiert: return "Reflektiert"
        case .familienmensch: return "Familienmensch"
        case .tierlieb: return "Tierlieb"
        case .sportlich: return "Sportlich"
        case .geduldig: return "Geduldig"
        case .ehrlich: return "Ehrlich"
        case .neugierig: return "Neugierig"
        case .zuverlaessig: return "Zuverlaessig"
        case .tiefgruendig: return "Tiefgruendig"
        case .positiv: return "Positiv"
        }
    }
}

enum Gender: String, Codable, CaseIterable, Identifiable {
    case female
    case male
    case diverse

    var id: String { rawValue }

    var title: String {
        switch self {
        case .female:
            return "Frau"
        case .male:
            return "Mann"
        case .diverse:
            return "Divers"
        }
    }
}

enum AccountStatus: String, Codable, CaseIterable {
    case active
    case disabled
    case deleted

    var title: String {
        switch self {
        case .active:
            return "Aktiv"
        case .disabled:
            return "Deaktiviert"
        case .deleted:
            return "Geloescht"
        }
    }
}

struct UserProfile: Identifiable, Codable, Hashable {
    enum ContactMethod: String, Codable, CaseIterable, Identifiable {
        case none
        case email
        case phone
        case whatsapp
        case imessage

        var id: String { rawValue }
        var title: String {
            switch self {
            case .none: return "Keine Angabe"
            case .email: return "E-Mail"
            case .phone: return "Telefon"
            case .whatsapp: return "WhatsApp"
            case .imessage: return "iMessage"
            }
        }
    }

    let id: UUID
    var authUserId: String? = nil
    var preferredContact: ContactMethod = .none
    var name: String
    var firstName: String = ""
    var lastName: String = ""
    var email: String = ""
    var phoneNumber: String = ""
    var age: Int
    var city: String
    var heightCm: Int = 170
    var weightKg: Int = 70
    var hasChildren: Bool? = nil
    var birthDate: Date = Date()
    var birthPlace: String = ""
    var postalCode: String = ""
    var streetAndHouseNumber: String = ""
    var gender: Gender
    var seekingGender: Gender
    var searchingFor: String = ""
    var bio: String
    var interests: [String] = []
    var hobbies: [HobbyOption] = []
    var personalityTraits: [PersonalityTrait] = []
    var occupation: String = ""
    var photoSystemName: String
    var localPhotoCount: Int = 0
    var localPhotoFileNames: [String] = []
    var remoteImageURL: String = ""
    var remoteImageURLs: [String] = []
    var locationLatitude: Double? = nil
    var locationLongitude: Double? = nil
    var hasConfirmedNoAIImages: Bool = false
    var idDataEditableByAdminOnly: Bool = false
    var accountStatus: AccountStatus = .active
    var verificationStatus: VerificationStatus
    var distanceKm: Int

    var isSeedTestAccount: Bool {
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return normalizedEmail.hasPrefix("seed.") && normalizedEmail.hasSuffix("@example.com")
    }

    var effectiveVerificationStatus: VerificationStatus {
        isSeedTestAccount ? .verified : verificationStatus
    }

    var shortDescription: String {
        bio.count > 90 ? String(bio.prefix(90)) + "..." : bio
    }
    
    var zodiacSign: String {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.month, .day], from: birthDate)
        guard let month = components.month, let day = components.day else { return "" }
        switch (month, day) {
        case (1, 20...31), (2, 1...18): return "Wassermann"
        case (2, 19...29), (3, 1...20): return "Fische"
        case (3, 21...31), (4, 1...19): return "Widder"
        case (4, 20...30), (5, 1...20): return "Stier"
        case (5, 21...31), (6, 1...20): return "Zwillinge"
        case (6, 21...30), (7, 1...22): return "Krebs"
        case (7, 23...31), (8, 1...22): return "Löwe"
        case (8, 23...31), (9, 1...22): return "Jungfrau"
        case (9, 23...30), (10, 1...22): return "Waage"
        case (10, 23...31), (11, 1...21): return "Skorpion"
        case (11, 22...30), (12, 1...21): return "Schütze"
        case (12, 22...31), (1, 1...19): return "Steinbock"
        default: return ""
        }
    }
}
