import Foundation

enum AppConfig {
    static let pocketBaseBaseURL = URL(string: "https://dating-api.tobede.com")!
}

struct PocketBaseUserRecord: Decodable {
    let id: String
    let email: String
    let verified: Bool?
}

struct PocketBaseAuthResponse: Decodable {
    let record: PocketBaseUserRecord
    let token: String
}

struct PocketBaseErrorResponse: Decodable {
    let message: String
    let data: PocketBaseErrorFields?
}

struct PocketBaseErrorFields: Decodable {
    let email: PocketBaseFieldError?
}

struct PocketBaseFieldError: Decodable {
    let code: String?
    let message: String?
}

enum PocketBaseAuthError: LocalizedError {
    case invalidEndpoint
    case invalidResponse
    case server(message: String)

    var errorDescription: String? {
        switch self {
        case .invalidEndpoint:
            return "PocketBase-Endpunkt ist ungueltig."
        case .invalidResponse:
            return "PocketBase hat unerwartet geantwortet."
        case .server(let message):
            return message
        }
    }
}

final class PocketBaseAuthService {
    private let baseURL: URL
    private let session: URLSession

    init(baseURL: URL = AppConfig.pocketBaseBaseURL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    func login(email: String, password: String) async throws -> PocketBaseAuthResponse {
        let endpoint = baseURL.appending(path: "api/collections/users/auth-with-password")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode([
            "identity": email,
            "password": password
        ])

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)
        return try JSONDecoder().decode(PocketBaseAuthResponse.self, from: data)
    }

    func registerAndLogin(email: String, password: String) async throws -> PocketBaseAuthResponse {
        let endpoint = baseURL.appending(path: "api/collections/users/records")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode([
            "email": AnyEncodable(email),
            "password": AnyEncodable(password),
            "passwordConfirm": AnyEncodable(password),
            "emailVisibility": AnyEncodable(false)
        ] as [String: AnyEncodable])

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)

        try? await requestVerification(email: email)

        return try await login(email: email, password: password)
    }

    func requestVerification(email: String) async throws {
        let endpoint = baseURL.appending(path: "api/collections/users/request-verification")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode([
            "email": email
        ])

        let (data, response) = try await session.data(for: request)
        try validateResponse(data: data, response: response)
    }

    private func validateResponse(data: Data, response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw PocketBaseAuthError.invalidResponse
        }

        guard (200 ..< 300).contains(http.statusCode) else {
            if let serverError = try? JSONDecoder().decode(PocketBaseErrorResponse.self, from: data),
               !serverError.message.isEmpty {
                throw PocketBaseAuthError.server(
                    message: userFacingMessage(
                        for: serverError.message,
                        statusCode: http.statusCode,
                        emailFieldCode: serverError.data?.email?.code,
                        emailFieldMessage: serverError.data?.email?.message
                    )
                )
            }
            throw PocketBaseAuthError.server(message: "PocketBase-Fehler (HTTP \(http.statusCode)).")
        }
    }

    private func userFacingMessage(for serverMessage: String, statusCode: Int, emailFieldCode: String?, emailFieldMessage: String?) -> String {
        if statusCode == 403,
           serverMessage.localizedCaseInsensitiveContains("Only superusers can perform this action") {
            return "Registrierung ist auf dem PocketBase-Server noch gesperrt. In der Collection users muss die Erstellung fuer normale Benutzer erlaubt sein."
        }

        if emailFieldCode == "validation_not_unique" {
            return "Diese E-Mail ist bereits registriert. Bitte melde Dich an oder nutze Passwort vergessen."
        }

        if let emailFieldMessage, !emailFieldMessage.isEmpty,
           emailFieldMessage.localizedCaseInsensitiveContains("unique") {
            return "Diese E-Mail ist bereits registriert. Bitte melde Dich an oder nutze Passwort vergessen."
        }

        return serverMessage
    }
}

struct AnyEncodable: Encodable {
    private let encodeBlock: (Encoder) throws -> Void

    init<T: Encodable>(_ value: T) {
        encodeBlock = value.encode
    }

    func encode(to encoder: Encoder) throws {
        try encodeBlock(encoder)
    }
}
