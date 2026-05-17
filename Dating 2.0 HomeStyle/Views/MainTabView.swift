import SwiftUI

struct MainTabView: View {
    let currentUser: UserProfile
    let isLoggedIn: Bool
    let onAuthTap: () -> Void
    let onEditProfileTap: () -> Void

    var body: some View {
        HomeDashboardView(
            currentUser: currentUser,
            singles: MockProfiles.singles,
            isLoggedIn: isLoggedIn,
            onAuthTap: onAuthTap,
            onEditProfileTap: onEditProfileTap
        )
    }
}

#Preview {
    MainTabView(currentUser: MockProfiles.currentUser, isLoggedIn: true, onAuthTap: {}, onEditProfileTap: {})
        .environmentObject(UnlockContactManager())
}
