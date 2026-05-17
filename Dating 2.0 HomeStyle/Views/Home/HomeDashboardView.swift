import SwiftUI

struct HomeDashboardView: View {
    let currentUser: UserProfile
    let singles: [UserProfile]
    let isLoggedIn: Bool
    let onAuthTap: () -> Void
    let onEditProfileTap: () -> Void

    @State private var showingArchive = false
    @State private var showingTrash = false
    @State private var showingInfo = false

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topBar

                ScrollView {
                    VStack(spacing: 16) {
                        serverChip

                        if !isLoggedIn {
                            Text("Bitte zuerst oben die Anmeldekachel druecken und registrieren oder mit Zugangsdaten anmelden.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        LazyVGrid(columns: columns, spacing: 14) {
                            NavigationLink {
                                SearchView(profiles: singles)
                            } label: {
                                HomeTile(
                                    title: "Singles",
                                    icon: "heart.text.square.fill",
                                    iconBackground: .blue,
                                    titleColor: .red
                                )
                            }
                            .buttonStyle(.plain)

                            NavigationLink {
                                UnlockedChatsView(profiles: singles)
                            } label: {
                                HomeTile(
                                    title: "Chats",
                                    icon: "message.fill",
                                    iconBackground: .red,
                                    titleColor: .blue
                                )
                            }
                            .buttonStyle(.plain)

                            NavigationLink {
                                MyProfileView(profile: currentUser, onEditTap: onEditProfileTap)
                            } label: {
                                HomeTile(
                                    title: "Mein Profil",
                                    icon: "person.crop.circle.fill",
                                    iconBackground: .blue,
                                    titleColor: .red
                                )
                            }
                            .buttonStyle(.plain)

                            NavigationLink {
                                PlaceholderFeatureView(
                                    title: "Verifizierung",
                                    text: "Hier wird spaeter der Verifizierungsprozess eingebunden."
                                )
                            } label: {
                                HomeTile(
                                    title: "Verifizierung",
                                    icon: "checkmark.shield.fill",
                                    iconBackground: .red,
                                    titleColor: .blue
                                )
                            }
                            .buttonStyle(.plain)

                            NavigationLink {
                                PlaceholderFeatureView(
                                    title: "Sicherheit",
                                    text: "Melden, blockieren und Fairness-Regeln folgen hier."
                                )
                            } label: {
                                HomeTile(
                                    title: "Sicherheit",
                                    icon: "hand.raised.fill",
                                    iconBackground: .blue,
                                    titleColor: .red
                                )
                            }
                            .buttonStyle(.plain)

                            NavigationLink {
                                PlaceholderFeatureView(
                                    title: "Einstellungen",
                                    text: "Benachrichtigungen, Datenschutz und Kontoeinstellungen folgen hier."
                                )
                            } label: {
                                HomeTile(
                                    title: "Einstellungen",
                                    icon: "gearshape.fill",
                                    iconBackground: .red,
                                    titleColor: .blue
                                )
                            }
                            .buttonStyle(.plain)
                        }
                        .allowsHitTesting(isLoggedIn)
                        .opacity(isLoggedIn ? 1 : 0.45)

                        footerCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
            }
            .background(Color(.systemGray6))
            .navigationBarHidden(true)
            .sheet(isPresented: $showingArchive) {
                PlaceholderFeatureView(title: "Archiv", text: "Archiv wird hier geoeffnet.")
            }
            .sheet(isPresented: $showingTrash) {
                PlaceholderFeatureView(title: "Papierkorb", text: "Papierkorb wird hier geoeffnet.")
            }
            .sheet(isPresented: $showingInfo) {
                PlaceholderFeatureView(title: "Info", text: "Tom's Software 2.0 - Alle Rechte vorbehalten.")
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
                    .font(.system(size: 13, weight: .semibold))
                VStack(alignment: .leading, spacing: 2) {
                    Text(isLoggedIn ? "Angemeldet" : "Anmeldekachel")
                        .font(.caption.weight(.semibold))
                    Text(isLoggedIn ? "\(currentUser.name) • Daten lokal auf dem Geraet" : "Nicht angemeldet - tippen zum Anmelden oder Registrieren")
                        .font(.caption2)
                }
                Spacer(minLength: 6)
                Image(systemName: isLoggedIn ? "person.crop.circle.badge.checkmark" : "chevron.right")
                    .font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(isLoggedIn ? Color.green : Color.blue)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background((isLoggedIn ? Color.green : Color.blue).opacity(0.10), in: Capsule())
            .overlay(
                Capsule()
                    .stroke((isLoggedIn ? Color.green : Color.blue).opacity(0.25), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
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
                    Text("© 2026 Alle Rechte vorbehalten")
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
    let icon: String
    let iconBackground: Color
    let titleColor: Color

    var body: some View {
        GeometryReader { geo in
            VStack {
                Image(systemName: icon)
                    .font(.system(size: 42))
                    .foregroundColor(.white)
                    .frame(width: min(geo.size.width * 0.5, 80), height: min(geo.size.width * 0.5, 80))
                    .background(
                        RoundedRectangle(cornerRadius: 15)
                            .fill(iconBackground)
                    )
                    .padding(.top, 15)

                Text(title)
                    .font(.headline)
                    .foregroundColor(titleColor)
                    .padding(.bottom, 15)
                    .padding(.horizontal, 10)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(Color(.systemBackground))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.black, lineWidth: 1.5)
            )
            .cornerRadius(12)
        }
        .aspectRatio(1.0, contentMode: .fit)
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

#Preview {
    HomeDashboardView(currentUser: MockProfiles.currentUser, singles: MockProfiles.singles, isLoggedIn: true, onAuthTap: {}, onEditProfileTap: {})
        .environmentObject(UnlockContactManager())
}
