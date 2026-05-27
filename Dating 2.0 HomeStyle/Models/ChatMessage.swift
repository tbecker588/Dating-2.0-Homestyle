import Foundation

enum MessageSender: String, Codable {
    case me
    case other
}

struct ChatMessage: Identifiable, Codable, Hashable {
    let id: String
    let contactID: UUID
    let sender: MessageSender
    let text: String
    let timestamp: Date
}
