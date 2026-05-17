import SwiftUI

struct UnlockedChatsView: View {
    @EnvironmentObject private var unlockManager: UnlockContactManager

    let profiles: [UserProfile]

    private var unlockedProfiles: [UserProfile] {
        profiles.filter { unlockManager.isUnlocked(contactID: $0.id) }
    }

    var body: some View {
        List {
            if unlockedProfiles.isEmpty {
                ContentUnavailableView(
                    "Noch keine Freischaltungen",
                    systemImage: "lock.open.trianglebadge.exclamationmark",
                    description: Text("Schalte ein Profil frei, um dauerhaft schreiben zu koennen.")
                )
                .listRowBackground(Color.clear)
            } else {
                ForEach(unlockedProfiles) { profile in
                    NavigationLink {
                        ChatView(profile: profile)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: profile.photoSystemName)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 44, height: 44)
                                .padding(6)
                                .foregroundStyle(.white)
                                .background(Color.teal, in: RoundedRectangle(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(profile.name)
                                    .font(.headline)
                                Text("Freigeschaltet")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Meine Chats")
    }
}

#Preview {
    NavigationStack {
        UnlockedChatsView(profiles: MockProfiles.singles)
            .environmentObject(UnlockContactManager())
    }
}
