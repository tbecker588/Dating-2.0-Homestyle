import SwiftUI
import UIKit

struct MyProfileView: View {
    private enum FieldVisibility {
        case `public`
        case `private`

        var title: String {
            switch self {
            case .public: return "Oeffentlich"
            case .private: return "Privat"
            }
        }

        var color: Color {
            switch self {
            case .public: return .green
            case .private: return .orange
            }
        }
    }

    private struct ProfileField: Identifiable {
        let id = UUID()
        let label: String
        let value: String
        let visibility: FieldVisibility
    }

    let profile: UserProfile
    let onEditTap: () -> Void
    let onVerificationSubmit: (Data, Data, Data, Data, VerificationPrecheckResult) async -> String?
    let onMarkVerifiedForTesting: () async -> String?

    @State private var localImages: [UIImage] = []
    @State private var selectedImageIndex = 0
    @State private var showingFullscreenGallery = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if shouldShowVerificationWarning {
                    NavigationLink {
                        VerificationCenterView(profile: profile, onSubmit: onVerificationSubmit, onMarkVerifiedForTesting: onMarkVerifiedForTesting)
                    } label: {
                        AccountVerificationWarningCard(
                            message: verificationWarningMessage,
                            actionTitle: verificationActionTitle
                        )
                    }
                    .buttonStyle(.plain)
                }

                profileImageGallery

                Text("\(profile.name), \(profile.age)")
                    .font(.title2.weight(.bold))

                Text(emptyFallback(profile.city))
                    .font(.headline)
                    .foregroundStyle(.secondary)

                if !summaryLine.isEmpty {
                    Text(summaryLine)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundStyle(.orange)
                        .padding(.top, 1)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Profil und private Kontaktdaten")
                            .font(.subheadline.weight(.semibold))
                        Text("Die Ansicht folgt dem aktuellen Web-Profil mit Anzeigename, Matching, Bio und privaten Kontaktfeldern.")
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

                NavigationLink {
                    ProfileDetailView(profile: profile, isOwnProfilePreview: true, currentUserVerificationStatus: profile.effectiveVerificationStatus)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "person.text.rectangle")
                            .font(.title3)
                            .foregroundStyle(Color(red: 0.90, green: 0.22, blue: 0.38))

                        VStack(alignment: .leading, spacing: 4) {
                            Text("So sehen andere dein Profil")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("Oeffne die oeffentliche Vorschau ohne private Felder.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }

                        Spacer(minLength: 0)

                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(red: 0.90, green: 0.22, blue: 0.38).opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color(red: 0.90, green: 0.22, blue: 0.38).opacity(0.16), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Deine Angaben mit Sichtbarkeit")
                        .font(.headline)

                    Text("Oeffentlich = fuer andere im Profil sichtbar. Privat = nur fuer dich und Admin.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    ForEach(profileFields) { field in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(field.label)
                                    .font(.subheadline.weight(.semibold))
                                Text(field.value)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer(minLength: 0)

                            Text(field.visibility.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(field.visibility.color)
                                .padding(.vertical, 4)
                                .padding(.horizontal, 8)
                                .background(field.visibility.color.opacity(0.12), in: Capsule())
                        }
                        .padding(.vertical, 2)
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
        .fullScreenCover(isPresented: $showingFullscreenGallery) {
            FullscreenPhotoGallery(
                images: localImages,
                remoteImageURLs: profile.remoteImageURLs,
                selectedIndex: $selectedImageIndex,
                isPresented: $showingFullscreenGallery
            )
        }
        .onAppear {
            localImages = LocalProfileStorage().loadImages(for: profile)
        }
    }

    private var summaryLine: String {
        ["\(profile.heightCm) cm", "\(profile.weightKg) kg", emptyFallback(profile.searchingFor), emptyFallback(profile.occupation)]
            .filter { $0 != "Keine Angabe" }
            .joined(separator: " · ")
    }

    private var profileFields: [ProfileField] {
        var fields = [
            ProfileField(label: "Anzeigename", value: profile.name, visibility: .public),
            ProfileField(label: "Vorname", value: emptyFallback(profile.firstName), visibility: .public),
            ProfileField(label: "Nachname privat", value: emptyFallback(profile.lastName), visibility: .private),
            ProfileField(label: "Alter", value: "\(profile.age)", visibility: .public),
            ProfileField(label: "Geschlecht", value: profile.gender.title, visibility: .public),
            ProfileField(label: "Ich suche", value: profile.seekingGender.title, visibility: .public),
            ProfileField(label: "Suche nach", value: emptyFallback(profile.searchingFor), visibility: .public),
            ProfileField(label: "Stadt", value: emptyFallback(profile.city), visibility: .public),
            ProfileField(label: "Groesse", value: "\(profile.heightCm) cm", visibility: .public),
            ProfileField(label: "Gewicht", value: "\(profile.weightKg) kg", visibility: .public),
            ProfileField(label: "Beruf", value: emptyFallback(profile.occupation), visibility: .public),
            ProfileField(label: "Bio", value: emptyFallback(profile.bio), visibility: .public),
            ProfileField(label: "Private E-Mail", value: emptyFallback(profile.email), visibility: .private),
            ProfileField(label: "Private Telefonnummer", value: emptyFallback(profile.phoneNumber), visibility: .private),
            ProfileField(label: "PLZ", value: emptyFallback(profile.postalCode), visibility: .private),
            ProfileField(label: "Strasse und Nr.", value: emptyFallback(profile.streetAndHouseNumber), visibility: .private),
            ProfileField(label: "Bevorzugter Kontakt", value: profile.preferredContact.title, visibility: .private),
            ProfileField(label: "Nur echte Bilder bestaetigt", value: profile.hasConfirmedNoAIImages ? "Ja" : "Nein", visibility: .private),
            ProfileField(label: "Verifizierungsstatus", value: profile.verificationStatus.title, visibility: .public)
        ]

        if let hasChildren = profile.hasChildren {
            fields.insert(ProfileField(label: "Kinder", value: hasChildren ? "Ja" : "Nein", visibility: .public), at: 10)
        }

        return fields
    }

    private var profileImageGallery: some View {
        Group {
            if localImages.isEmpty {
                if !profile.remoteImageURLs.isEmpty {
                    TabView {
                        ForEach(Array(profile.remoteImageURLs.enumerated()), id: \.offset) { index, remoteImagePath in
                            if let remoteImageURL = URL(string: remoteImagePath), !remoteImagePath.isEmpty {
                                AsyncImage(url: remoteImageURL) { phase in
                                    if let image = phase.image {
                                        profileGalleryImage(image)
                                            .contentShape(RoundedRectangle(cornerRadius: 24))
                                            .onTapGesture {
                                                selectedImageIndex = index
                                                showingFullscreenGallery = true
                                            }
                                    } else {
                                        fallbackGalleryArtwork
                                    }
                                }
                            } else {
                                fallbackGalleryArtwork
                            }
                        }
                    }
                    .frame(height: 320)
                    .tabViewStyle(.page(indexDisplayMode: .automatic))
                } else {
                    fallbackGalleryArtwork
                }
            } else {
                TabView {
                    ForEach(Array(localImages.enumerated()), id: \.offset) { index, image in
                        profileGalleryImage(Image(uiImage: image))
                            .contentShape(RoundedRectangle(cornerRadius: 24))
                            .onTapGesture {
                                selectedImageIndex = index
                                showingFullscreenGallery = true
                            }
                    }
                }
                .frame(height: 320)
                .tabViewStyle(.page(indexDisplayMode: .automatic))
            }
        }
    }

    private func profileGalleryImage(_ image: Image) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24)
                .fill(Color(.secondarySystemBackground))

            image
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .frame(height: 320)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 320)
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private var fallbackGalleryArtwork: some View {
        Image(systemName: profile.photoSystemName)
            .resizable()
            .scaledToFit()
            .frame(width: 160, height: 160)
            .padding(24)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 320)
            .background(Color.teal.gradient, in: RoundedRectangle(cornerRadius: 24))
    }

    private var shouldShowVerificationWarning: Bool {
        profile.effectiveVerificationStatus != .verified
    }

    private var verificationWarningMessage: String {
        if profile.accountStatus == .disabled {
            return "Bitte schliesse deine Verifizierung innerhalb von 24 Stunden ab, um eine Loeschung deines Accounts zu verhindern."
        }

        switch profile.effectiveVerificationStatus {
        case .verified:
            return ""
        case .pending:
            return "Deine Verifizierung ist noch in Pruefung. Dieser Hinweis bleibt sichtbar, bis dein Account verifiziert ist."
        case .unverified:
            return "Du bist noch nicht verifiziert. Bitte schliesse die Verifizierung ab, damit dein Account als verifiziert erkennbar ist."
        }
    }

    private var verificationActionTitle: String {
        switch profile.effectiveVerificationStatus {
        case .verified:
            return ""
        case .pending:
            return "Verifizierungsstatus ansehen"
        case .unverified:
            return "Jetzt zur Verifizierung"
        }
    }

    private func emptyFallback(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Keine Angabe" : value
    }
}

private struct FullscreenPhotoGallery: View {
    let images: [UIImage]
    let remoteImageURLs: [String]
    @Binding var selectedIndex: Int
    @Binding var isPresented: Bool

    private var sanitizedRemoteImageURLs: [String] {
        remoteImageURLs.filter { !$0.isEmpty }
    }

    private var usesRemoteImages: Bool {
        images.isEmpty && !sanitizedRemoteImageURLs.isEmpty
    }

    private var imageCount: Int {
        usesRemoteImages ? sanitizedRemoteImageURLs.count : images.count
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                TabView(selection: $selectedIndex) {
                    if usesRemoteImages {
                        ForEach(Array(sanitizedRemoteImageURLs.enumerated()), id: \.offset) { index, remoteImagePath in
                            if let remoteImageURL = URL(string: remoteImagePath) {
                                AsyncImage(url: remoteImageURL) { phase in
                                    if let image = phase.image {
                                        image
                                            .resizable()
                                            .scaledToFit()
                                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                                            .background(Color.black)
                                    } else {
                                        ProgressView()
                                            .tint(.white)
                                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                                            .background(Color.black)
                                    }
                                }
                                .tag(index)
                            }
                        }
                    } else {
                        ForEach(Array(images.enumerated()), id: \.offset) { index, image in
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(Color.black)
                                .tag(index)
                        }
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .automatic))

                VStack {
                    HStack {
                        Spacer()

                        Button("Schliessen") {
                            isPresented = false
                        }
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.14), in: Capsule())
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)

                    Spacer()

                    if imageCount > 1 {
                        Text("\(selectedIndex + 1) / \(imageCount)")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Color.white.opacity(0.14), in: Capsule())
                            .padding(.bottom, 28)
                    }
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        MyProfileView(
            profile: UserProfile(
                id: UUID(),
                name: "Vorschau",
                age: 30,
                city: "Hamburg",
                gender: .male,
                seekingGender: .female,
                searchingFor: "Beziehung",
                bio: "Vorschauprofil",
                interests: [],
                hobbies: [],
                personalityTraits: [],
                occupation: "",
                photoSystemName: "person.crop.square.fill",
                verificationStatus: .verified,
                distanceKm: 0
            ),
            onEditTap: {},
            onVerificationSubmit: { _, _, _, _, _ in nil },
            onMarkVerifiedForTesting: { nil }
        )
    }
}
