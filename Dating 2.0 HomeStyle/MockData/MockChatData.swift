import Foundation

enum MockChatData {
    static func messages(for contactID: UUID) -> [ChatMessage] {
        [
            ChatMessage(
                id: UUID(),
                contactID: contactID,
                sender: .other,
                text: "Hey, schoen dich hier zu sehen!",
                timestamp: Date().addingTimeInterval(-7_200)
            ),
            ChatMessage(
                id: UUID(),
                contactID: contactID,
                sender: .me,
                text: "Danke, freut mich auch. Wie war dein Wochenende?",
                timestamp: Date().addingTimeInterval(-6_700)
            ),
            ChatMessage(
                id: UUID(),
                contactID: contactID,
                sender: .other,
                text: "Sehr gut, ich war am Meer. Und bei dir?",
                timestamp: Date().addingTimeInterval(-6_200)
            )
        ]
    }
}
