import Foundation

private struct PocketBaseChatMessageListResponse: Decodable {
    let items: [PocketBaseChatMessageRecord]
}

private struct PocketBaseChatMessageRecord: Decodable {
    let id: String
    let conversationKey: String?
    let senderProfileUUID: String
    let senderAuthUserId: String
    let receiverProfileUUID: String
    let receiverAuthUserId: String
    let text: String
    let created: String
}

enum ContactUnlockSignal {
    case requested(email: String?, phoneNumber: String?)
    case accepted(email: String?, phoneNumber: String?)
    case acceptedLegacy
    case declined
}

struct ContactUnlockEvent {
    let contactID: UUID
    let signal: ContactUnlockSignal
    let createdAt: Date
    let isSentByCurrentUser: Bool
}

enum PocketBaseChatError: LocalizedError {
    case missingSession
    case missingCurrentProfile
    case missingReceiverAuthUserID
    case invalidResponse
    case collectionMissing

    var errorDescription: String? {
        switch self {
        case .missingSession:
            return "Du bist fuer den Chat gerade nicht mit dem Server verbunden."
        case .missingCurrentProfile:
            return "Dein Profil ist fuer den Chat noch nicht sauber geladen."
        case .missingReceiverAuthUserID:
            return "Dieses Profil enthaelt noch keine Server-ID fuer sicheren Chat. Bitte aktualisiere Home oder Suche zuerst vom Server."
        case .invalidResponse:
            return "Der Chat-Server hat ungueltig geantwortet."
        case .collectionMissing:
            return "PocketBase ist fuer echten Chat noch nicht vorbereitet. Bitte lege zuerst die Collection chat_messages mit den dokumentierten Regeln an."
        }
    }
}

final class PocketBaseChatService {
    private enum SystemMessagePrefix {
        static let contactRequested = "[[CONTACT_REQUESTED]]"
        static let contactAccepted = "[[CONTACT_ACCEPTED]]"
        static let contactDeclined = "[[CONTACT_DECLINED]]"
    }

    private enum SessionKeys {
        static let authToken = "app.authToken"
        static let authenticatedUserID = "app.authenticatedUserID"
        static let currentUser = "app.currentUser"
    }

    private let baseURL: URL
    private let session: URLSession
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()
    private let iso8601Formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private let fallbackDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS'Z'"
        return formatter
    }()

    init(baseURL: URL = AppConfig.pocketBaseBaseURL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    func fetchMessages(with contact: UserProfile) async throws -> [ChatMessage] {
        let credentials = try currentSessionCredentials()
        let conversationKey = Self.conversationKey(first: credentials.currentProfile.id, second: contact.id)
        let resolvedContactAuthUserId = try await fetchAuthUserID(for: contact.id, authToken: credentials.authToken)
        let contactAuthUserId = resolvedContactAuthUserId ?? contact.authUserId
        let filter: String

        if let contactAuthUserId, !contactAuthUserId.isEmpty {
            filter = "conversationKey=\"\(conversationKey)\" || ((senderAuthUserId=\"\(credentials.authUserID)\" && receiverAuthUserId=\"\(contactAuthUserId)\") || (senderAuthUserId=\"\(contactAuthUserId)\" && receiverAuthUserId=\"\(credentials.authUserID)\"))"
        } else {
            filter = "conversationKey=\"\(conversationKey)\""
        }

        var components = URLComponents(url: baseURL.appending(path: "api/collections/chat_messages/records"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "filter", value: filter),
            URLQueryItem(name: "sort", value: "created"),
            URLQueryItem(name: "perPage", value: "200")
        ]

        guard let url = components?.url else {
            throw PocketBaseAuthError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(credentials.authToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        let listResponse = try decoder.decode(PocketBaseChatMessageListResponse.self, from: data)
        return listResponse.items.compactMap { record in
            guard !isSystemContactUnlockMessage(record.text) else {
                return nil
            }
            return chatMessage(from: record, currentAuthUserID: credentials.authUserID, fallbackContactID: contact.id)
        }
    }

    func fetchAllMessagesForCurrentUser() async throws -> [ChatMessage] {
        let credentials = try currentSessionCredentials()

        var components = URLComponents(url: baseURL.appending(path: "api/collections/chat_messages/records"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "filter", value: "senderAuthUserId=\"\(credentials.authUserID)\" || receiverAuthUserId=\"\(credentials.authUserID)\""),
            URLQueryItem(name: "sort", value: "created"),
            URLQueryItem(name: "perPage", value: "200")
        ]

        guard let url = components?.url else {
            throw PocketBaseAuthError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(credentials.authToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        let listResponse = try decoder.decode(PocketBaseChatMessageListResponse.self, from: data)
        return listResponse.items.compactMap { record in
            guard !isSystemContactUnlockMessage(record.text) else {
                return nil
            }

            let otherProfileUUIDString = record.senderAuthUserId == credentials.authUserID ? record.receiverProfileUUID : record.senderProfileUUID
            guard let otherProfileID = UUID(uuidString: otherProfileUUIDString) else {
                return nil
            }

            return chatMessage(from: record, currentAuthUserID: credentials.authUserID, fallbackContactID: otherProfileID)
        }
    }

    func fetchConversationPartnerAuthUserIDs() async throws -> Set<String> {
        let credentials = try currentSessionCredentials()

        var components = URLComponents(url: baseURL.appending(path: "api/collections/chat_messages/records"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "filter", value: "senderAuthUserId=\"\(credentials.authUserID)\" || receiverAuthUserId=\"\(credentials.authUserID)\""),
            URLQueryItem(name: "sort", value: "-created"),
            URLQueryItem(name: "perPage", value: "200")
        ]

        guard let url = components?.url else {
            throw PocketBaseAuthError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(credentials.authToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        let listResponse = try decoder.decode(PocketBaseChatMessageListResponse.self, from: data)
        return Set(listResponse.items.compactMap { record in
            guard !isSystemContactUnlockMessage(record.text) else {
                return nil
            }

            if record.senderAuthUserId == credentials.authUserID {
                return record.receiverAuthUserId
            }

            if record.receiverAuthUserId == credentials.authUserID {
                return record.senderAuthUserId
            }

            return nil
        })
    }

    func sendMessage(_ text: String, to contact: UserProfile) async throws -> ChatMessage {
        let credentials = try currentSessionCredentials()
        let receiverAuthUserId: String
        if let resolvedAuthUserId = try await fetchAuthUserID(for: contact.id, authToken: credentials.authToken) {
            receiverAuthUserId = resolvedAuthUserId
        } else if let contactAuthUserId = contact.authUserId, !contactAuthUserId.isEmpty {
            receiverAuthUserId = contactAuthUserId
        } else {
            throw PocketBaseChatError.missingReceiverAuthUserID
        }

        let conversationKey = Self.conversationKey(first: credentials.currentProfile.id, second: contact.id)
        let endpoint = baseURL.appending(path: "api/collections/chat_messages/records")

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(credentials.authToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode([
            "conversationKey": AnyEncodable(conversationKey),
            "senderProfileUUID": AnyEncodable(credentials.currentProfile.id.uuidString),
            "senderAuthUserId": AnyEncodable(credentials.authUserID),
            "receiverProfileUUID": AnyEncodable(contact.id.uuidString),
            "receiverAuthUserId": AnyEncodable(receiverAuthUserId),
            "text": AnyEncodable(text)
        ])

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        let record = try decoder.decode(PocketBaseChatMessageRecord.self, from: data)
        guard let message = chatMessage(from: record, currentAuthUserID: credentials.authUserID, fallbackContactID: contact.id) else {
            throw PocketBaseChatError.invalidResponse
        }
        return message
    }

    func sendContactUnlockSignal(_ signal: ContactUnlockSignal, to contact: UserProfile) async throws {
        let rawText: String

        switch signal {
        case .requested(let email, let phoneNumber):
            rawText = "\(SystemMessagePrefix.contactRequested)|\(email ?? "")|\(phoneNumber ?? "")"
        case .accepted(let email, let phoneNumber):
            rawText = "\(SystemMessagePrefix.contactAccepted)|\(email ?? "")|\(phoneNumber ?? "")"
        case .acceptedLegacy:
            rawText = SystemMessagePrefix.contactAccepted
        case .declined:
            rawText = SystemMessagePrefix.contactDeclined
        }

        _ = try await sendMessage(rawText, to: contact)
    }

    func fetchContactUnlockEvents() async throws -> [ContactUnlockEvent] {
        let credentials = try currentSessionCredentials()

        var components = URLComponents(url: baseURL.appending(path: "api/collections/chat_messages/records"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "filter", value: "senderAuthUserId=\"\(credentials.authUserID)\" || receiverAuthUserId=\"\(credentials.authUserID)\""),
            URLQueryItem(name: "sort", value: "created"),
            URLQueryItem(name: "perPage", value: "200")
        ]

        guard let url = components?.url else {
            throw PocketBaseAuthError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(credentials.authToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        let listResponse = try decoder.decode(PocketBaseChatMessageListResponse.self, from: data)
        return listResponse.items.compactMap { record in
            guard let signal = contactUnlockSignal(from: record.text) else {
                return nil
            }

            let otherProfileUUIDString = record.senderAuthUserId == credentials.authUserID ? record.receiverProfileUUID : record.senderProfileUUID
            guard let otherProfileID = UUID(uuidString: otherProfileUUIDString) else {
                return nil
            }

            return ContactUnlockEvent(
                contactID: otherProfileID,
                signal: signal,
                createdAt: parseTimestamp(record.created),
                isSentByCurrentUser: record.senderAuthUserId == credentials.authUserID
            )
        }
    }

    private func currentSessionCredentials() throws -> (authToken: String, authUserID: String, currentProfile: UserProfile) {
        let defaults = UserDefaults.standard
        let authToken = defaults.string(forKey: SessionKeys.authToken) ?? ""
        let authUserID = defaults.string(forKey: SessionKeys.authenticatedUserID) ?? ""

        guard !authToken.isEmpty, !authUserID.isEmpty else {
            throw PocketBaseChatError.missingSession
        }

        guard let data = defaults.data(forKey: SessionKeys.currentUser),
              let currentProfile = try? JSONDecoder().decode(UserProfile.self, from: data) else {
            throw PocketBaseChatError.missingCurrentProfile
        }

        return (authToken, authUserID, currentProfile)
    }

    private func fetchAuthUserID(for profileID: UUID, authToken: String) async throws -> String? {
        var components = URLComponents(url: baseURL.appending(path: "api/collections/Dating2_0_public/records"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "filter", value: "profileUUID=\"\(profileID.uuidString)\""),
            URLQueryItem(name: "perPage", value: "1")
        ]

        guard let url = components?.url else {
            throw PocketBaseAuthError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        let listResponse = try decoder.decode(PocketBaseProfileListResponse.self, from: data)
        return listResponse.items.first?.authUserId
    }

    private func chatMessage(from record: PocketBaseChatMessageRecord, currentAuthUserID: String, fallbackContactID: UUID) -> ChatMessage? {
        let timestamp = parseTimestamp(record.created)
        let sender: MessageSender = record.senderAuthUserId == currentAuthUserID ? .me : .other

        return ChatMessage(
            id: record.id,
            contactID: fallbackContactID,
            sender: sender,
            text: record.text,
            timestamp: timestamp
        )
    }

    private func isSystemContactUnlockMessage(_ text: String) -> Bool {
        contactUnlockSignal(from: text) != nil
    }

    private func parseTimestamp(_ rawValue: String) -> Date {
        if let date = iso8601Formatter.date(from: rawValue) {
            return date
        }

        if let date = fallbackDateFormatter.date(from: rawValue) {
            return date
        }

        return Date.distantPast
    }

    private func contactUnlockSignal(from text: String) -> ContactUnlockSignal? {
        if text.hasPrefix(SystemMessagePrefix.contactRequested + "|") {
            let components = text.components(separatedBy: "|")
            guard components.count >= 3 else {
                return nil
            }

            let email = components[1].isEmpty ? nil : components[1]
            let phoneNumber = components[2].isEmpty ? nil : components.dropFirst(2).joined(separator: "|")
            return .requested(email: email, phoneNumber: phoneNumber)
        }

        if text == SystemMessagePrefix.contactRequested {
            return .requested(email: nil, phoneNumber: nil)
        }

        if text.hasPrefix(SystemMessagePrefix.contactAccepted + "|") {
            let components = text.components(separatedBy: "|")
            guard components.count >= 3 else {
                return nil
            }

            let email = components[1].isEmpty ? nil : components[1]
            let phoneNumber = components[2].isEmpty ? nil : components.dropFirst(2).joined(separator: "|")
            return .accepted(email: email, phoneNumber: phoneNumber)
        }

        switch text {
        case SystemMessagePrefix.contactAccepted:
            return .acceptedLegacy
        case SystemMessagePrefix.contactDeclined:
            return .declined
        default:
            return nil
        }
    }

    private func validateResponse(data: Data, response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw PocketBaseChatError.invalidResponse
        }

        if http.statusCode == 404 {
            throw PocketBaseChatError.collectionMissing
        }

        guard (200 ..< 300).contains(http.statusCode) else {
            if let serverError = try? decoder.decode(PocketBaseErrorResponse.self, from: data) {
                let message = serverError.message.lowercased()
                if message.contains("collection") || message.contains("chat_messages") || message.contains("not found") {
                    throw PocketBaseChatError.collectionMissing
                }
                throw PocketBaseAuthError.server(message: serverError.message)
            }
            throw PocketBaseAuthError.server(message: "PocketBase-Fehler (HTTP \(http.statusCode)).")
        }
    }

    private static func conversationKey(first: UUID, second: UUID) -> String {
        [first.uuidString.lowercased(), second.uuidString.lowercased()].sorted().joined(separator: "__")
    }
}