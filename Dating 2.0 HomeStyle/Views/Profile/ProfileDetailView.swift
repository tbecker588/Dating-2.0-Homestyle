import SwiftUI
import UIKit

struct ProfileDetailView: View {
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var unlockManager: UnlockContactManager

    let profile: UserProfile
    var isOwnProfilePreview: Bool = false
    var currentUserVerificationStatus: VerificationStatus = .pending
    @State private var localImages: [UIImage] = []
    @State private var selectedImageIndex = 0
    @State private var showingFullscreenGallery = false
    @State private var unlockMessage = ""
    @State private var showingContactReleaseSheet = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                profileHero
                if !isOwnProfilePreview {
                    actionSection
                }
                aboutSection
                profileFacts
                tagSection(title: "Interessen", tags: profile.interests, tint: Color(red: 0.90, green: 0.22, blue: 0.38))
                tagSection(title: "Charaktereigenschaften", tags: profile.personalityTraits.map(\.title), tint: Color.orange)
                tagSection(title: "Hobbies", tags: profile.hobbies.map(\.title), tint: Color(red: 0.07, green: 0.53, blue: 0.66))
                if !isOwnProfilePreview {
                    unlockInfoSection
                }
            }
            .padding(16)
        }
        .navigationTitle(isOwnProfilePreview ? "Oeffentliche Vorschau" : "Profil")
        .navigationBarTitleDisplayMode(.inline)
        .background(profileBackground)
        .fullScreenCover(isPresented: $showingFullscreenGallery) {
            ProfileFullscreenPhotoGallery(
                images: localImages,
                remoteImageURLs: profile.remoteImageURLs,
                selectedIndex: $selectedImageIndex,
                isPresented: $showingFullscreenGallery
            )
        }
        .sheet(isPresented: $showingContactReleaseSheet) {
            if let sharedContactInfo = unlockManager.availableContactReleaseInfo() {
                ContactReleaseConfirmationSheet(sharedContactInfo: sharedContactInfo) {
                Task {
                    let result = await unlockManager.acceptIncomingUnlock(profile: profile, targetVerificationStatus: profile.effectiveVerificationStatus, sharedContactInfo: sharedContactInfo)
                    switch result {
                    case .unlocked:
                        unlockMessage = "Kontaktfreigabe angenommen. Die Kontaktdaten sind jetzt fuer beide Seiten freigegeben."
                    case .noTokens:
                        unlockMessage = "Der Server meldet zu wenig Token. Bitte aktualisiere den Status."
                    case .alreadyRequested, .requestSent:
                        unlockMessage = "Die Anfrage ist nicht mehr offen."
                    case .requiresVerification:
                        unlockMessage = "Kontaktfreigaben sind erst moeglich, wenn beide Profile verifiziert sind."
                    case .syncFailed:
                        unlockMessage = "Die Kontaktfreigabe konnte gerade nicht serverseitig bestaetigt werden."
                    case .missingContactData:
                        unlockMessage = "Bitte hinterlege zuerst eine gueltige E-Mail-Adresse oder Telefonnummer in deinem Profil."
                    }
                }
            }
            }
        }
        .onAppear {
            localImages = LocalProfileStorage().loadImages(for: profile)
        }
        .task {
            await unlockManager.refreshStateFromCurrentSession()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else {
                return
            }

            Task {
                await unlockManager.refreshStateFromCurrentSession()
            }
        }
    }

    private var profileHero: some View {
        ZStack(alignment: .bottomLeading) {
            profileImageGallery

            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.08), Color.black.opacity(0.72)],
                startPoint: .top,
                endPoint: .bottom
            )
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    verificationBadge
                    Spacer()
                    infoPill("\(profile.distanceKm) km")
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(profile.firstName.isEmpty ? profile.name : profile.firstName), \(profile.age)")
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                    Text("\(profile.city) · \(profile.gender.title) · \(profile.heightCm) cm · \(profile.weightKg) kg")
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.9))
                    Text(profile.searchingFor.isEmpty ? profile.shortDescription : "Sucht: \(profile.searchingFor)")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(2)
                }

                HStack(spacing: 8) {
                    infoPill("\(profile.heightCm) cm")
                    infoPill("\(profile.weightKg) kg")
                    infoPill(profile.zodiacSign)
                    if !profile.occupation.isEmpty {
                        infoPill(profile.occupation)
                    }
                }
            }
            .padding(20)
        }
        .frame(height: 420)
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(Color.white.opacity(0.32), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.10), radius: 20, x: 0, y: 12)
    }

    private var verificationBadge: some View {
        HStack(spacing: 8) {
            Image(systemName: profile.effectiveVerificationStatus == .verified ? "checkmark.seal.fill" : "clock.fill")
            Text(profile.effectiveVerificationStatus.title)
                .font(.subheadline.weight(.medium))
        }
        .foregroundStyle(.white)
        .padding(.vertical, 6)
        .padding(.horizontal, 12)
        .background((profile.effectiveVerificationStatus == .verified ? Color.green : Color.orange).opacity(0.92), in: Capsule())
    }

    private var profileFacts: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Kurzprofil")
                .font(.headline.weight(.bold))

            VStack(alignment: .leading, spacing: 10) {
                Label("Groesse: \(profile.heightCm) cm", systemImage: "ruler")
                Label("Gewicht: \(profile.weightKg) kg", systemImage: "scalemass")
                Label("Sternzeichen: \(profile.zodiacSign)", systemImage: "sparkles")
                Label("Beruf: \(profile.occupation.isEmpty ? "Keine Angabe" : profile.occupation)", systemImage: "briefcase")
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .padding(18)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
    }

    private var actionSection: some View {
        Group {
            if !isEligibleForConnections {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "checkmark.shield")
                        .foregroundStyle(.orange)
                        .padding(.top, 1)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Chat und Kontakt erst nach Verifizierung")
                            .font(.headline)
                        Text(verificationRequirementMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 0)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        Spacer()

                        if unlockManager.canChat(with: profile) {
                            NavigationLink {
                                ChatView(profile: profile)
                            } label: {
                                Label("Chat oeffnen", systemImage: "bubble.left.and.bubble.right.fill")
                                    .font(.headline.weight(.semibold))
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 14)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color(red: 0.07, green: 0.53, blue: 0.66))
                        } else {
                            Button {
                                let result = unlockManager.purchaseChat(contactID: profile.id, targetVerificationStatus: profile.verificationStatus)
                                switch result {
                                case .purchased:
                                    unlockMessage = "Chat freigeschaltet. Es wurden 2 Token verbraucht."
                                case .alreadyUnlocked:
                                    unlockMessage = "Chat ist bereits freigeschaltet."
                                case .noTokens:
                                    Task {
                                        switch await unlockManager.purchaseTokenPack() {
                                        case .purchased(let grantedTokens):
                                            let amount = grantedTokens > 0 ? grantedTokens : 10
                                            unlockMessage = "\(amount) Token wurden ueber Apple In-App-Kauf gutgeschrieben. Chat kostet 2 Token."
                                        case .pending:
                                            unlockMessage = "Der Kauf wartet noch auf Apple-Bestaetigung."
                                        case .cancelled:
                                            unlockMessage = "Der Kauf wurde abgebrochen."
                                        case .failed(let message):
                                            unlockMessage = message
                                        }
                                    }
                                case .requiresVerification:
                                    unlockMessage = "Chat wird erst freigeschaltet, wenn beide Profile verifiziert sind."
                                }
                            } label: {
                                Label(unlockManager.tokenBalance >= 2 ? "Chat fuer 2 Token" : "10 Token fuer 5,00 EUR kaufen", systemImage: "bubble.left.and.bubble.right.fill")
                                    .font(.headline.weight(.semibold))
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 14)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color(red: 0.07, green: 0.53, blue: 0.66))
                        }

                        if unlockManager.isUnlocked(contactID: profile.id) {
                            Text("Kontakt freigegeben")
                                .font(.headline)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .background(Color.green.opacity(0.14), in: Capsule())
                                .foregroundStyle(.green)
                        } else if unlockManager.isIncomingPending(contactID: profile.id) {
                            HStack(spacing: 8) {
                                Button("Ablehnen") {
                                    Task {
                                        let didDecline = await unlockManager.declineIncomingUnlock(profile: profile)
                                        unlockMessage = didDecline ? "Kontaktanfrage abgelehnt. Der reservierte Token wurde der anderen Person zurueckgegeben." : "Die Kontaktanfrage konnte gerade nicht serverseitig abgelehnt werden."
                                    }
                                }
                                .buttonStyle(.bordered)

                                Button("Annehmen") {
                                    if unlockManager.availableContactReleaseInfo() == nil {
                                        unlockMessage = "Bitte hinterlege zuerst eine gueltige E-Mail-Adresse oder Telefonnummer in deinem Profil."
                                    } else {
                                        showingContactReleaseSheet = true
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(Color(red: 0.90, green: 0.22, blue: 0.38))
                            }
                        } else if unlockManager.isPending(contactID: profile.id) {
                            Text("Freigabe angefragt")
                                .font(.headline)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .background(Color.orange.opacity(0.14), in: Capsule())
                                .foregroundStyle(.orange)
                        } else {
                            Button {
                                Task {
                                    let result = await unlockManager.requestUnlock(profile: profile, targetVerificationStatus: profile.effectiveVerificationStatus)
                                    switch result {
                                    case .requestSent:
                                        unlockMessage = "Kontaktanfrage gesendet. 1 Token wurde serverseitig reserviert und wird bei Ablehnung automatisch zurueckgegeben."
                                    case .noTokens:
                                        switch await unlockManager.purchaseTokenPack() {
                                        case .purchased(let grantedTokens):
                                            let amount = grantedTokens > 0 ? grantedTokens : 10
                                            unlockMessage = "\(amount) Token wurden ueber Apple In-App-Kauf gutgeschrieben. Kontaktfreigabe kostet 1 Token."
                                        case .pending:
                                            unlockMessage = "Der Kauf wartet noch auf Apple-Bestaetigung."
                                        case .cancelled:
                                            unlockMessage = "Der Kauf wurde abgebrochen."
                                        case .failed(let message):
                                            unlockMessage = message
                                        }
                                    case .alreadyRequested:
                                        unlockMessage = "Die Kontaktanfrage wurde bereits gesendet."
                                    case .unlocked:
                                        unlockMessage = "Kontaktdaten sind bereits freigeschaltet."
                                    case .requiresVerification:
                                        unlockMessage = "Kontaktanfragen sind erst moeglich, wenn beide Profile verifiziert sind."
                                    case .syncFailed:
                                        unlockMessage = "Die Kontaktanfrage konnte gerade nicht serverseitig gespeichert werden."
                                    case .missingContactData:
                                        unlockMessage = "Bitte hinterlege zuerst eine gueltige E-Mail-Adresse oder Telefonnummer in deinem Profil."
                                    }
                                }
                            } label: {
                                Label(unlockManager.tokenBalance > 0 ? "Kontaktdaten anfragen - 1 Token" : "Token kaufen", systemImage: "person.crop.circle.badge.checkmark")
                                    .font(.headline.weight(.semibold))
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 14)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color(red: 0.90, green: 0.22, blue: 0.38))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ueber mich")
                .font(.headline.weight(.bold))
            Text(profile.bio)
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
    }

    private func tagSection(title: String, tags: [String], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline.weight(.bold))
            FlowTags(tags: tags, tint: tint)
        }
        .padding(18)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
    }

    private var unlockInfoSection: some View {
        Group {
            if !unlockMessage.isEmpty {
                Text(unlockMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else if !unlockManager.isUnlocked(contactID: profile.id) || !unlockManager.canChat(with: profile) {
                Text(unlockManager.isIncomingPending(contactID: profile.id) ? "Diese Person hat dir bereits eine Kontaktanfrage geschickt. Bei Annahme werden die Kontaktdaten freigegeben." : "Ein Chat kostet 2 Token. Fuer die Kontaktanfrage wird 1 Token beim Absenden reserviert. Wenn die andere Person ablehnt, soll der Token wieder frei werden.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    private var isEligibleForConnections: Bool {
        currentUserVerificationStatus == .verified && profile.effectiveVerificationStatus == .verified
    }

    private var verificationRequirementMessage: String {
        if currentUserVerificationStatus != .verified {
            return "Dein eigenes Profil ist noch nicht verifiziert. Chat und Kontaktfreigaben werden erst nach abgeschlossener Verifizierung freigeschaltet."
        }

        return "Dieses Profil ist noch nicht verifiziert. Chat und Kontaktfreigaben sind deshalb vorerst gesperrt."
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
                                            .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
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
                    .tabViewStyle(.page(indexDisplayMode: .automatic))
                } else {
                    fallbackGalleryArtwork
                }
            } else {
                TabView {
                    ForEach(Array(localImages.enumerated()), id: \.offset) { index, image in
                        profileGalleryImage(Image(uiImage: image))
                            .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                            .onTapGesture {
                                selectedImageIndex = index
                                showingFullscreenGallery = true
                            }
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .automatic))
            }
        }
        .frame(height: 420)
    }

    private func profileGalleryImage(_ image: Image) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Color(.secondarySystemBackground))

            image
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .frame(height: 420)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 420)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
    }

    private var fallbackGalleryArtwork: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 1.0, green: 0.62, blue: 0.68), Color(red: 0.47, green: 0.78, blue: 0.88)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(systemName: profile.photoSystemName)
                .resizable()
                .scaledToFit()
                .foregroundStyle(.white)
                .padding(46)
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
    }

    private func infoPill(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .background(Color.white.opacity(0.16), in: Capsule())
    }

    private var profileBackground: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 1.0, green: 0.98, blue: 0.97), Color(red: 0.97, green: 0.98, blue: 1.0)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(Color(red: 1.0, green: 0.88, blue: 0.92).opacity(0.18))
                .frame(width: 260, height: 260)
                .offset(x: -140, y: 140)

            Circle()
                .fill(Color(red: 0.85, green: 0.95, blue: 1.0).opacity(0.20))
                .frame(width: 240, height: 240)
                .offset(x: 160, y: 320)
        }
    }
}

private struct ProfileFullscreenPhotoGallery: View {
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

private struct FlowTags: View {
    let tags: [String]
    let tint: Color

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 8)], spacing: 8) {
            ForEach(tags, id: \.self) { tag in
                Text(tag)
                    .font(.caption.weight(.medium))
                    .padding(.vertical, 8)
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity)
                    .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(tint.opacity(0.14), lineWidth: 1)
                    )
            }
        }
    }
}

#Preview {
    NavigationStack {
        ProfileDetailView(profile: UserProfile(id: UUID(), name: "Vorschau", age: 30, city: "Hamburg", gender: .female, seekingGender: .male, searchingFor: "Freundschaft", bio: "Vorschauprofil", interests: [], hobbies: [], personalityTraits: [], occupation: "", photoSystemName: "person.crop.square.fill", verificationStatus: .verified, distanceKm: 12))
            .environmentObject(UnlockContactManager())
    }
}
