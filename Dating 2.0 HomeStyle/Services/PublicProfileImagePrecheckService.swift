import Foundation
import Vision
import UIKit

struct PublicProfileImagePrecheckResult {
    let isApproved: Bool
    let summaries: [String]
}

final class PublicProfileImagePrecheckService {
    func analyze(_ imageDatas: [Data]) async -> PublicProfileImagePrecheckResult {
        guard !imageDatas.isEmpty else {
            return PublicProfileImagePrecheckResult(
                isApproved: false,
                summaries: ["Bitte genau 3 Profilbilder auswaehlen."]
            )
        }

        var summaries: [String] = []
        var hasBlockingIssue = false

        if imageDatas.count != 3 {
            hasBlockingIssue = true
            summaries.append("Es muessen genau 3 oeffentliche Profilbilder hochgeladen werden.")
        }

        for (index, data) in imageDatas.enumerated() {
            let position = index + 1

            guard let image = UIImage(data: data), let cgImage = image.cgImage else {
                hasBlockingIssue = true
                summaries.append("Bild \(position) konnte nicht gelesen werden.")
                continue
            }

            let humanObservations = detectHumans(in: cgImage)
            if humanObservations.isEmpty {
                hasBlockingIssue = true
                summaries.append("Bild \(position) enthaelt keine eindeutig erkennbare Person.")
                continue
            }

            if humanObservations.count > 1 {
                hasBlockingIssue = true
                summaries.append("Bild \(position) enthaelt mehr als eine Person. Erlaubt ist nur eine Person pro Bild.")
            }

            let classificationIdentifiers = classifyImage(in: cgImage)
            if containsPornographicSignal(in: classificationIdentifiers) {
                hasBlockingIssue = true
                summaries.append("Bild \(position) enthaelt moeglicherweise pornografische oder sexualisierte Inhalte und wurde blockiert.")
            }
        }

        if !hasBlockingIssue {
            summaries.append("Alle 3 Profilbilder wurden lokal geprueft: keine Pornografie-Hinweise und jeweils genau eine Person erkannt.")
        }

        return PublicProfileImagePrecheckResult(isApproved: !hasBlockingIssue, summaries: summaries)
    }

    private func detectHumans(in cgImage: CGImage) -> [VNHumanObservation] {
        let request = VNDetectHumanRectanglesRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage)

        do {
            try handler.perform([request])
        } catch {
            return []
        }

        return request.results ?? []
    }

    private func classifyImage(in cgImage: CGImage) -> [String] {
        let request = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage)

        do {
            try handler.perform([request])
        } catch {
            return []
        }

        return (request.results ?? [])
            .filter { $0.confidence >= 0.15 }
            .map { $0.identifier.lowercased() }
    }

    private func containsPornographicSignal(in identifiers: [String]) -> Bool {
        let blockedKeywords = [
            "porn",
            "porno",
            "nudity",
            "nude",
            "sexual",
            "erotic",
            "sex",
            "lingerie",
            "underwear",
            "bra",
            "brassiere",
            "panties",
            "thong",
            "bikini"
        ]

        return identifiers.contains { identifier in
            blockedKeywords.contains { identifier.contains($0) }
        }
    }
}