import Foundation
import UIKit
import CoreLocation

struct FlexibleStringList: Decodable {
    let values: [String]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if let values = try? container.decode([String].self) {
            self.values = values
            return
        }

        if let value = try? container.decode(String.self) {
            self.values = value
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            return
        }

        self.values = []
    }
}

struct PocketBaseProfileListResponse: Decodable {
    let items: [PocketBaseDatingProfileRecord]
}

struct PocketBaseDatingProfileRecord: Decodable {
    let id: String
    let authUserId: String
    let accountStatus: String?
    let profileUUID: String?
    let name: String?
    let firstName: String?
    let lastName: String?
    let privateEmail: String?
    let privatePhoneNumber: String?
    let age: Int?
    let city: String?
    let heightCm: Int?
    let weightKg: Int?
    let hasChildren: Bool?
    let privateBirthDate: String?
    let privateBirthPlace: String?
    let privatePostalCode: String?
    let privateStreetAndHouseNumber: String?
    let gender: String?
    let seekingGender: String?
    let searchingFor: String?
    let bio: String?
    let interests: FlexibleStringList?
    let hobbies: FlexibleStringList?
    let personalityTraits: FlexibleStringList?
    let occupation: String?
    let publicProfileImage: FlexibleStringList?
    let profileImage: FlexibleStringList?
    let avatarImage: FlexibleStringList?
    let photoSystemName: String?
    let localPhotoCount: Int?
    let hasConfirmedNoAIImages: Bool?
    let verificationStatus: String?
    let distanceKm: Int?
    let locationLatitude: Double?
    let locationLongitude: Double?
    let privatePreferredContact: String?
    let tokenBalance: Int?
    let chatUnlockedProfileUUIDs: [String]?
    let unlockedContactProfileUUIDs: [String]?
    let pendingOutgoingContactProfileUUIDs: [String]?
    let pendingIncomingContactProfileUUIDs: [String]?
}

struct UnlockSessionState: Equatable {
    var unlockedContacts: Set<UUID>
    var chatUnlockedContacts: Set<UUID>
    var pendingOutgoingContacts: Set<UUID>
    var pendingIncomingContacts: Set<UUID>
    var tokenBalance: Int
}

enum PocketBaseProfileError: LocalizedError {
    case missingUserID
    case invalidResponse
    case unsupportedData
    case missingProfileRecord
    case insufficientTokens
    case requestAlreadyPending
    case requestNotPending
    case missingVerificationSchemaFields([String])
    case invalidUploadData
    case uploadNotConfirmed
    case uploadMissingFields([String])

    var errorDescription: String? {
        switch self {
        case .missingUserID:
            return "PocketBase-Benutzer-ID fehlt."
        case .invalidResponse:
            return "PocketBase-Profilantwort ist ungueltig."
        case .unsupportedData:
            return "PocketBase-Profil enthaelt ungueltige Daten."
        case .missingProfileRecord:
            return "Fuer diesen Benutzer wurde kein Profilrecord gefunden."
        case .insufficientTokens:
            return "Nicht genug Token fuer diese Kontaktanfrage vorhanden."
        case .requestAlreadyPending:
            return "Diese Kontaktanfrage ist bereits offen."
        case .requestNotPending:
            return "Diese Kontaktanfrage ist nicht mehr offen."
        case .missingVerificationSchemaFields(let fields):
            return "In Dating2_0 fehlen folgende Verifizierungsfelder im PocketBase-Schema: \(fields.joined(separator: ", "))."
        case .invalidUploadData:
            return "Die Verifizierungsbilder konnten nicht fuer den Upload vorbereitet werden."
        case .uploadNotConfirmed:
            return "Der Server hat den Verifizierungsupload nicht bestaetigt."
        case .uploadMissingFields(let fields):
            return "Der Server hat folgende Verifizierungsfelder nicht gespeichert: \(fields.joined(separator: ", "))."
        }
    }
}

final class PocketBaseProfileService {
    private let privateProfileCollectionName = "Dating2_0"
    private let publicProfileCollectionName = "Dating2_0_public"
    private let baseURL: URL
    private let session: URLSession
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    init(baseURL: URL = AppConfig.pocketBaseBaseURL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    func fetchProfile(authToken: String, authUserID: String, email: String? = nil) async throws -> UserProfile? {
        guard !authUserID.isEmpty else {
            throw PocketBaseProfileError.missingUserID
        }

        guard var record = try await fetchRecord(authToken: authToken, authUserID: authUserID, email: email) else {
            return nil
        }

        if record.profileUUID?.isEmpty != false || (record.privateEmail ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let repairedRecord = try await repairOwnRecordIdentityIfNeeded(record: record, authToken: authToken, email: email) {
            record = repairedRecord
        }

        return try userProfile(from: record)
    }

    func ensureOwnRecordIdentity(authToken: String, authUserID: String, email: String? = nil) async throws {
        guard !authUserID.isEmpty else {
            throw PocketBaseProfileError.missingUserID
        }

        guard let record = try await fetchRecord(authToken: authToken, authUserID: authUserID, email: email) else {
            return
        }

        _ = try await repairOwnRecordIdentityIfNeeded(record: record, authToken: authToken, email: email)
    }

    func fetchPublicProfiles(currentAuthUserID: String? = nil, authToken: String? = nil) async throws -> [UserProfile] {
        var components = URLComponents(url: recordsEndpoint(for: publicProfileCollectionName), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "perPage", value: "200"),
            URLQueryItem(name: "sort", value: "-updated")
        ]

        guard let url = components?.url else {
            throw PocketBaseAuthError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        if let authToken, !authToken.isEmpty {
            request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        let listResponse = try decoder.decode(PocketBaseProfileListResponse.self, from: data)
        return listResponse.items
            .filter { record in
                guard let currentAuthUserID, !currentAuthUserID.isEmpty else { return true }
                return record.authUserId != currentAuthUserID
            }
            .map { publicUserProfileAllowingIncompleteData(from: $0, collectionName: publicProfileCollectionName) }
    }

    func fetchPublicProfiles(profileIDs: Set<UUID>, currentAuthUserID: String? = nil, authToken: String? = nil) async throws -> [UserProfile] {
        guard !profileIDs.isEmpty else {
            return []
        }

        let filter = profileIDs
            .map { "profileUUID=\"\($0.uuidString)\"" }
            .joined(separator: " || ")

        var components = URLComponents(url: recordsEndpoint(for: publicProfileCollectionName), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "filter", value: filter),
            URLQueryItem(name: "perPage", value: String(max(profileIDs.count, 1))),
            URLQueryItem(name: "sort", value: "-updated")
        ]

        guard let url = components?.url else {
            throw PocketBaseAuthError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        if let authToken, !authToken.isEmpty {
            request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        let listResponse = try decoder.decode(PocketBaseProfileListResponse.self, from: data)
        return listResponse.items
            .filter { record in
                guard let currentAuthUserID, !currentAuthUserID.isEmpty else { return true }
                return record.authUserId != currentAuthUserID
            }
            .map { publicUserProfileAllowingIncompleteData(from: $0, collectionName: publicProfileCollectionName) }
    }

    func upsertProfile(profile: UserProfile, authToken: String, authUserID: String) async throws {
        guard !authUserID.isEmpty else {
            throw PocketBaseProfileError.missingUserID
        }

        let existingRecord = try await fetchRecord(authToken: authToken, authUserID: authUserID)
        let endpoint: URL
        let method: String

        if let existingRecord {
            endpoint = recordsEndpoint(for: privateProfileCollectionName).appending(path: existingRecord.id)
            method = "PATCH"
        } else {
            endpoint = recordsEndpoint(for: privateProfileCollectionName)
            method = "POST"
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(recordPayload(for: profile, authUserID: authUserID))

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        try await syncPublicProfile(profile: profile, authToken: authToken, authUserID: authUserID)
    }

    func uploadPublicProfileImage(_ imageData: Data, authToken: String, authUserID: String) async throws {
        try await uploadPublicProfileImages([imageData], authToken: authToken, authUserID: authUserID)
    }

    func uploadPublicProfileImages(_ imageDatas: [Data], authToken: String, authUserID: String) async throws {
        guard !authUserID.isEmpty else {
            throw PocketBaseProfileError.missingUserID
        }

        guard let existingRecord = try await fetchRecord(authToken: authToken, authUserID: authUserID) else {
            throw PocketBaseProfileError.missingProfileRecord
        }

        let fieldNames = ["publicProfileImage", "profileImage", "avatarImage"]
        let normalizedImages = try imageDatas
            .prefix(fieldNames.count)
            .enumerated()
            .map { _, imageData in
                guard let normalizedData = normalizedImageData(from: imageData, maxDimension: 1800, compressionQuality: 0.82) else {
                    throw PocketBaseProfileError.invalidUploadData
                }

                return normalizedData
            }

        guard !normalizedImages.isEmpty else {
            throw PocketBaseProfileError.invalidUploadData
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        let endpoint = recordsEndpoint(for: privateProfileCollectionName).appending(path: existingRecord.id)

        var request = URLRequest(url: endpoint)
        request.httpMethod = "PATCH"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        appendField(named: "localPhotoCount", value: String(normalizedImages.count), boundary: boundary, to: &body)

        for (index, data) in normalizedImages.enumerated() {
            appendFile(named: fieldNames[index], fileName: "public-profile-\(index + 1).jpg", mimeType: "image/jpeg", data: data, boundary: boundary, to: &body)
        }

        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        let jsonObject = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        let missingFields = fieldNames
            .prefix(normalizedImages.count)
            .filter { !hasUploadedFileValue(jsonObject?[$0]) }

        guard missingFields.isEmpty else {
            throw PocketBaseProfileError.uploadMissingFields(missingFields)
        }

        try await syncPublicProfileImages(
            normalizedImages,
            authToken: authToken,
            authUserID: authUserID,
            fieldNames: Array(fieldNames.prefix(normalizedImages.count))
        )
    }

    func fetchUnlockSession(authToken: String, authUserID: String) async throws -> UnlockSessionState? {
        guard let record = try await fetchRecord(authToken: authToken, authUserID: authUserID) else {
            return nil
        }

        return unlockSessionState(from: record)
    }

    func updateUnlockSession(_ state: UnlockSessionState, authToken: String, authUserID: String) async throws {
        guard !authUserID.isEmpty else {
            throw PocketBaseProfileError.missingUserID
        }

        guard let existingRecord = try await fetchRecord(authToken: authToken, authUserID: authUserID) else {
            throw PocketBaseProfileError.invalidResponse
        }

        let endpoint = recordsEndpoint(for: privateProfileCollectionName).appending(path: existingRecord.id)

        var request = URLRequest(url: endpoint)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(unlockSessionPayload(for: state))

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)
    }

    func updateCurrentLocation(latitude: Double, longitude: Double, authToken: String, authUserID: String) async throws {
        guard !authUserID.isEmpty else {
            throw PocketBaseProfileError.missingUserID
        }

        guard let existingRecord = try await fetchRecord(authToken: authToken, authUserID: authUserID) else {
            throw PocketBaseProfileError.missingProfileRecord
        }

        let endpoint = baseURL.appending(path: "api/collections/Dating2_0/records/\(existingRecord.id)")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode([
            "locationLatitude": AnyEncodable(latitude),
            "locationLongitude": AnyEncodable(longitude)
        ])

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        if var profile = try await fetchProfile(authToken: authToken, authUserID: authUserID) {
            profile.locationLatitude = latitude
            profile.locationLongitude = longitude
            try await syncPublicProfile(profile: profile, authToken: authToken, authUserID: authUserID)
        }
    }

    func requestContactUnlock(targetProfileID: UUID, authToken: String, authUserID: String) async throws -> UnlockSessionState {
        guard let currentRecord = try await fetchRecord(authToken: authToken, authUserID: authUserID) else {
            throw PocketBaseProfileError.missingProfileRecord
        }

        var currentState = unlockSessionState(from: currentRecord) ?? emptyUnlockSessionState(from: currentRecord)

        if currentState.unlockedContacts.contains(targetProfileID) {
            return currentState
        }
        if currentState.pendingOutgoingContacts.contains(targetProfileID) {
            throw PocketBaseProfileError.requestAlreadyPending
        }
        guard currentState.tokenBalance > 0 else {
            throw PocketBaseProfileError.insufficientTokens
        }

        currentState.tokenBalance -= 1
        currentState.pendingOutgoingContacts.insert(targetProfileID)

        try await patchUnlockSession(currentState, recordID: currentRecord.id, authToken: authToken)
        return currentState
    }

    func acceptContactUnlock(targetProfileID: UUID, authToken: String, authUserID: String) async throws -> UnlockSessionState {
        guard let currentRecord = try await fetchRecord(authToken: authToken, authUserID: authUserID) else {
            throw PocketBaseProfileError.missingProfileRecord
        }

        var currentState = unlockSessionState(from: currentRecord) ?? emptyUnlockSessionState(from: currentRecord)

        guard currentState.pendingIncomingContacts.contains(targetProfileID) else {
            throw PocketBaseProfileError.requestNotPending
        }
        guard currentState.tokenBalance > 0 else {
            throw PocketBaseProfileError.insufficientTokens
        }

        currentState.pendingIncomingContacts.remove(targetProfileID)
        currentState.unlockedContacts.insert(targetProfileID)
        currentState.chatUnlockedContacts.insert(targetProfileID)
        currentState.tokenBalance -= 1

        try await patchUnlockSession(currentState, recordID: currentRecord.id, authToken: authToken)
        return currentState
    }

    func declineContactUnlock(targetProfileID: UUID, authToken: String, authUserID: String) async throws -> UnlockSessionState {
        guard let currentRecord = try await fetchRecord(authToken: authToken, authUserID: authUserID) else {
            throw PocketBaseProfileError.missingProfileRecord
        }

        var currentState = unlockSessionState(from: currentRecord) ?? emptyUnlockSessionState(from: currentRecord)

        guard currentState.pendingIncomingContacts.contains(targetProfileID) else {
            throw PocketBaseProfileError.requestNotPending
        }

        currentState.pendingIncomingContacts.remove(targetProfileID)

        try await patchUnlockSession(currentState, recordID: currentRecord.id, authToken: authToken)
        return currentState
    }

    func submitVerificationDocuments(frontData: Data, backData: Data, hologramData: Data, selfieData: Data, precheckResult: VerificationPrecheckResult, authToken: String, authUserID: String) async throws {
        guard !authUserID.isEmpty else {
            throw PocketBaseProfileError.missingUserID
        }

        guard let existingRecord = try await fetchRecord(authToken: authToken, authUserID: authUserID) else {
            throw PocketBaseProfileError.missingProfileRecord
        }

        let existingRecordData = try await fetchRecordData(recordID: existingRecord.id, authToken: authToken)
        let missingSchemaFields = missingVerificationSchemaFields(in: existingRecordData)
        if !missingSchemaFields.isEmpty {
            throw PocketBaseProfileError.missingVerificationSchemaFields(missingSchemaFields)
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        let endpoint = baseURL.appending(path: "api/collections/Dating2_0/records/\(existingRecord.id)")

        var request = URLRequest(url: endpoint)
        request.httpMethod = "PATCH"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let payload = try verificationMultipartPayload(
            boundary: boundary,
            frontData: frontData,
            backData: backData,
            hologramData: hologramData,
            selfieData: selfieData,
            precheckResult: precheckResult
        )
        request.httpBody = payload

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        var missingFields = missingVerificationFields(in: data)
        if missingFields == ["verificationHologramImage"] {
            let hologramUploadConfirmed = try await retrySingleVerificationFileUpload(
                recordID: existingRecord.id,
                authToken: authToken,
                fieldName: "verificationHologramImage",
                fileName: "verification-hologram.jpg",
                data: hologramData,
                maxDimension: 1400,
                compressionQuality: 0.68
            )

            if hologramUploadConfirmed {
                missingFields = []
            }
        }

        if !missingFields.isEmpty {
            throw PocketBaseProfileError.uploadMissingFields(missingFields)
        }
    }

    private func fetchRecord(authToken: String, authUserID: String, email: String? = nil) async throws -> PocketBaseDatingProfileRecord? {
        guard !authUserID.isEmpty else {
            throw PocketBaseProfileError.missingUserID
        }

        if let directMatch = try await fetchRecord(authToken: authToken, filter: "authUserId=\"\(authUserID)\"", perPage: 1).first {
            return directMatch
        }

        let normalizedEmail = email?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        guard !normalizedEmail.isEmpty else {
            return nil
        }

        let emailMatches = try await fetchRecord(authToken: authToken, filter: "privateEmail=\"\(normalizedEmail)\"", perPage: 2)
        guard emailMatches.count == 1, let matchedRecord = emailMatches.first else {
            return nil
        }

        if matchedRecord.authUserId != authUserID {
            try await relinkRecord(recordID: matchedRecord.id, authToken: authToken, authUserID: authUserID)
            return try await fetchRecord(authToken: authToken, filter: "id=\"\(matchedRecord.id)\"", perPage: 1).first
        }

        return matchedRecord
    }

    private func fetchRecord(authToken: String, filter: String, perPage: Int, collectionName: String? = nil) async throws -> [PocketBaseDatingProfileRecord] {
        guard !filter.isEmpty else {
            return []
        }

        var components = URLComponents(url: recordsEndpoint(for: collectionName ?? privateProfileCollectionName), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "filter", value: filter),
            URLQueryItem(name: "perPage", value: String(perPage))
        ]

        guard let url = components?.url else {
            throw PocketBaseAuthError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        let listResponse = try decoder.decode(PocketBaseProfileListResponse.self, from: data)
        return listResponse.items
    }

    private func fetchRecord(authToken: String, profileUUID: UUID) async throws -> PocketBaseDatingProfileRecord? {
        try await fetchRecord(authToken: authToken, filter: "profileUUID=\"\(profileUUID.uuidString)\"", perPage: 1).first
    }

    private func patchUnlockSession(_ state: UnlockSessionState, recordID: String, authToken: String) async throws {
        let endpoint = recordsEndpoint(for: privateProfileCollectionName).appending(path: recordID)

        var request = URLRequest(url: endpoint)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(unlockSessionPayload(for: state))

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)
    }

    private func repairOwnRecordIdentityIfNeeded(record: PocketBaseDatingProfileRecord, authToken: String, email: String?) async throws -> PocketBaseDatingProfileRecord? {
        let needsProfileUUID = record.profileUUID?.isEmpty != false
        let normalizedEmail = email?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        let needsEmail = (record.privateEmail ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !normalizedEmail.isEmpty

        guard needsProfileUUID || needsEmail else {
            return record
        }

        var payload: [String: AnyEncodable] = [:]
        if needsProfileUUID {
            payload["profileUUID"] = AnyEncodable(UUID().uuidString)
        }
        if needsEmail {
            payload["privateEmail"] = AnyEncodable(normalizedEmail)
        }

        let endpoint = recordsEndpoint(for: privateProfileCollectionName).appending(path: record.id)
        var request = URLRequest(url: endpoint)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(payload)

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)
        return try decoder.decode(PocketBaseDatingProfileRecord.self, from: data)
    }

    private func relinkRecord(recordID: String, authToken: String, authUserID: String) async throws {
        let endpoint = recordsEndpoint(for: privateProfileCollectionName).appending(path: recordID)

        var request = URLRequest(url: endpoint)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode([
            "authUserId": AnyEncodable(authUserID)
        ])

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)
    }

    private func fetchRecordData(recordID: String, authToken: String) async throws -> Data {
        let endpoint = recordsEndpoint(for: privateProfileCollectionName).appending(path: recordID)

        var request = URLRequest(url: endpoint)
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)
        return data
    }

    private func verificationMultipartPayload(boundary: String, frontData: Data, backData: Data, hologramData: Data, selfieData: Data, precheckResult: VerificationPrecheckResult) throws -> Data {
          guard let normalizedFront = normalizedImageData(from: frontData, maxDimension: 1800, compressionQuality: 0.8),
              let normalizedBack = normalizedImageData(from: backData, maxDimension: 1800, compressionQuality: 0.8),
              let normalizedHologram = normalizedImageData(from: hologramData, maxDimension: 1600, compressionQuality: 0.72),
              let normalizedSelfie = normalizedImageData(from: selfieData, maxDimension: 1800, compressionQuality: 0.8) else {
            throw PocketBaseProfileError.invalidUploadData
        }

        let submittedAt = ISO8601DateFormatter().string(from: Date())
        let detailText = precheckResult.details.joined(separator: "\n")
        var body = Data()

        appendField(named: "verificationStatus", value: VerificationStatus.verified.rawValue, boundary: boundary, to: &body)
        appendField(named: "verificationSubmittedAt", value: submittedAt, boundary: boundary, to: &body)
        appendField(named: "verificationPrecheckSummary", value: precheckResult.summary, boundary: boundary, to: &body)
        appendField(named: "verificationPrecheckDetails", value: detailText, boundary: boundary, to: &body)
        appendFile(named: "verificationFrontImage", fileName: "verification-front.jpg", mimeType: "image/jpeg", data: normalizedFront, boundary: boundary, to: &body)
        appendFile(named: "verificationBackImage", fileName: "verification-back.jpg", mimeType: "image/jpeg", data: normalizedBack, boundary: boundary, to: &body)
        appendFile(named: "verificationHologramImage", fileName: "verification-hologram.jpg", mimeType: "image/jpeg", data: normalizedHologram, boundary: boundary, to: &body)
        appendFile(named: "verificationSelfieImage", fileName: "verification-selfie.jpg", mimeType: "image/jpeg", data: normalizedSelfie, boundary: boundary, to: &body)
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        return body
    }

    private func appendField(named name: String, value: String, boundary: String, to body: inout Data) {
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
        body.append("\(value)\r\n".data(using: .utf8)!)
    }

    private func appendFile(named name: String, fileName: String, mimeType: String, data: Data, boundary: String, to body: inout Data) {
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"\(name)\"; filename=\"\(fileName)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(data)
        body.append("\r\n".data(using: .utf8)!)
    }

    private func normalizedImageData(from data: Data, maxDimension: CGFloat, compressionQuality: CGFloat) -> Data? {
        guard let image = UIImage(data: data) else {
            return nil
        }

        let longestSide = max(image.size.width, image.size.height)
        let scale = min(1, maxDimension / max(longestSide, 1))
        let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let resizedImage = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }

        return resizedImage.jpegData(compressionQuality: compressionQuality)
    }

    private func retrySingleVerificationFileUpload(recordID: String, authToken: String, fieldName: String, fileName: String, data: Data, maxDimension: CGFloat, compressionQuality: CGFloat) async throws -> Bool {
        guard let normalizedData = normalizedImageData(from: data, maxDimension: maxDimension, compressionQuality: compressionQuality) else {
            throw PocketBaseProfileError.invalidUploadData
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        let endpoint = baseURL.appending(path: "api/collections/Dating2_0/records/\(recordID)")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "PATCH"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        appendFile(named: fieldName, fileName: fileName, mimeType: "image/jpeg", data: normalizedData, boundary: boundary, to: &body)
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)
        return hasUploadedFileValue((try? JSONSerialization.jsonObject(with: data) as? [String: Any])?[fieldName])
    }

    private func missingVerificationFields(in data: Data) -> [String] {
        guard let jsonObject = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [
                "verificationSubmittedAt",
                "verificationPrecheckSummary",
                "verificationPrecheckDetails",
                "verificationFrontImage",
                "verificationBackImage",
                "verificationHologramImage",
                "verificationSelfieImage"
            ]
        }

        let submittedAt = jsonObject["verificationSubmittedAt"] as? String
        let summary = jsonObject["verificationPrecheckSummary"] as? String
        let details = jsonObject["verificationPrecheckDetails"] as? String

        let frontPresent = hasUploadedFileValue(jsonObject["verificationFrontImage"])
        let backPresent = hasUploadedFileValue(jsonObject["verificationBackImage"])
        let hologramPresent = hasUploadedFileValue(jsonObject["verificationHologramImage"])
        let selfiePresent = hasUploadedFileValue(jsonObject["verificationSelfieImage"])

        var missingFields: [String] = []
        if submittedAt?.isEmpty ?? true { missingFields.append("verificationSubmittedAt") }
        if summary?.isEmpty ?? true { missingFields.append("verificationPrecheckSummary") }
        if details?.isEmpty ?? true { missingFields.append("verificationPrecheckDetails") }
        if !frontPresent { missingFields.append("verificationFrontImage") }
        if !backPresent { missingFields.append("verificationBackImage") }
        if !hologramPresent { missingFields.append("verificationHologramImage") }
        if !selfiePresent { missingFields.append("verificationSelfieImage") }

        return missingFields
    }

    private func missingVerificationSchemaFields(in data: Data) -> [String] {
        let requiredFields = [
            "verificationStatus",
            "verificationFrontImage",
            "verificationBackImage",
            "verificationHologramImage",
            "verificationSelfieImage",
            "verificationSubmittedAt",
            "verificationPrecheckSummary",
            "verificationPrecheckDetails"
        ]

        guard let jsonObject = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return requiredFields
        }

        return requiredFields.filter { jsonObject[$0] == nil }
    }

    private func hasUploadedFileValue(_ value: Any?) -> Bool {
        if let stringValue = value as? String {
            return !stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        if let values = value as? [String] {
            return values.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }

        return false
    }

    private func recordPayload(for profile: UserProfile, authUserID: String) -> [String: AnyEncodable] {
        let isoDate = ISO8601DateFormatter().string(from: profile.birthDate)
        var payload: [String: AnyEncodable] = [
            "authUserId": AnyEncodable(authUserID),
            "accountStatus": AnyEncodable("active"),
            "profileUUID": AnyEncodable(profile.id.uuidString),
            "name": AnyEncodable(profile.name),
            "firstName": AnyEncodable(profile.firstName),
            "lastName": AnyEncodable(profile.lastName),
            "privateEmail": AnyEncodable(profile.email),
            "privatePhoneNumber": AnyEncodable(profile.phoneNumber),
            "age": AnyEncodable(profile.age),
            "city": AnyEncodable(profile.city),
            "heightCm": AnyEncodable(profile.heightCm),
            "weightKg": AnyEncodable(profile.weightKg),
            "privateBirthDate": AnyEncodable(isoDate),
            "privateBirthPlace": AnyEncodable(profile.birthPlace),
            "privatePostalCode": AnyEncodable(profile.postalCode),
            "privateStreetAndHouseNumber": AnyEncodable(profile.streetAndHouseNumber),
            "gender": AnyEncodable(profile.gender.rawValue),
            "seekingGender": AnyEncodable(profile.seekingGender.rawValue),
            "searchingFor": AnyEncodable(profile.searchingFor),
            "bio": AnyEncodable(profile.bio),
            "interests": AnyEncodable(profile.interests),
            "hobbies": AnyEncodable(profile.hobbies.map(\.rawValue)),
            "personalityTraits": AnyEncodable(profile.personalityTraits.map(\.rawValue)),
            "occupation": AnyEncodable(profile.occupation),
            "photoSystemName": AnyEncodable(profile.photoSystemName),
            "localPhotoCount": AnyEncodable(profile.localPhotoCount),
            "hasConfirmedNoAIImages": AnyEncodable(profile.hasConfirmedNoAIImages),
            "verificationStatus": AnyEncodable(profile.verificationStatus.rawValue),
            "distanceKm": AnyEncodable(profile.distanceKm),
            "locationLatitude": AnyEncodable(profile.locationLatitude),
            "locationLongitude": AnyEncodable(profile.locationLongitude),
            "privatePreferredContact": AnyEncodable(profile.preferredContact.rawValue)
        ]

        if let hasChildren = profile.hasChildren {
            payload["hasChildren"] = AnyEncodable(hasChildren)
        }

        return payload
    }

    private func unlockSessionPayload(for state: UnlockSessionState) -> [String: AnyEncodable] {
        [
            "tokenBalance": AnyEncodable(state.tokenBalance),
            "chatUnlockedProfileUUIDs": AnyEncodable(state.chatUnlockedContacts.map(\.uuidString).sorted()),
            "unlockedContactProfileUUIDs": AnyEncodable(state.unlockedContacts.map(\.uuidString).sorted()),
            "pendingOutgoingContactProfileUUIDs": AnyEncodable(state.pendingOutgoingContacts.map(\.uuidString).sorted()),
            "pendingIncomingContactProfileUUIDs": AnyEncodable(state.pendingIncomingContacts.map(\.uuidString).sorted())
        ]
    }

    private func publicRecordPayload(for profile: UserProfile, authUserID: String) -> [String: AnyEncodable] {
        var payload: [String: AnyEncodable] = [
            "authUserId": AnyEncodable(authUserID),
            "accountStatus": AnyEncodable("active"),
            "profileUUID": AnyEncodable(profile.id.uuidString),
            "name": AnyEncodable(profile.name),
            "firstName": AnyEncodable(profile.firstName),
            "age": AnyEncodable(profile.age),
            "city": AnyEncodable(profile.city),
            "heightCm": AnyEncodable(profile.heightCm),
            "weightKg": AnyEncodable(profile.weightKg),
            "gender": AnyEncodable(profile.gender.rawValue),
            "seekingGender": AnyEncodable(profile.seekingGender.rawValue),
            "searchingFor": AnyEncodable(profile.searchingFor),
            "bio": AnyEncodable(profile.bio),
            "interests": AnyEncodable(profile.interests),
            "hobbies": AnyEncodable(profile.hobbies.map(\.rawValue)),
            "personalityTraits": AnyEncodable(profile.personalityTraits.map(\.rawValue)),
            "occupation": AnyEncodable(profile.occupation),
            "photoSystemName": AnyEncodable(profile.photoSystemName),
            "localPhotoCount": AnyEncodable(profile.localPhotoCount),
            "hasConfirmedNoAIImages": AnyEncodable(profile.hasConfirmedNoAIImages),
            "verificationStatus": AnyEncodable(profile.verificationStatus.rawValue),
            "distanceKm": AnyEncodable(profile.distanceKm),
            "locationLatitude": AnyEncodable(profile.locationLatitude),
            "locationLongitude": AnyEncodable(profile.locationLongitude)
        ]

        if let hasChildren = profile.hasChildren {
            payload["hasChildren"] = AnyEncodable(hasChildren)
        }

        return payload
    }

    private func recordsEndpoint(for collectionName: String) -> URL {
        baseURL.appending(path: "api/collections/\(collectionName)/records")
    }

    private func fetchPublicRecord(authToken: String, authUserID: String) async throws -> PocketBaseDatingProfileRecord? {
        try await fetchRecord(
            authToken: authToken,
            filter: "authUserId=\"\(authUserID)\"",
            perPage: 1,
            collectionName: publicProfileCollectionName
        ).first
    }

    private func syncPublicProfile(profile: UserProfile, authToken: String, authUserID: String) async throws {
        let endpoint: URL
        let method: String

        if let existingRecord = try await fetchPublicRecord(authToken: authToken, authUserID: authUserID) {
            endpoint = recordsEndpoint(for: publicProfileCollectionName).appending(path: existingRecord.id)
            method = "PATCH"
        } else {
            endpoint = recordsEndpoint(for: publicProfileCollectionName)
            method = "POST"
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(publicRecordPayload(for: profile, authUserID: authUserID))

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)
    }

    private func syncPublicProfileImages(_ imageDatas: [Data], authToken: String, authUserID: String, fieldNames: [String]) async throws {
        guard let publicRecord = try await fetchPublicRecord(authToken: authToken, authUserID: authUserID) else {
            return
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        let endpoint = recordsEndpoint(for: publicProfileCollectionName).appending(path: publicRecord.id)

        var request = URLRequest(url: endpoint)
        request.httpMethod = "PATCH"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        appendField(named: "localPhotoCount", value: String(imageDatas.count), boundary: boundary, to: &body)

        for (index, data) in imageDatas.enumerated() {
            appendFile(named: fieldNames[index], fileName: "public-profile-\(index + 1).jpg", mimeType: "image/jpeg", data: data, boundary: boundary, to: &body)
        }

        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)
    }

    private func profileImageURLs(from record: PocketBaseDatingProfileRecord, collectionName: String = "Dating2_0") -> [String] {
        [record.publicProfileImage?.values ?? [],
         record.profileImage?.values ?? [],
         record.avatarImage?.values ?? []]
            .flatMap { $0 }
            .filter { !$0.isEmpty }
            .map {
                baseURL
                    .appending(path: "api/files/\(collectionName)/\(record.id)/\($0)")
                    .absoluteString
            }
    }

    private func profileImageURL(from record: PocketBaseDatingProfileRecord, collectionName: String = "Dating2_0") -> String {
        profileImageURLs(from: record, collectionName: collectionName).first ?? ""
    }

    private func userProfile(from record: PocketBaseDatingProfileRecord) throws -> UserProfile {
        let uuid = UUID(uuidString: record.profileUUID ?? "") ?? UUID()
        let birthDate: Date

        if let privateBirthDate = record.privateBirthDate,
           let parsedDate = ISO8601DateFormatter().date(from: privateBirthDate) {
            birthDate = parsedDate
        } else {
            birthDate = Date()
        }

        guard let genderRaw = record.gender,
              let gender = Gender(rawValue: genderRaw),
              let seekingGenderRaw = record.seekingGender,
              let seekingGender = Gender(rawValue: seekingGenderRaw) else {
            throw PocketBaseProfileError.unsupportedData
        }

        let normalizedEmail = record.privateEmail?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let isSeedTestAccount = normalizedEmail?.hasPrefix("seed.") == true && normalizedEmail?.hasSuffix("@example.com") == true
        let rawVerificationStatus = VerificationStatus(rawValue: record.verificationStatus ?? "") ?? .verified
        let normalizedVerificationStatus: VerificationStatus

        switch rawVerificationStatus {
        case .pending:
            normalizedVerificationStatus = .verified
        case .unverified, .verified:
            normalizedVerificationStatus = rawVerificationStatus
        }

        var profile = UserProfile(
            id: uuid,
            authUserId: record.authUserId,
            preferredContact: UserProfile.ContactMethod(rawValue: record.privatePreferredContact ?? "") ?? .none,
            name: record.name ?? "",
            firstName: record.firstName ?? "",
            lastName: record.lastName ?? "",
            email: record.privateEmail ?? "",
            phoneNumber: record.privatePhoneNumber ?? "",
            age: record.age ?? 18,
            city: record.city ?? "",
            heightCm: record.heightCm ?? 170,
            weightKg: record.weightKg ?? 70,
            hasChildren: record.hasChildren,
            birthDate: birthDate,
            birthPlace: record.privateBirthPlace ?? "",
            postalCode: record.privatePostalCode ?? "",
            streetAndHouseNumber: record.privateStreetAndHouseNumber ?? "",
            gender: gender,
            seekingGender: seekingGender,
            searchingFor: record.searchingFor ?? "",
            bio: record.bio ?? "",
            interests: record.interests?.values ?? [],
            hobbies: (record.hobbies?.values ?? []).compactMap(HobbyOption.init(rawValue:)),
            personalityTraits: (record.personalityTraits?.values ?? []).compactMap(PersonalityTrait.init(rawValue:)),
            occupation: record.occupation ?? "",
            photoSystemName: record.photoSystemName ?? "person.crop.square.fill",
            localPhotoCount: record.localPhotoCount ?? 0,
            localPhotoFileNames: [],
            remoteImageURL: profileImageURL(from: record),
            remoteImageURLs: profileImageURLs(from: record),
            locationLatitude: record.locationLatitude,
            locationLongitude: record.locationLongitude,
            hasConfirmedNoAIImages: record.hasConfirmedNoAIImages ?? false,
            idDataEditableByAdminOnly: true,
            accountStatus: AccountStatus(rawValue: record.accountStatus ?? "") ?? .active,
            verificationStatus: isSeedTestAccount ? .verified : normalizedVerificationStatus,
            distanceKm: record.distanceKm ?? 0
        )
        profile.preferredContact = UserProfile.ContactMethod(rawValue: record.privatePreferredContact ?? "") ?? .none
        return profile
    }

    private func publicUserProfile(from record: PocketBaseDatingProfileRecord, collectionName: String) throws -> UserProfile {
        var profile = try userProfile(from: record)
        profile.verificationStatus = .verified
        profile.lastName = ""
        profile.email = ""
        profile.phoneNumber = ""
        profile.birthPlace = ""
        profile.postalCode = ""
        profile.streetAndHouseNumber = ""
        profile.preferredContact = .none
        profile.remoteImageURL = profileImageURL(from: record, collectionName: collectionName)
        profile.remoteImageURLs = profileImageURLs(from: record, collectionName: collectionName)
        return profile
    }

    private func publicUserProfileAllowingIncompleteData(from record: PocketBaseDatingProfileRecord, collectionName: String) -> UserProfile {
        if let profile = try? publicUserProfile(from: record, collectionName: collectionName) {
            return profile
        }

        let uuid = UUID(uuidString: record.profileUUID ?? "") ?? UUID()
        let normalizedEmail = record.privateEmail?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        let isSeedTestAccount = normalizedEmail.hasPrefix("seed.") && normalizedEmail.hasSuffix("@example.com")
        let verificationStatus = VerificationStatus(rawValue: record.verificationStatus ?? "") ?? .verified

        return UserProfile(
            id: uuid,
            authUserId: record.authUserId,
            preferredContact: .none,
            name: fallbackDisplayName(for: record),
            firstName: record.firstName ?? "",
            lastName: "",
            email: "",
            phoneNumber: "",
            age: record.age ?? 18,
            city: record.city ?? "",
            heightCm: record.heightCm ?? 170,
            weightKg: record.weightKg ?? 70,
            hasChildren: record.hasChildren,
            birthDate: Date(),
            birthPlace: "",
            postalCode: "",
            streetAndHouseNumber: "",
            gender: Gender(rawValue: record.gender ?? "") ?? .diverse,
            seekingGender: Gender(rawValue: record.seekingGender ?? "") ?? .diverse,
            searchingFor: record.searchingFor ?? "",
            bio: record.bio ?? "",
            interests: record.interests?.values ?? [],
            hobbies: (record.hobbies?.values ?? []).compactMap(HobbyOption.init(rawValue:)),
            personalityTraits: (record.personalityTraits?.values ?? []).compactMap(PersonalityTrait.init(rawValue:)),
            occupation: record.occupation ?? "",
            photoSystemName: record.photoSystemName ?? "person.crop.square.fill",
            localPhotoCount: record.localPhotoCount ?? 0,
            localPhotoFileNames: [],
            remoteImageURL: profileImageURL(from: record, collectionName: collectionName),
            remoteImageURLs: profileImageURLs(from: record, collectionName: collectionName),
            locationLatitude: record.locationLatitude,
            locationLongitude: record.locationLongitude,
            hasConfirmedNoAIImages: record.hasConfirmedNoAIImages ?? false,
            idDataEditableByAdminOnly: true,
            accountStatus: AccountStatus(rawValue: record.accountStatus ?? "") ?? .active,
            verificationStatus: isSeedTestAccount ? .verified : verificationStatus,
            distanceKm: record.distanceKm ?? 0
        )
    }

    private func fallbackDisplayName(for record: PocketBaseDatingProfileRecord) -> String {
        let candidates = [record.name, record.firstName, record.lastName]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        return candidates.first ?? "Kontaktanfrage"
    }

    private func unlockSessionState(from record: PocketBaseDatingProfileRecord) -> UnlockSessionState? {
        let hasSessionData = record.tokenBalance != nil
            || record.chatUnlockedProfileUUIDs != nil
            || record.unlockedContactProfileUUIDs != nil
            || record.pendingOutgoingContactProfileUUIDs != nil
            || record.pendingIncomingContactProfileUUIDs != nil

        guard hasSessionData else {
            return nil
        }

        return UnlockSessionState(
            unlockedContacts: Set((record.unlockedContactProfileUUIDs ?? []).compactMap(UUID.init(uuidString:))),
            chatUnlockedContacts: Set((record.chatUnlockedProfileUUIDs ?? []).compactMap(UUID.init(uuidString:))),
            pendingOutgoingContacts: Set((record.pendingOutgoingContactProfileUUIDs ?? []).compactMap(UUID.init(uuidString:))),
            pendingIncomingContacts: Set((record.pendingIncomingContactProfileUUIDs ?? []).compactMap(UUID.init(uuidString:))),
            tokenBalance: record.tokenBalance ?? 0
        )
    }

    private func emptyUnlockSessionState(from record: PocketBaseDatingProfileRecord) -> UnlockSessionState {
        UnlockSessionState(
            unlockedContacts: [],
            chatUnlockedContacts: [],
            pendingOutgoingContacts: [],
            pendingIncomingContacts: [],
            tokenBalance: record.tokenBalance ?? 0
        )
    }

    private func validateResponse(data: Data, response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw PocketBaseProfileError.invalidResponse
        }

        guard (200 ..< 300).contains(http.statusCode) else {
            if let serverError = try? decoder.decode(PocketBaseErrorResponse.self, from: data),
               !serverError.message.isEmpty {
                throw PocketBaseAuthError.server(message: serverError.message)
            }
            throw PocketBaseAuthError.server(message: "PocketBase-Fehler (HTTP \(http.statusCode)).")
        }
    }
}