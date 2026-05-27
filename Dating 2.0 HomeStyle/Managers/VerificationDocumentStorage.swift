import Foundation

struct VerificationDocumentBundle {
    var frontData: Data?
    var backData: Data?
    var hologramData: Data?
    var selfieData: Data?
}

struct VerificationDocumentStorage {
    private let directoryName = "verification-documents"

    func saveDocuments(frontData: Data, backData: Data, hologramData: Data, selfieData: Data, profileID: UUID) throws {
        let directory = try ensureDirectory()

        try frontData.write(to: fileURL(in: directory, profileID: profileID, suffix: "front"), options: .atomic)
        try backData.write(to: fileURL(in: directory, profileID: profileID, suffix: "back"), options: .atomic)
        try hologramData.write(to: fileURL(in: directory, profileID: profileID, suffix: "hologram"), options: .atomic)
        try selfieData.write(to: fileURL(in: directory, profileID: profileID, suffix: "selfie"), options: .atomic)
    }

    func loadDocuments(profileID: UUID) -> VerificationDocumentBundle {
        let directory = directoryURL()

        return VerificationDocumentBundle(
            frontData: try? Data(contentsOf: fileURL(in: directory, profileID: profileID, suffix: "front")),
            backData: try? Data(contentsOf: fileURL(in: directory, profileID: profileID, suffix: "back")),
            hologramData: try? Data(contentsOf: fileURL(in: directory, profileID: profileID, suffix: "hologram")),
            selfieData: try? Data(contentsOf: fileURL(in: directory, profileID: profileID, suffix: "selfie"))
        )
    }

    func deleteDocuments(profileID: UUID) {
        let directory = directoryURL()
        let suffixes = ["front", "back", "hologram", "selfie"]

        for suffix in suffixes {
            let url = fileURL(in: directory, profileID: profileID, suffix: suffix)
            if FileManager.default.fileExists(atPath: url.path) {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    func deleteAllDocuments() {
        let directory = directoryURL()
        if FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.removeItem(at: directory)
        }
    }

    private func ensureDirectory() throws -> URL {
        let url = directoryURL()
        if !FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    private func fileURL(in directory: URL, profileID: UUID, suffix: String) -> URL {
        directory.appendingPathComponent("verification-\(profileID.uuidString)-\(suffix).img")
    }

    private func directoryURL() -> URL {
        let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return documentsDirectory.appendingPathComponent(directoryName, isDirectory: true)
    }
}