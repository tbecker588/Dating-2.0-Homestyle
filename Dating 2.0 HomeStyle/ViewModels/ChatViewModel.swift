import Foundation
import Combine

@MainActor
final class ChatViewModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var draftMessage = ""
    @Published var isLoading = false
    @Published var isSending = false
    @Published var errorMessage = ""

    private let contact: UserProfile
    private let chatService = PocketBaseChatService()
    private var pollingTask: Task<Void, Never>?

    init(contact: UserProfile) {
        self.contact = contact

        Task {
            await loadMessages()
        }
    }

    deinit {
        pollingTask?.cancel()
    }

    func loadMessages(showLoadingIndicator: Bool = true) async {
        if showLoadingIndicator {
            isLoading = true
        }
        defer {
            if showLoadingIndicator {
                isLoading = false
            }
        }

        do {
            messages = try await chatService.fetchMessages(with: contact)
            errorMessage = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func sendMessage() async {
        let trimmed = draftMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        isSending = true
        defer { isSending = false }

        do {
            let sentMessage = try await chatService.sendMessage(trimmed, to: contact)
            draftMessage = ""
            errorMessage = ""
            messages.append(sentMessage)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func startPolling() {
        guard pollingTask == nil else {
            return
        }

        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else {
                    return
                }

                await self.loadMessages(showLoadingIndicator: false)

                do {
                    try await Task.sleep(nanoseconds: 2_000_000_000)
                } catch {
                    return
                }
            }
        }
    }

    func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }
}
