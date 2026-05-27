import SwiftUI

struct MainTabView: View {
    private enum AppTab: Hashable {
        case home
        case search
        case chats
        case profile
    }

    let currentUser: UserProfile
    let discoveryProfiles: [UserProfile]
    let isLoggedIn: Bool
    let onAuthTap: () -> Void
    let onFullReset: () -> Void
    let onEditProfileTap: () -> Void
    let onVerificationSubmit: (Data, Data, Data, Data, VerificationPrecheckResult) async -> String?
    let onMarkVerifiedForTesting: () async -> String?
    let onRefresh: () async -> Void

    @EnvironmentObject private var unlockManager: UnlockContactManager
    @State private var selectedTab: AppTab = .home

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeDashboardView(
                currentUser: currentUser,
                singles: discoveryProfiles,
                isLoggedIn: isLoggedIn,
                onAuthTap: onAuthTap,
                onFullReset: onFullReset,
                onEditProfileTap: onEditProfileTap,
                onVerificationSubmit: onVerificationSubmit,
                onMarkVerifiedForTesting: onMarkVerifiedForTesting,
                onRefresh: onRefresh
            )
            .tabItem {
                Label("Home", systemImage: "house.fill")
            }
            .tag(AppTab.home)

            NavigationStack {
                SearchView(
                    profiles: discoveryProfiles,
                    requiredGender: currentUser.seekingGender,
                    currentUserVerificationStatus: currentUser.verificationStatus
                )
            }
            .tabItem {
                Label("Suche", systemImage: "safari.fill")
            }
            .tag(AppTab.search)

            NavigationStack {
                UnlockedChatsView(profiles: discoveryProfiles)
            }
            .tabItem {
                Label("Chats", systemImage: "bubble.left.and.bubble.right.fill")
            }
            .badge(unlockManager.unreadChatCount > 0 ? String(unlockManager.unreadChatCount) : nil)
            .tag(AppTab.chats)

            NavigationStack {
                MyProfileView(profile: currentUser, onEditTap: onEditProfileTap, onVerificationSubmit: onVerificationSubmit, onMarkVerifiedForTesting: onMarkVerifiedForTesting)
            }
            .tabItem {
                Label("Profil", systemImage: "person.crop.circle.fill")
            }
            .tag(AppTab.profile)
        }
        .tint(Color(red: 0.90, green: 0.22, blue: 0.38))
    }
}

#Preview {
    MainTabView(currentUser: UserProfile(id: UUID(), name: "Vorschau", age: 30, city: "Hamburg", gender: .male, seekingGender: .female, searchingFor: "Freundschaft", bio: "Vorschauprofil", interests: [], hobbies: [], personalityTraits: [], occupation: "", photoSystemName: "person.crop.square.fill", verificationStatus: .verified, distanceKm: 0), discoveryProfiles: [], isLoggedIn: true, onAuthTap: {}, onFullReset: {}, onEditProfileTap: {}, onVerificationSubmit: { _, _, _, _, _ in nil }, onMarkVerifiedForTesting: { nil }, onRefresh: {})
        .environmentObject(UnlockContactManager())
}
