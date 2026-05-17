import SwiftUI
import UIKit

struct MyProfileView: View {
    let profile: UserProfile
    let onEditTap: () -> Void
    @State private var localImage: UIImage?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: profile.photoSystemName)
                    .opacity(localImage == nil ? 1 : 0)
                    .overlay {
                        if let localImage {
                            Image(uiImage: localImage)
                                .resizable()
                                .scaledToFill()
                                .clipShape(RoundedRectangle(cornerRadius: 24))
                        }
                    }
                    .scaledToFit()
                    .frame(width: 130, height: 130)
                    .padding(16)
                    .foregroundStyle(.white)
                    .background(Color.teal.gradient, in: RoundedRectangle(cornerRadius: 24))

                Text("\(profile.name), \(profile.age)")
                    .font(.title2.weight(.bold))

                Text(profile.city)
                    .font(.headline)
                    .foregroundStyle(.secondary)

                VStack(spacing: 4) {
                    Text("\(profile.heightCm) cm · \(profile.zodiacSign) · \(profile.occupation)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("Bindungsstil: \(profile.attachmentStyle.title)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundStyle(.orange)
                        .padding(.top, 1)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Pflichtdaten sind gesperrt")
                            .font(.subheadline.weight(.semibold))
                        Text("Bearbeitbar sind nur freiwillige Angaben wie Beschreibung, Hobbies, Charaktereigenschaften, Beruf, Bindungsstil und bevorzugter Kontakt.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 0)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.orange.opacity(0.25), lineWidth: 1)
                )

                Text(profile.bio)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Charaktereigenschaften")
                        .font(.headline)
                    ForEach(profile.personalityTraits, id: \.self) { trait in
                        Text("• \(trait.title)")
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Interessen")
                        .font(.headline)
                    ForEach(profile.interests, id: \.self) { interest in
                        Text("• \(interest)")
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Hobbies")
                        .font(.headline)
                    ForEach(profile.hobbies, id: \.self) { hobby in
                        Text("• \(hobby.title)")
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))

                Spacer(minLength: 24)
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Mein Profil")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Bearbeiten", action: onEditTap)
            }
        }
        .onAppear {
            localImage = LocalProfileStorage().loadFirstImage(for: profile)
        }
    }
}

#Preview {
    NavigationStack {
        MyProfileView(profile: MockProfiles.currentUser, onEditTap: {})
    }
}
