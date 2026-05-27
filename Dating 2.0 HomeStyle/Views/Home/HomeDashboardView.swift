import SwiftUI
import Combine

struct HomeDashboardView: View {
    fileprivate struct TileStyle {
        let accent: Color
        let gradientStart: Color
        let gradientEnd: Color
    }

    private struct DashboardItem: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let icon: String
        let style: TileStyle
        let destination: AnyView
    }

    let currentUser: UserProfile
    let singles: [UserProfile]
    let isLoggedIn: Bool
    let onAuthTap: () -> Void
    let onFullReset: () -> Void
    let onEditProfileTap: () -> Void
    let onVerificationSubmit: (Data, Data, Data, Data, VerificationPrecheckResult) async -> String?
    let onMarkVerifiedForTesting: () async -> String?
    let onRefresh: () async -> Void

    @EnvironmentObject private var unlockManager: UnlockContactManager

    @State private var showingArchive = false
    @State private var showingTrash = false
    @State private var showingInfo = false
    @State private var showingIncomingRequests = false
    @State private var spotlightIndex = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topBar

                ScrollView {
                    VStack(spacing: 18) {
                        serverChip

                        if isLoggedIn && unlockManager.pendingIncomingContacts.count > 0 {
                            Button {
                                showingIncomingRequests = true
                            } label: {
                                incomingContactRequestCard
                            }
                            .buttonStyle(.plain)
                        }

                        if isLoggedIn && shouldShowVerificationWarning {
                            NavigationLink {
                                verificationDestination
                            } label: {
                                AccountVerificationWarningCard(
                                    message: verificationWarningMessage,
                                    actionTitle: verificationActionTitle
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        heroCard

                        statusCards

                        spotlightSection

                        if !isLoggedIn {
                            Text("Bitte zuerst oben die Anmeldekachel druecken und registrieren oder mit Zugangsdaten anmelden.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        VStack(spacing: 14) {
                            ForEach(dashboardItems) { item in
                                NavigationLink {
                                    item.destination
                                } label: {
                                    HomeTile(
                                        title: item.title,
                                        subtitle: item.subtitle,
                                        icon: item.icon,
                                        style: item.style
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .allowsHitTesting(isLoggedIn)
                        .opacity(isLoggedIn ? 1 : 0.45)

                        footerCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
                .refreshable {
                    await onRefresh()
                }
            }
            .background(dashboardBackground)
            .navigationBarHidden(true)
            .onReceive(Timer.publish(every: 6, on: .main, in: .common).autoconnect()) { _ in
                advanceSpotlightProfiles()
            }
            .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { _ in
                Task {
                    if isLoggedIn {
                        await onRefresh()
                    }
                }
            }
            .task {
                if isLoggedIn {
                    await onRefresh()
                }
            }
            .navigationDestination(isPresented: $showingIncomingRequests) {
                UnlockedChatsView(profiles: singles)
            }
            .onChange(of: singles.map(\.id)) { _, _ in
                spotlightIndex = 0
            }
            .sheet(isPresented: $showingArchive) {
                ArchivedContactsView()
                    .environmentObject(unlockManager)
            }
            .sheet(isPresented: $showingTrash) {
                TrashContactsView()
                    .environmentObject(unlockManager)
            }
            .sheet(isPresented: $showingInfo) {
                LegalInfoSheetView()
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                showingArchive = true
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "archivebox")
                        .imageScale(.large)
                        .foregroundStyle(Color.blue)
                    Text("Archiv")
                        .font(.caption)
                        .foregroundStyle(Color.blue)
                }
                .frame(width: 70, height: 50)
                .background(Color(.systemBackground).opacity(0.92), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(.systemBackground))
                    .frame(width: 44, height: 44)
                    .overlay {
                        Image(systemName: "heart.text.square.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(Color.blue)
                    }

                VStack(alignment: .leading, spacing: 0) {
                    Text("Dating 2.0")
                        .font(.headline)
                    HStack(spacing: 0) {
                        Text("Home")
                            .font(.custom("AvenirNext-Bold", size: 18))
                            .foregroundStyle(Color.blue)
                        Text("Style")
                            .font(.custom("AvenirNext-Bold", size: 18))
                            .foregroundStyle(Color.red)
                    }
                }
            }

            Spacer(minLength: 8)

            Button {
                showingTrash = true
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "trash")
                        .imageScale(.large)
                        .foregroundStyle(Color.red)
                    Text("Papierkorb")
                        .font(.caption)
                        .foregroundStyle(Color.red)
                }
                .frame(width: 70, height: 50)
                .background(Color(.systemBackground).opacity(0.92), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
        .shadow(color: .gray.opacity(0.30), radius: 3, x: 0, y: 2)
    }

    private var serverChip: some View {
        Button(action: onAuthTap) {
            HStack(spacing: 10) {
                Image(systemName: isLoggedIn ? "checkmark.circle.fill" : "person.crop.circle.badge.plus")
                    .font(.system(size: 16, weight: .bold))
                VStack(alignment: .leading, spacing: 2) {
                    Text(isLoggedIn ? "Eingeloggt" : "Login / Registrierung")
                        .font(.subheadline.weight(.semibold))
                    Text(isLoggedIn ? "\(currentUser.firstName.isEmpty ? currentUser.name : currentUser.firstName) • \(currentUser.verificationStatus.title) • tippen zum Logout" : "Nicht angemeldet - tippen zum Einloggen")
                        .font(.caption2)
                }
                Spacer(minLength: 6)
                Text(isLoggedIn ? "Logout" : "Login")
                    .font(.caption.weight(.bold))
                    .padding(.vertical, 6)
                    .padding(.horizontal, 10)
                    .background(.white.opacity(0.18), in: Capsule())
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(
                LinearGradient(
                    colors: isLoggedIn ? [Color.green, Color.mint] : [Color(red: 1.0, green: 0.42, blue: 0.52), Color(red: 1.0, green: 0.67, blue: 0.48)],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: (isLoggedIn ? Color.green : Color.orange).opacity(0.25), radius: 14, x: 0, y: 8)
        }
        .buttonStyle(.plain)
    }

    private var heroCard: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [Color(red: 1.0, green: 0.88, blue: 0.90), Color(red: 1.0, green: 0.96, blue: 0.86), Color.white],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Color.white.opacity(0.7))
                .frame(width: 140, height: 140)
                .offset(x: 120, y: -40)

            Circle()
                .fill(Color(red: 0.92, green: 0.98, blue: 1.0).opacity(0.85))
                .frame(width: 120, height: 120)
                .offset(x: 230, y: 36)

            VStack(alignment: .leading, spacing: 8) {
                Text("Neue Matches, klarer Fokus")
                    .font(.title3.weight(.bold))
                Text("Entdecke Singles, verwalte Freigaben und halte dein Profil aktuell.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Label("\(singles.count) Singles", systemImage: "heart.fill")
                    Label(isLoggedIn ? "Aktiv" : "Offline", systemImage: isLoggedIn ? "bolt.fill" : "moon.zzz.fill")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color(red: 0.85, green: 0.26, blue: 0.38))
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.7), lineWidth: 1)
        )
        .shadow(color: Color.orange.opacity(0.12), radius: 18, x: 0, y: 10)
    }

    private var incomingContactRequestCard: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.14))
                    .frame(width: 42, height: 42)

                Image(systemName: "tray.and.arrow.down.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color.orange)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(unlockManager.pendingIncomingContacts.count == 1 ? "Neue Kontaktanfrage" : "Neue Kontaktanfragen")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Color(red: 0.45, green: 0.20, blue: 0.02))

                Text(unlockManager.pendingIncomingContacts.count == 1
                     ? "Eine Person moechte deine Kontaktdaten freischalten. Tippe hier, um die Anfrage anzunehmen oder abzulehnen."
                     : "\(unlockManager.pendingIncomingContacts.count) Personen moechten deine Kontaktdaten freischalten. Tippe hier, um die Anfragen zu pruefen.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(red: 0.42, green: 0.22, blue: 0.07))
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    Text("Jetzt ansehen")
                        .font(.footnote.weight(.bold))
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.footnote.weight(.bold))
                }
                .foregroundStyle(Color.orange)
                .padding(.top, 4)
            }

            Spacer(minLength: 0)
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [Color(red: 1.0, green: 0.96, blue: 0.88), Color(red: 1.0, green: 0.92, blue: 0.90)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.orange.opacity(0.30), lineWidth: 2)
        )
        .shadow(color: Color.orange.opacity(0.12), radius: 12, x: 0, y: 6)
    }

    private var shouldShowVerificationWarning: Bool {
        currentUser.verificationStatus != .verified
    }

    private var verificationWarningMessage: String {
        if currentUser.accountStatus == .disabled {
            return "Bitte schliesse deine Verifizierung innerhalb von 24 Stunden ab, um eine Loeschung deines Accounts zu verhindern."
        }

        switch currentUser.verificationStatus {
        case .verified:
            return ""
        case .pending:
            return "Dein Account ist noch nicht verifiziert. Deine Unterlagen werden gerade geprueft. Du erkennst hier jederzeit, dass die Verifizierung noch offen ist."
        case .unverified:
            return "Dein Account ist noch nicht verifiziert. Bitte reiche jetzt deine Verifizierung ein, damit alle Funktionen voll freigeschaltet werden koennen."
        }
    }

    private var verificationActionTitle: String {
        switch currentUser.verificationStatus {
        case .verified:
            return ""
        case .pending:
            return "Status und Unterlagen ansehen"
        case .unverified:
            return "Jetzt zur Verifizierung"
        }
    }

    private var statusCards: some View {
        HStack(spacing: 12) {
            QuickStatCard(
                title: "Token",
                value: "\(unlockManager.tokenBalance)",
                caption: "verfuegbar",
                icon: "seal.fill",
                accent: Color(red: 0.90, green: 0.22, blue: 0.38),
                background: Color(red: 1.0, green: 0.94, blue: 0.95)
            )

            QuickStatCard(
                title: "Offen",
                value: "\(visibleOpenRequestCount)",
                caption: "Freigaben",
                icon: "hourglass.circle.fill",
                accent: Color.orange,
                background: Color(red: 1.0, green: 0.97, blue: 0.90)
            )

            QuickStatCard(
                title: "Chats",
                value: "\(visibleChatCount)",
                caption: "aktiv",
                icon: "message.circle.fill",
                accent: Color(red: 0.07, green: 0.53, blue: 0.66),
                background: Color(red: 0.93, green: 0.98, blue: 1.0)
            )
        }
    }

    private var visibleProfilesForStats: [UserProfile] {
        let serverVisibleProfiles = singles.filter {
            guard let authUserId = $0.authUserId, !authUserId.isEmpty else {
                return false
            }

            return unlockManager.serverVisibleChatAuthUserIDs.contains(authUserId)
        }

        return Array(
            (singles + serverVisibleProfiles)
                .reduce(into: [UUID: UserProfile]()) { partialResult, profile in
                    partialResult[profile.id] = profile
                }
                .values
        )
    }

    private var visibleOpenRequestCount: Int {
        visibleProfilesForStats.filter {
            unlockManager.isPending(contactID: $0.id) || unlockManager.isIncomingPending(contactID: $0.id)
        }.count
    }

    private var visibleChatCount: Int {
        visibleProfilesForStats.filter {
            unlockManager.currentUserVerificationStatus() == .verified
                && $0.effectiveVerificationStatus == .verified
                && unlockManager.canChat(with: $0)
        }.count
    }

    private var spotlightSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Heute spannend")
                    .font(.headline.weight(.bold))
                Spacer()
                Text("\(spotlightProfiles.count) Picks")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            if !spotlightProfiles.isEmpty {
                TabView(selection: $spotlightIndex) {
                    ForEach(Array(spotlightProfiles.enumerated()), id: \.element.id) { index, profile in
                        NavigationLink {
                            ProfileDetailView(profile: profile, currentUserVerificationStatus: currentUser.verificationStatus)
                        } label: {
                            SpotlightCard(profile: profile, cardHeight: spotlightCardHeight)
                        }
                        .buttonStyle(.plain)
                        .tag(index)
                    }
                }
                .frame(height: spotlightCardHeight)
                .tabViewStyle(.page(indexDisplayMode: spotlightProfiles.count > 1 ? .automatic : .never))
            }
        }
        .allowsHitTesting(isLoggedIn)
        .opacity(isLoggedIn ? 1 : 0.45)
    }

    private var spotlightCardHeight: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 380 : 332
    }

    private var spotlightProfiles: [UserProfile] {
        guard !singles.isEmpty else {
            return []
        }

        return singles
    }

    private var dashboardBackground: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 1.0, green: 0.98, blue: 0.97), Color(red: 0.97, green: 0.98, blue: 1.0)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(Color(red: 1.0, green: 0.87, blue: 0.90).opacity(0.18))
                .frame(width: 240, height: 240)
                .offset(x: -120, y: 120)

            Circle()
                .fill(Color(red: 0.83, green: 0.95, blue: 1.0).opacity(0.20))
                .frame(width: 260, height: 260)
                .offset(x: 160, y: 260)
        }
    }

    private var dashboardItems: [DashboardItem] {
        [
            DashboardItem(
                title: "Singles entdecken",
                subtitle: "Suche, Filter und neue Begegnungen",
                icon: "heart.text.square.fill",
                style: TileStyle(accent: Color(red: 0.90, green: 0.22, blue: 0.38), gradientStart: Color(red: 1.0, green: 0.93, blue: 0.95), gradientEnd: Color.white),
                destination: AnyView(
                    SearchView(
                        profiles: singles,
                        requiredGender: currentUser.seekingGender,
                        currentUserVerificationStatus: currentUser.verificationStatus
                    )
                )
            ),
            DashboardItem(
                title: "Chats & Freigaben",
                subtitle: "Offene Anfragen, Token und Kontakte",
                icon: "message.fill",
                style: TileStyle(accent: Color(red: 0.07, green: 0.53, blue: 0.66), gradientStart: Color(red: 0.92, green: 0.98, blue: 1.0), gradientEnd: Color.white),
                destination: AnyView(UnlockedChatsView(profiles: singles))
            ),
            DashboardItem(
                title: "Mein Profil",
                subtitle: "Bilder, Sichtbarkeit und Suchwunsch",
                icon: "person.crop.circle.fill",
                style: TileStyle(accent: Color(red: 0.90, green: 0.22, blue: 0.38), gradientStart: Color(red: 1.0, green: 0.93, blue: 0.95), gradientEnd: Color.white),
                destination: AnyView(MyProfileView(profile: currentUser, onEditTap: onEditProfileTap, onVerificationSubmit: onVerificationSubmit, onMarkVerifiedForTesting: onMarkVerifiedForTesting))
            ),
            DashboardItem(
                title: "Verifizierung",
                subtitle: "Ausweise, Echtheit und Status",
                icon: "checkmark.shield.fill",
                style: TileStyle(accent: Color(red: 0.07, green: 0.53, blue: 0.66), gradientStart: Color(red: 0.92, green: 0.98, blue: 1.0), gradientEnd: Color.white),
                destination: AnyView(verificationDestination)
            ),
            DashboardItem(
                title: "Sicherheit",
                subtitle: "Blockieren, melden und Fairness",
                icon: "hand.raised.fill",
                style: TileStyle(accent: Color(red: 0.90, green: 0.22, blue: 0.38), gradientStart: Color(red: 1.0, green: 0.93, blue: 0.95), gradientEnd: Color.white),
                destination: AnyView(PlaceholderFeatureView(title: "Sicherheit", text: "Melden, blockieren und Fairness-Regeln folgen hier."))
            ),
            DashboardItem(
                title: "Einstellungen",
                subtitle: "Benachrichtigungen, Datenschutz und Konto",
                icon: "gearshape.fill",
                style: TileStyle(accent: Color(red: 0.07, green: 0.53, blue: 0.66), gradientStart: Color(red: 0.92, green: 0.98, blue: 1.0), gradientEnd: Color.white),
                destination: AnyView(SettingsView(isLoggedIn: isLoggedIn, onAuthTap: onAuthTap, onFullReset: onFullReset))
            )
        ]
    }

    private func advanceSpotlightProfiles() {
        guard spotlightProfiles.count > 1 else {
            spotlightIndex = 0
            return
        }

        withAnimation(.easeInOut(duration: 0.45)) {
            spotlightIndex = (spotlightIndex + 1) % spotlightProfiles.count
        }
    }

    private var verificationDestination: some View {
        VerificationCenterView(profile: currentUser, onSubmit: onVerificationSubmit, onMarkVerifiedForTesting: onMarkVerifiedForTesting)
    }

    private var footerCard: some View {
        Button {
            showingInfo = true
        } label: {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color(.systemBackground))
                    .frame(width: 40, height: 40)
                    .overlay {
                        Image(systemName: "building.2.crop.circle")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(Color.blue)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Tom's Software 2.0")
                        .font(.subheadline)
                        .foregroundStyle(Color.blue)
                    Text("Datenschutz und Impressum")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "info.circle")
                    .font(.title2)
                    .foregroundStyle(Color.red)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.black, lineWidth: 1.5)
            )
            .shadow(color: Color.gray.opacity(0.2), radius: 3, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }
}

private struct HomeTile: View {
    let title: String
    let subtitle: String
    let icon: String
    let style: HomeDashboardView.TileStyle

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(style.accent)
                    .frame(width: 64, height: 64)

                Image(systemName: icon)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }

            Spacer()

            Image(systemName: "arrow.right")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(style.accent)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [style.gradientStart, style.gradientEnd],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(style.accent.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: style.accent.opacity(0.10), radius: 14, x: 0, y: 8)
    }
}

private struct QuickStatCard: View {
    let title: String
    let value: String
    let caption: String
    let icon: String
    let accent: Color
    let background: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(accent)

            Text(value)
                .font(.title3.weight(.bold))
                .foregroundStyle(.primary)

            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)

            Text(caption)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(accent.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: accent.opacity(0.08), radius: 12, x: 0, y: 6)
    }
}

private struct SpotlightCard: View {
    let profile: UserProfile
    let cardHeight: CGFloat
    @State private var localImage: UIImage?
    @State private var remoteImage: UIImage?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            spotlightImage
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.12), Color.black.opacity(0.70)],
                startPoint: .top,
                endPoint: .bottom
            )
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text("\(profile.firstName.isEmpty ? profile.name : profile.firstName), \(profile.age)")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Text("\(profile.city) · \(profile.heightCm) cm · \(profile.weightKg) kg")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.88))
                Text(profile.searchingFor.isEmpty ? profile.shortDescription : profile.searchingFor)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(2)

                HStack(spacing: 8) {
                    spotlightPill(profile.gender.title)
                    spotlightPill(profile.zodiacSign)
                }
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity)
        .frame(height: cardHeight)
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.75), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.06), radius: 14, x: 0, y: 8)
        .onAppear {
            localImage = LocalProfileStorage().loadFirstImage(for: profile)
            guard localImage == nil,
                  remoteImage == nil,
                  let remoteImageURL = URL(string: profile.remoteImageURL),
                  !profile.remoteImageURL.isEmpty else {
                return
            }

            Task {
                guard let (data, _) = try? await URLSession.shared.data(from: remoteImageURL) else {
                    return
                }

                guard !Task.isCancelled else {
                    return
                }

                if let loadedImage = UIImage(data: data) {
                    await MainActor.run {
                        remoteImage = loadedImage
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var spotlightImage: some View {
        if let localImage {
            SpotlightTopCropImage(uiImage: localImage)
        } else if let remoteImage {
            SpotlightTopCropImage(uiImage: remoteImage)
        } else {
            fallbackArtwork
        }
    }

    private func spotlightPill(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .background(Color.white.opacity(0.18), in: Capsule())
    }

    private var fallbackArtwork: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 1.0, green: 0.62, blue: 0.68), Color(red: 0.47, green: 0.78, blue: 0.88)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(systemName: profile.photoSystemName)
                .resizable()
                .scaledToFit()
                .foregroundStyle(.white.opacity(0.96))
                .padding(28)
        }
    }
}

private struct SpotlightTopCropImage: View {
    let uiImage: UIImage

    var body: some View {
        GeometryReader { proxy in
            let containerSize = proxy.size
            let imageSize = uiImage.size
            let imageAspectRatio = max(imageSize.width / max(imageSize.height, 1), 0.01)
            let containerAspectRatio = max(containerSize.width / max(containerSize.height, 1), 0.01)

            if imageAspectRatio < containerAspectRatio {
                let renderedHeight = containerSize.width / imageAspectRatio

                Image(uiImage: uiImage)
                    .resizable()
                    .frame(width: containerSize.width, height: renderedHeight)
                    .position(x: containerSize.width / 2, y: renderedHeight / 2)
            } else {
                let renderedWidth = containerSize.height * imageAspectRatio

                Image(uiImage: uiImage)
                    .resizable()
                    .frame(width: renderedWidth, height: containerSize.height)
                    .position(x: containerSize.width / 2, y: containerSize.height / 2)
            }
        }
        .clipped()
    }
}

private struct PlaceholderFeatureView: View {
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "clock.badge.questionmark")
                .font(.system(size: 48))
                .foregroundStyle(.teal)
            Text(text)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 20)
            Spacer()
        }
        .padding(.top, 40)
        .navigationTitle(title)
    }
}

private struct LegalInfoSheetView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    legalSection(
                        kicker: "Datenschutz",
                        title: "Freiwillige Angaben und Freigaben",
                        body: [
                            "Die Nutzung von Dating 2.0 HomeStyle erfolgt freiwillig. Angaben in deinem Profil sowie freigegebene Kontaktinformationen werden von dir eigenverantwortlich eingegeben und nur im Rahmen der von dir genutzten App-Funktionen verarbeitet.",
                            "Personenbezogene Daten wie Profilangaben, Nachrichten, Verifizierungsdaten und freiwillig hinterlegte Kontaktinformationen werden ausschliesslich fuer die Bereitstellung der App, die Vermittlung von Kontakten, die technische Sicherheit sowie fuer von dir ausgeloeste Funktionen wie Chat, Verifizierung, Tokenkauf und Kontaktfreigaben verwendet.",
                            "Eine Weitergabe deiner Daten an unbeteiligte Dritte erfolgt nicht. Eine Uebermittlung findet nur statt, wenn sie fuer den technischen Betrieb, fuer eine von dir veranlasste Zahlungsabwicklung, fuer eine von dir bewusst ausgeloeste Kontaktfreigabe oder aufgrund einer gesetzlichen Verpflichtung erforderlich ist.",
                            "Wenn du Kontaktdaten gegenueber anderen Nutzern freigibst, geschieht das bewusst und auf freiwilliger Basis. Ab dem Zeitpunkt der Freigabe kann Tom's Software 2.0 nicht mehr kontrollieren, wie diese Angaben durch den jeweiligen Empfaenger verwendet, gespeichert oder weitergegeben werden. Fuer die Nutzung freiwillig freigegebener Kontaktdaten zwischen Nutzern wird daher, soweit gesetzlich zulaessig, keine Verantwortung uebernommen.",
                            "Du kannst deine Angaben jederzeit in deinem Profil aendern. Bereits bestaetigte Kontaktfreigaben bleiben fuer die beteiligten Nutzer im Archiv sichtbar, damit freigegebene Kontakte jederzeit nachvollziehbar bleiben."
                        ]
                    )

                    legalSection(
                        kicker: "Impressum",
                        title: "Angaben gemaess § 5 DDG",
                        body: [
                            "Thomas Becker, Tom's Software 2.0",
                            "Uhlandstr. 12",
                            "72636 Frickenhausen",
                            "Deutschland",
                            "E-Mail: tbecker5881@gmail.com",
                            "Unternehmensform: Kleingewerbe / Einzelunternehmen",
                            "Handelsregister: kein Eintrag angegeben",
                            "USt-IdNr.: keine angegeben",
                            "Inhaltlich verantwortlich: Thomas Becker"
                        ]
                    )

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Direkte Links")
                            .font(.headline.weight(.bold))
                        Link("Impressum im Web oeffnen", destination: URL(string: "https://app.tobede.com/impressum")!)
                            .font(.subheadline.weight(.semibold))
                        Link("E-Mail schreiben", destination: URL(string: "mailto:tbecker5881@gmail.com")!)
                            .font(.subheadline.weight(.semibold))
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(Color.black.opacity(0.08), lineWidth: 1)
                    )
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Schliessen") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func legalSection(kicker: String, title: String, body: [String]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(kicker.uppercased())
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.blue)
            Text(title)
                .font(.headline.weight(.bold))

            VStack(alignment: .leading, spacing: 10) {
                ForEach(body, id: \.self) { paragraph in
                    Text(paragraph)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.black.opacity(0.08), lineWidth: 1)
        )
    }
}

#Preview {
    HomeDashboardView(currentUser: UserProfile(id: UUID(), name: "Vorschau", age: 30, city: "Hamburg", gender: .male, seekingGender: .female, searchingFor: "Freundschaft", bio: "Vorschauprofil", interests: [], hobbies: [], personalityTraits: [], occupation: "", photoSystemName: "person.crop.square.fill", verificationStatus: .verified, distanceKm: 0), singles: [], isLoggedIn: true, onAuthTap: {}, onFullReset: {}, onEditProfileTap: {}, onVerificationSubmit: { _, _, _, _, _ in nil }, onMarkVerifiedForTesting: { nil }, onRefresh: {})
        .environmentObject(UnlockContactManager())
}
