import Foundation
import Combine
import UIKit

@MainActor
final class UnlockContactManager: ObservableObject {
    @Published private(set) var unlockedContacts: Set<UUID> = []

    private let storageKey = "unlocked_contact_ids"

    init() {
        loadUnlockedContacts()
    }

    func isUnlocked(contactID: UUID) -> Bool {
        unlockedContacts.contains(contactID)
    }

    func unlock(contactID: UUID) {
        unlockedContacts.insert(contactID)
        persistUnlockedContacts()
    }

    private func loadUnlockedContacts() {
        let ids = UserDefaults.standard.stringArray(forKey: storageKey) ?? []
        unlockedContacts = Set(ids.compactMap(UUID.init(uuidString:)))
    }

    private func persistUnlockedContacts() {
        let ids = unlockedContacts.map(\.uuidString)
        UserDefaults.standard.set(ids, forKey: storageKey)
    }
}

struct LocalProfileStorage {
    private let profileFileName = "user-profile.json"
    private let imageDirectoryName = "profile-images"

    func save(profile: UserProfile, imageDatas: [Data]) throws -> UserProfile {
        var updatedProfile = profile
        let imageDirectoryURL = try ensureImageDirectory()

        if !imageDatas.isEmpty {
            for fileName in profile.localPhotoFileNames {
                let oldURL = imageDirectoryURL.appendingPathComponent(fileName)
                try? FileManager.default.removeItem(at: oldURL)
            }

            var fileNames: [String] = []
            for (index, data) in imageDatas.enumerated() {
                let fileName = "profile-photo-\(updatedProfile.id.uuidString)-\(index).jpg"
                let fileURL = imageDirectoryURL.appendingPathComponent(fileName)
                try data.write(to: fileURL, options: .atomic)
                fileNames.append(fileName)
            }
            updatedProfile.localPhotoFileNames = fileNames
            updatedProfile.localPhotoCount = fileNames.count
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        let data = try encoder.encode(updatedProfile)
        try data.write(to: profileURL(), options: .atomic)
        return updatedProfile
    }

    func loadProfile() -> UserProfile? {
        guard let data = try? Data(contentsOf: profileURL()) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(UserProfile.self, from: data)
    }

    func loadFirstImage(for profile: UserProfile) -> UIImage? {
        guard let fileName = profile.localPhotoFileNames.first else { return nil }
        let imageURL = imagesDirectoryURL().appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: imageURL) else { return nil }
        return UIImage(data: data)
    }

    private func profileURL() -> URL {
        documentsDirectory().appendingPathComponent(profileFileName)
    }

    private func ensureImageDirectory() throws -> URL {
        let url = imagesDirectoryURL()
        if !FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    private func imagesDirectoryURL() -> URL {
        documentsDirectory().appendingPathComponent(imageDirectoryName, isDirectory: true)
    }

    private func documentsDirectory() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    }
}
