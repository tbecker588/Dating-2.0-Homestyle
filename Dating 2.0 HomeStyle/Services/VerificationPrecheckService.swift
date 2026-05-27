import CoreImage
import Foundation
import UIKit
import Vision

struct VerificationPrecheckResult {
    let isValid: Bool
    let summary: String
    let details: [String]
}

struct VerificationCaptureFeedback {
    let isValid: Bool
    let title: String
    let details: [String]
}

final class VerificationPrecheckService {
    enum DocumentSlot {
        case front
        case back
        case hologram
        case selfie
    }

    private let ciContext = CIContext()
    private let frontKeywords = [
        "PERSONALAUSWEIS", "IDENTITY", "REPUBLIC", "BUNDESREPUBLIK", "AUSWEIS",
        "GEBURT", "GEBURTSDATUM", "NATIONALITY", "STAATSANGEHOERIGKEIT"
    ]

    func analyze(profile: UserProfile, frontData: Data, backData: Data, hologramData: Data, selfieData: Data) -> VerificationPrecheckResult {
        var issues: [String] = []

        issues.append(contentsOf: analyzeFrontDocument(data: frontData))
        issues.append(contentsOf: analyzeBackDocument(data: backData))
        issues.append(contentsOf: analyzeHologramDocument(data: hologramData))
        issues.append(contentsOf: compareDocumentData(with: profile, frontData: frontData, backData: backData, hologramData: hologramData))
        issues.append(contentsOf: analyzeSelfie(data: selfieData))

        if issues.isEmpty {
            return VerificationPrecheckResult(
                isValid: true,
                summary: "Automatische Vorpruefung bestanden.",
                details: ["Ausweis-Vorderseite, Rueckseite, Hologramm-Foto und Selfie haben die automatische Vorpruefung bestanden."]
            )
        }

        return VerificationPrecheckResult(
            isValid: false,
            summary: "Automatische Vorpruefung fehlgeschlagen.",
            details: issues
        )
    }

    func analyzeCapture(profile: UserProfile, slot: DocumentSlot, data: Data) -> VerificationCaptureFeedback {
        let issues: [String]

        switch slot {
        case .front:
            issues = analyzeFrontDocument(data: data) + compareExpectedValues(in: data, profile: profile, fields: [.firstName, .lastName, .birthDate])
        case .back:
            issues = analyzeBackDocument(data: data) + compareExpectedValues(in: data, profile: profile, fields: [.birthDateMRZ])
        case .hologram:
            issues = analyzeHologramDocument(data: data)
        case .selfie:
            issues = analyzeSelfie(data: data)
        }

        if issues.isEmpty {
            return VerificationCaptureFeedback(
                isValid: true,
                title: successTitle(for: slot),
                details: successDetails(for: slot)
            )
        }

        return VerificationCaptureFeedback(
            isValid: false,
            title: failureTitle(for: slot),
            details: issues
        )
    }

    private func analyzeFrontDocument(data: Data) -> [String] {
        guard let cgImage = cgImage(from: data) else {
            return ["Die vorderseite konnte nicht gelesen werden."]
        }

        guard cgImage.width >= 900, cgImage.height >= 500 else {
            return ["Die vorderseite ist zu klein oder zu unscharf aufgenommen."]
        }

        let recognizedText = recognizeText(in: cgImage)
        let normalizedText = normalized(recognizedText)

        guard recognizedText.count >= 20 else {
            return ["Auf der vorderseite wurde nicht genug lesbarer Ausweistext erkannt."]
        }

        let containsKeyword = frontKeywords.contains { normalizedText.contains($0) }
        let containsDate = containsDateLikePattern(in: recognizedText)

        guard containsKeyword || containsDate else {
            return ["Die vorderseite wirkt nicht wie eine echte Ausweisvorderseite. Bitte fotografiere die echte Dokumentvorderseite formatfuellend und gut lesbar."]
        }

        return []
    }

    private func analyzeBackDocument(data: Data) -> [String] {
        guard let cgImage = cgImage(from: data) else {
            return ["Die rueckseite konnte nicht gelesen werden."]
        }

        guard cgImage.width >= 900, cgImage.height >= 500 else {
            return ["Die rueckseite ist zu klein oder zu unscharf aufgenommen."]
        }

        let recognizedText = recognizeText(in: cgImage)
        let normalizedText = normalized(recognizedText)

        guard recognizedText.count >= 20 else {
            return ["Auf der rueckseite wurde nicht genug lesbarer Ausweistext erkannt."]
        }

        let hasMrzMarker = normalizedText.contains("<<") || normalizedText.contains("IDD") || normalizedText.contains("IDD<")
        let hasDenseIdPattern = containsDenseIdPattern(in: normalizedText)

        guard hasMrzMarker || hasDenseIdPattern else {
            return ["Die rueckseite wirkt nicht wie eine echte Ausweisrueckseite. Bitte fotografiere die echte Dokumentrueckseite mit der maschinenlesbaren Zeile."]
        }

        return []
    }

    private func analyzeHologramDocument(data: Data) -> [String] {
        guard let cgImage = cgImage(from: data) else {
            return ["Das Hologramm-Foto konnte nicht gelesen werden."]
        }

        guard cgImage.width >= 900, cgImage.height >= 500 else {
            return ["Das Hologramm-Foto ist zu klein oder zu unscharf aufgenommen."]
        }

        let recognizedText = recognizeText(in: cgImage)
        let normalizedText = normalized(recognizedText)
        let containsKeyword = frontKeywords.contains { normalizedText.contains($0) }
        let containsDate = containsDateLikePattern(in: recognizedText)
        let hasEnoughText = recognizedText.count >= 20

        guard hasEnoughText && (containsKeyword || containsDate) else {
            return ["Das Hologramm-Foto wirkt nicht wie ein nah aufgenommenes Dokumentbild. Bitte fotografiere den Ausweis nochmals so, dass das Sicherheits-Hologramm sichtbar ist."]
        }

        return []
    }

    private func analyzeSelfie(data: Data) -> [String] {
        guard let cgImage = cgImage(from: data) else {
            return ["Das Selfie konnte nicht gelesen werden."]
        }

        guard cgImage.width >= 600, cgImage.height >= 600 else {
            return ["Das Selfie ist zu klein oder zu unscharf aufgenommen."]
        }

        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage)

        do {
            try handler.perform([request])
        } catch {
            return ["Im Selfie konnte kein Gesicht geprueft werden."]
        }

        let faces = request.results ?? []
        if faces.isEmpty {
            return ["Im Selfie wurde kein Gesicht erkannt."]
        }
        if faces.count > 1 {
            return ["Im Selfie wurden mehrere Gesichter erkannt. Bitte nur dich selbst fotografieren."]
        }

        guard let face = faces.first else {
            return ["Im Selfie wurde kein Gesicht erkannt."]
        }

        let faceArea = face.boundingBox.width * face.boundingBox.height
        guard faceArea >= 0.03 else {
            return ["Das Gesicht im Selfie ist zu klein oder zu weit entfernt. Bitte nimm dein Gesicht naeher und vollstaendig auf."]
        }

        guard let landmarks = face.landmarks,
              landmarks.leftEye != nil,
              landmarks.rightEye != nil else {
            return ["Im Selfie wurde kein vollstaendig erkennbares Gesicht gefunden. Bitte fotografiere dein Gesicht direkt von vorne."]
        }

        return []
    }

    private func compareDocumentData(with profile: UserProfile, frontData: Data, backData: Data, hologramData: Data) -> [String] {
        let combinedDocumentText = [frontData, backData, hologramData]
            .compactMap { cgImage(from: $0) }
            .map(recognizeText(in:))
            .joined(separator: " ")

        let normalizedDocumentText = normalizedForComparison(combinedDocumentText)
        guard !normalizedDocumentText.isEmpty else {
            return ["Die Ausweisdaten konnten nicht gelesen und daher nicht mit dem Profil abgeglichen werden."]
        }

        var issues: [String] = []

        let firstName = profile.firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        if firstName.isEmpty {
            issues.append("Der Vorname fehlt im Profil und konnte nicht mit dem Ausweis abgeglichen werden.")
        } else if !comparisonVariants(for: firstName).contains(where: normalizedDocumentText.contains) {
            issues.append("Der Vorname auf dem Ausweis passt nicht zum Profil.")
        }

        let lastName = resolvedLastName(for: profile)
        if lastName.isEmpty {
            issues.append("Der Nachname fehlt im Profil und konnte nicht mit dem Ausweis abgeglichen werden.")
        } else if !comparisonVariants(for: lastName).contains(where: normalizedDocumentText.contains) {
            issues.append("Der Nachname auf dem Ausweis passt nicht zum Profil.")
        }

        let birthDateVariants = birthDateComparisonVariants(for: profile.birthDate)
        if !birthDateVariants.contains(where: normalizedDocumentText.contains) {
            issues.append("Das Geburtsdatum auf dem Ausweis passt nicht zum Profil.")
        }

        let streetAndHouseNumber = profile.streetAndHouseNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let postalCode = profile.postalCode.trimmingCharacters(in: .whitespacesAndNewlines)
        let city = profile.city.trimmingCharacters(in: .whitespacesAndNewlines)

        let addressVariants = [streetAndHouseNumber, postalCode, city]
            .flatMap(comparisonVariants(for:))

        if addressVariants.isEmpty {
            issues.append("Die Adressdaten fehlen im Profil und konnten nicht mit dem Ausweis abgeglichen werden.")
        } else if !addressVariants.contains(where: normalizedDocumentText.contains) {
            issues.append("Die Adressdaten auf dem Ausweis konnten nicht robust genug mit dem Profil abgeglichen werden.")
        }

        return issues
    }

    private enum ComparedField {
        case firstName
        case lastName
        case birthDate
        case birthDateMRZ
        case birthPlace
        case streetAndHouseNumber
        case postalCode
        case city
    }

    private func compareExpectedValues(in data: Data, profile: UserProfile, fields: [ComparedField]) -> [String] {
        guard let cgImage = cgImage(from: data) else {
            return ["Das Bild konnte fuer den Datenabgleich nicht gelesen werden."]
        }

        let normalizedDocumentText = normalizedForComparison(recognizeText(in: cgImage))
        guard !normalizedDocumentText.isEmpty else {
            return ["Auf dem Bild wurde noch nicht genug lesbarer Text erkannt. Bitte naeher, ruhiger und scharf fotografieren."]
        }

        var issues: [String] = []

        for field in fields {
            switch field {
            case .firstName:
                let firstName = profile.firstName.trimmingCharacters(in: .whitespacesAndNewlines)
                if firstName.isEmpty {
                    issues.append("Der Vorname fehlt im Profil und kann deshalb nicht direkt gegengeprueft werden.")
                } else if !comparisonVariants(for: firstName).contains(where: normalizedDocumentText.contains) {
                    issues.append("Der Vorname wurde auf diesem Bild nicht passend erkannt.")
                }
            case .lastName:
                let lastName = resolvedLastName(for: profile)
                if lastName.isEmpty {
                    issues.append("Der Nachname fehlt im Profil und kann deshalb nicht direkt gegengeprueft werden.")
                } else if !comparisonVariants(for: lastName).contains(where: normalizedDocumentText.contains) {
                    issues.append("Der Nachname wurde auf diesem Bild nicht passend erkannt.")
                }
            case .birthDate:
                let birthDateVariants = birthDateComparisonVariants(for: profile.birthDate)
                if !birthDateVariants.contains(where: normalizedDocumentText.contains) {
                    issues.append("Das Geburtsdatum wurde auf diesem Bild nicht passend erkannt.")
                }
            case .birthDateMRZ:
                let birthDateVariants = birthDateMRZVariants(for: profile.birthDate)
                if !birthDateVariants.contains(where: normalizedDocumentText.contains) {
                    issues.append("Das Geburtsdatum wurde in der MRZ auf diesem Bild nicht passend erkannt. Erwartet wird das 6-stellige Format YYMMDD.")
                }
            case .birthPlace:
                let birthPlace = profile.birthPlace.trimmingCharacters(in: .whitespacesAndNewlines)
                if birthPlace.isEmpty {
                    issues.append("Der Geburtsort fehlt im Profil und kann deshalb nicht direkt gegengeprueft werden.")
                } else if !comparisonVariants(for: birthPlace).contains(where: normalizedDocumentText.contains) {
                    issues.append("Der Geburtsort wurde auf diesem Bild nicht passend erkannt.")
                }
            case .streetAndHouseNumber:
                let streetAndHouseNumber = profile.streetAndHouseNumber.trimmingCharacters(in: .whitespacesAndNewlines)
                if streetAndHouseNumber.isEmpty {
                    issues.append("Die Strasse und Hausnummer fehlen im Profil und koennen deshalb nicht direkt gegengeprueft werden.")
                } else if !comparisonVariants(for: streetAndHouseNumber).contains(where: normalizedDocumentText.contains) {
                    issues.append("Die Strasse und Hausnummer wurden auf diesem Bild nicht passend erkannt.")
                }
            case .postalCode:
                let postalCode = profile.postalCode.trimmingCharacters(in: .whitespacesAndNewlines)
                if postalCode.isEmpty {
                    issues.append("Die Postleitzahl fehlt im Profil und kann deshalb nicht direkt gegengeprueft werden.")
                } else if !comparisonVariants(for: postalCode).contains(where: normalizedDocumentText.contains) {
                    issues.append("Die Postleitzahl wurde auf diesem Bild nicht passend erkannt.")
                }
            case .city:
                let city = profile.city.trimmingCharacters(in: .whitespacesAndNewlines)
                if city.isEmpty {
                    issues.append("Der Wohnort fehlt im Profil und kann deshalb nicht direkt gegengeprueft werden.")
                } else if !comparisonVariants(for: city).contains(where: normalizedDocumentText.contains) {
                    issues.append("Der Wohnort wurde auf diesem Bild nicht passend erkannt.")
                }
            }
        }

        return issues
    }

    private func successTitle(for slot: DocumentSlot) -> String {
        switch slot {
        case .front:
            return "Vorderseite sofort erkannt"
        case .back:
            return "Rueckseite sofort erkannt"
        case .hologram:
            return "Hologramm-Foto wirkt plausibel"
        case .selfie:
            return "Selfie sofort erkannt"
        }
    }

    private func successDetails(for slot: DocumentSlot) -> [String] {
        switch slot {
        case .front:
            return ["Die Vorderseite ist lesbar und die sichtbaren Personendaten passen bereits plausibel."]
        case .back:
            return ["Die Rueckseite ist lesbar und die sichtbaren Daten wirken plausibel aufgenommen."]
        case .hologram:
            return ["Das Hologramm-Foto wirkt nah genug und als echtes Dokumentdetail aufgenommen."]
        case .selfie:
            return ["Das Gesicht wurde sofort erkannt und das Selfie ist fuer die Verifizierung verwendbar."]
        }
    }

    private func failureTitle(for slot: DocumentSlot) -> String {
        switch slot {
        case .front:
            return "Vorderseite bitte neu fotografieren"
        case .back:
            return "Rueckseite bitte neu fotografieren"
        case .hologram:
            return "Hologramm-Foto bitte neu aufnehmen"
        case .selfie:
            return "Selfie bitte neu aufnehmen"
        }
    }

    private func recognizeText(in cgImage: CGImage) -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["de-DE", "en-US"]

        let handler = VNImageRequestHandler(cgImage: cgImage)

        do {
            try handler.perform([request])
        } catch {
            return ""
        }

        return (request.results ?? [])
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: " ")
    }

    private func normalized(_ text: String) -> String {
        text.uppercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\n", with: "")
    }

    private func normalizedForComparison(_ text: String) -> String {
        text
            .uppercased()
            .replacingOccurrences(of: "Ä", with: "AE")
            .replacingOccurrences(of: "Ö", with: "OE")
            .replacingOccurrences(of: "Ü", with: "UE")
            .replacingOccurrences(of: "ß", with: "SS")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "de_DE"))
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .joined()
    }

    private func comparisonVariants(for rawValue: String) -> [String] {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return []
        }

        let normalized = normalizedForComparison(trimmed)
        let simplified = normalized
            .replacingOccurrences(of: "AE", with: "A")
            .replacingOccurrences(of: "OE", with: "O")
            .replacingOccurrences(of: "UE", with: "U")

        return Array(Set([normalized, simplified])).filter { !$0.isEmpty }
    }

    private func birthDateComparisonVariants(for date: Date) -> [String] {
        let calendar = Calendar(identifier: .gregorian)
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = components.year, let month = components.month, let day = components.day else {
            return []
        }

        let fullYear = String(format: "%04d", year)
        let shortYear = String(fullYear.suffix(2))
        let monthString = String(format: "%02d", month)
        let dayString = String(format: "%02d", day)

        return Array(Set([
            "\(dayString)\(monthString)\(fullYear)",
            "\(fullYear)\(monthString)\(dayString)",
            "\(dayString)\(monthString)\(shortYear)",
            "\(shortYear)\(monthString)\(dayString)"
        ]))
    }

    private func birthDateMRZVariants(for date: Date) -> [String] {
        let calendar = Calendar(identifier: .gregorian)
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = components.year, let month = components.month, let day = components.day else {
            return []
        }

        let shortYear = String(format: "%02d", year % 100)
        let monthString = String(format: "%02d", month)
        let dayString = String(format: "%02d", day)

        return ["\(shortYear)\(monthString)\(dayString)"]
    }

    private func resolvedLastName(for profile: UserProfile) -> String {
        let trimmedLastName = profile.lastName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedLastName.isEmpty {
            return trimmedLastName
        }

        let trimmedName = profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let components = trimmedName.split(separator: " ").map(String.init)
        if components.count > 1, let lastComponent = components.last {
            return lastComponent
        }

        return trimmedName
    }

    private func containsDateLikePattern(in text: String) -> Bool {
        let patterns = [
            #"\b\d{2}[./-]\d{2}[./-]\d{2,4}\b"#,
            #"\b\d{4}[./-]\d{2}[./-]\d{2}\b"#
        ]

        return patterns.contains { pattern in
            text.range(of: pattern, options: .regularExpression) != nil
        }
    }

    private func containsDenseIdPattern(in normalizedText: String) -> Bool {
        normalizedText.range(of: #"[A-Z0-9<]{18,}"#, options: .regularExpression) != nil
    }

    private func cgImage(from data: Data) -> CGImage? {
        if let uiImage = UIImage(data: data), let cgImage = uiImage.cgImage {
            return cgImage
        }

        guard let ciImage = CIImage(data: data) else {
            return nil
        }

        return ciContext.createCGImage(ciImage, from: ciImage.extent)
    }
}