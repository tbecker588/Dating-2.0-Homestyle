import SwiftUI

struct ChatView: View {
    @StateObject private var viewModel: ChatViewModel
    let profile: UserProfile

    init(profile: UserProfile) {
        self.profile = profile
        _viewModel = StateObject(wrappedValue: ChatViewModel(contactID: profile.id))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Kontaktmöglichkeit anzeigen, falls vorhanden
            if profile.preferredContact != .none {
                HStack {
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .foregroundColor(.teal)
                    Text("Kontaktmöglichkeit: ")
                        .font(.subheadline)
                    Text(profile.preferredContact.title)
                        .font(.subheadline.bold())
                    Spacer()
                    if profile.preferredContact == .email {
                        Text(profile.email)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    } else if profile.preferredContact == .phone {
                        Text(profile.phoneNumber)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(10)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(viewModel.messages) { message in
                            HStack {
                                if message.sender == .me { Spacer() }

                                Text(message.text)
                                    .padding(.vertical, 10)
                                    .padding(.horizontal, 12)
                                    .foregroundStyle(message.sender == .me ? .white : .primary)
                                    .background(
                                        message.sender == .me ? Color.teal : Color(.secondarySystemBackground),
                                        in: RoundedRectangle(cornerRadius: 14)
                                    )
                                    .frame(maxWidth: 280, alignment: message.sender == .me ? .trailing : .leading)

                                if message.sender == .other { Spacer() }
                            }
                            .id(message.id)
                        }
                    }
                    .padding(16)
                }
                .onChange(of: viewModel.messages.count) {
                    if let lastID = viewModel.messages.last?.id {
                        withAnimation {
                            proxy.scrollTo(lastID, anchor: .bottom)
                        }
                    }
                }
            }

            Divider()

            HStack(spacing: 10) {
                TextField("Nachricht schreiben", text: $viewModel.draftMessage)
                    .padding(12)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))

                Button("Senden") {
                    viewModel.sendMessage()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(12)
            .background(Color(.systemBackground))
        }
        .navigationTitle(profile.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        ChatView(profile: MockProfiles.singles[0])
    }
}
