import Foundation
import Combine

@MainActor
final class ChatViewModel: ObservableObject {
    @Published var messages: [ChatMessage]
    @Published var draftMessage = ""

    private let contactID: UUID

    init(contactID: UUID) {
        self.contactID = contactID
        self.messages = MockChatData.messages(for: contactID)
    }

    func sendMessage() {
        let trimmed = draftMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        messages.append(
            ChatMessage(
                id: UUID(),
                contactID: contactID,
                sender: .me,
                text: trimmed,
                timestamp: Date()
            )
        )
        draftMessage = ""
    }
}
