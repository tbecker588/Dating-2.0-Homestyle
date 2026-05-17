import Foundation

struct ContactUnlock: Identifiable, Codable, Hashable {
    let id: UUID
    let contactID: UUID
    let unlockedAt: Date
    let priceInEuro: Decimal
}
