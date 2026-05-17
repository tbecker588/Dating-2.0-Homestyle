import SwiftUI
import UIKit

struct ProfileDetailView: View {
    @EnvironmentObject private var unlockManager: UnlockContactManager

    let profile: UserProfile
    @State private var localImage: UIImage?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Group {
                    if let localImage {
                        Image(uiImage: localImage)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Image(systemName: profile.photoSystemName)
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(.white)
                            .padding(30)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 220)
                .background(
                    LinearGradient(
                        colors: [.teal, .mint],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 24)
                )
                .clipShape(RoundedRectangle(cornerRadius: 24))

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(profile.name), \(profile.age)")
                        .font(.title2.weight(.bold))
                    Text(profile.city)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    verificationBadge
                }

                profileFacts

                VStack(alignment: .leading, spacing: 8) {
                    Text("Profiltext")
                        .font(.headline)
                    Text(profile.bio)
                        .font(.body)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Interessen")
                        .font(.headline)
                    FlowTags(tags: profile.interests)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Charaktereigenschaften")
                        .font(.headline)
                    FlowTags(tags: profile.personalityTraits.map(\.title))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Hobbies")
                        .font(.headline)
                    FlowTags(tags: profile.hobbies.map(\.title))
                }

                if unlockManager.isUnlocked(contactID: profile.id) {
                    NavigationLink {
                        ChatView(profile: profile)
                    } label: {
                        Text("Chat oeffnen")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                } else {
                    Button {
                        unlockManager.unlock(contactID: profile.id)
                    } label: {
                        Text("Kontakt fuer 0,49 EUR dauerhaft freischalten")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                    .controlSize(.large)

                    Text("Einmalige Zahlung, danach dauerhaftes Schreiben mit diesem Profil.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
        }
        .navigationTitle("Profil")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color(.systemGroupedBackground))
        .onAppear {
            localImage = LocalProfileStorage().loadFirstImage(for: profile)
        }
    }

    private var verificationBadge: some View {
        HStack(spacing: 8) {
            Image(systemName: profile.verificationStatus == .verified ? "checkmark.seal.fill" : "clock.fill")
            Text(profile.verificationStatus.title)
                .font(.subheadline.weight(.medium))
        }
        .foregroundStyle(profile.verificationStatus == .verified ? .green : .orange)
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
        .background(Color(.secondarySystemBackground), in: Capsule())
    }

    private var profileFacts: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Groesse: \(profile.heightCm) cm", systemImage: "ruler")
            Label("Sternzeichen: \(profile.zodiacSign)", systemImage: "sparkles")
            Label("Bindungsstil: \(profile.attachmentStyle.title)", systemImage: "link")
            Label("Beruf: \(profile.occupation)", systemImage: "briefcase")
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct FlowTags: View {
    let tags: [String]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 8)], spacing: 8) {
            ForEach(tags, id: \.self) { tag in
                Text(tag)
                    .font(.caption.weight(.medium))
                    .padding(.vertical, 8)
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity)
                    .background(Color.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }
}

#Preview {
    NavigationStack {
        ProfileDetailView(profile: MockProfiles.singles[0])
            .environmentObject(UnlockContactManager())
    }
}
