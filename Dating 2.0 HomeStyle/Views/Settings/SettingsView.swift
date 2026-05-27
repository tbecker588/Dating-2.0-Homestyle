import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var unlockManager: UnlockContactManager
    @State private var showingResetConfirmation = false
    @State private var tokenPurchaseMessage = ""

    @AppStorage("settings.profileVisible") private var profileVisible = true
    @AppStorage("settings.notificationsEnabled") private var notificationsEnabled = true
    @AppStorage("settings.newMessagesNotifications") private var newMessagesNotifications = true
    @AppStorage("settings.contactApprovalNotifications") private var contactApprovalNotifications = true
    @AppStorage("settings.saveSearchFilters") private var saveSearchFilters = true
    @AppStorage("settings.preferVerifiedProfiles") private var preferVerifiedProfiles = false

    let isLoggedIn: Bool
    let onAuthTap: () -> Void
    let onFullReset: () -> Void

    var body: some View {
        List {
            Section("Konto") {
                settingsRow(icon: "person.crop.circle.fill", tint: .pink, title: isLoggedIn ? "Konto verbunden" : "Nicht eingeloggt", subtitle: isLoggedIn ? "Du kannst dich hier auch direkt ausloggen." : "Melde dich an, um dein Profil zu verwalten.")

                Button(isLoggedIn ? "Ausloggen" : "Einloggen") {
                    onAuthTap()
                }
                .foregroundStyle(isLoggedIn ? .red : .teal)

                Button("Passwort aendern") {}
                    .foregroundStyle(.primary)

                Button("Account loeschen") {}
                    .foregroundStyle(.red)
            }

            Section("App zurücksetzen") {
                settingsRow(icon: "arrow.counterclockwise.circle.fill", tint: .red, title: "Lokalen App-Zustand loeschen", subtitle: "Entfernt Login, Chat-Zustaende, Kontaktdaten-Cache, Profilbilder und Verifizierungsdateien auf diesem Geraet.")

                Button("App auf diesem Geraet komplett zuruecksetzen", role: .destructive) {
                    showingResetConfirmation = true
                }
            }

            Section("Datenschutz") {
                Toggle("Profil sichtbar", isOn: $profileVisible)
                settingsRow(icon: "location.fill", tint: .blue, title: "Standort & Distanz", subtitle: "Die Distanz wird fuer Match-Vorschlaege verwendet.")
                settingsRow(icon: "hand.raised.fill", tint: .orange, title: "Datenschutzhinweise", subtitle: "Private Daten bleiben bis zur Kontaktfreigabe verborgen.")
            }

            Section("Benachrichtigungen") {
                Toggle("Benachrichtigungen aktiv", isOn: $notificationsEnabled)
                Toggle("Neue Nachrichten", isOn: $newMessagesNotifications)
                    .disabled(!notificationsEnabled)
                Toggle("Kontaktfreigaben & Antworten", isOn: $contactApprovalNotifications)
                    .disabled(!notificationsEnabled)
            }

            Section("Matching & Suche") {
                Toggle("Filter speichern", isOn: $saveSearchFilters)
                Toggle("Verifizierte Profile bevorzugen", isOn: $preferVerifiedProfiles)
                settingsRow(icon: "heart.text.square.fill", tint: .pink, title: "Sichtbare Profildaten", subtitle: "Andere sehen nur deine oeffentlichen Daten, bis eine Kontaktfreigabe bestaetigt wurde.")
            }

            Section("Token & Freigaben") {
                settingsRow(icon: "seal.fill", tint: .pink, title: "Token-Guthaben", subtitle: "\(unlockManager.tokenBalance) Token verfuegbar")
                settingsRow(icon: "bubble.left.and.bubble.right.fill", tint: .teal, title: "Chat", subtitle: "Ein neuer Chat kostet 2 Token.")
                settingsRow(icon: "person.crop.circle.badge.checkmark", tint: .orange, title: "Kontaktanfrage", subtitle: "Beim Absenden einer Kontaktanfrage wird 1 Token reserviert. Bei Ablehnung soll dieser Token wieder frei werden.")
                settingsRow(icon: "tray.and.arrow.down.fill", tint: .blue, title: "Offene Antworten", subtitle: "\(unlockManager.pendingIncomingContacts.count) eingehende Kontaktanfragen warten auf dich.")

                Button(unlockManager.isPurchasingTokenPack ? "Kauf wird verarbeitet..." : "10 Token fuer 5,00 EUR kaufen") {
                    Task {
                        switch await unlockManager.purchaseTokenPack() {
                        case .purchased(let grantedTokens):
                            let amount = grantedTokens > 0 ? grantedTokens : 10
                            tokenPurchaseMessage = "\(amount) Token wurden ueber Apple In-App-Kauf gutgeschrieben."
                        case .pending:
                            tokenPurchaseMessage = "Der Kauf wartet noch auf Apple-Bestaetigung."
                        case .cancelled:
                            tokenPurchaseMessage = "Der Kauf wurde abgebrochen."
                        case .failed(let message):
                            tokenPurchaseMessage = message
                        }
                    }
                }
                .foregroundStyle(.teal)
                .disabled(unlockManager.isPurchasingTokenPack)

                if !tokenPurchaseMessage.isEmpty {
                    Text(tokenPurchaseMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Sicherheit") {
                settingsRow(icon: "hand.raised.fill", tint: .orange, title: "Blockierte Nutzer", subtitle: "Noch keine blockierten Profile")
                settingsRow(icon: "exclamationmark.shield.fill", tint: .red, title: "Meldungen", subtitle: "Melden und Fairness-Regeln folgen hier spaeter.")
            }

            Section("Hilfe") {
                settingsRow(icon: "questionmark.circle.fill", tint: .blue, title: "FAQ & Support", subtitle: "Hilfe, Kontakt und rechtliche Infos")
                settingsRow(icon: "info.circle.fill", tint: .gray, title: "App-Version", subtitle: "Dating 2.0 HomeStyle 1.0")
            }
        }
        .navigationTitle("Einstellungen")
        .scrollContentBackground(.hidden)
        .background(
            LinearGradient(
                colors: [Color(red: 1.0, green: 0.98, blue: 0.97), Color(red: 0.97, green: 0.98, blue: 1.0)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
        .confirmationDialog("App auf diesem Geraet komplett zuruecksetzen?", isPresented: $showingResetConfirmation, titleVisibility: .visible) {
            Button("Komplett zuruecksetzen", role: .destructive) {
                onFullReset()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Dabei werden alle lokalen Daten auf diesem Geraet geloescht. Serverdaten in PocketBase bleiben erhalten.")
        }
    }

    private func settingsRow(icon: String, tint: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(tint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    NavigationStack {
        SettingsView(isLoggedIn: true, onAuthTap: {}, onFullReset: {})
            .environmentObject(UnlockContactManager())
    }
}