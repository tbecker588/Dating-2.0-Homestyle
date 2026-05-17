import Foundation

enum VerificationStatus: String, Codable, CaseIterable {
    case unverified
    case pending
    case verified

    var title: String {
        switch self {
        case .unverified:
            return "Nicht verifiziert"
        case .pending:
            return "Verifizierung laeuft"
        case .verified:
            return "Verifiziert"
        }
    }
}
