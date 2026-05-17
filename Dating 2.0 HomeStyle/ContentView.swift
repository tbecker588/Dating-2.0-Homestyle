import SwiftUI

struct ContentView: View {
    @StateObject private var appViewModel = AppViewModel()
    @State private var showingAuthSheet = false
    @State private var showingProfileSetup = false
    @State private var showingProfileEdit = false

    var body: some View {
        MainTabView(
            currentUser: appViewModel.currentUser ?? MockProfiles.currentUser,
            isLoggedIn: appViewModel.isLoggedIn
        ) {
            showingAuthSheet = true
        } onEditProfileTap: {
            showingProfileEdit = true
        }
        .sheet(isPresented: $showingAuthSheet) {
            LoginView(
                hasRegisteredAccount: appViewModel.hasRegisteredAccount,
                onLogin: { email, password in
                    appViewModel.login(email: email, password: password)
                },
                onRegister: { email, password in
                    let result = appViewModel.registerAccount(email: email, password: password)
                    if result == nil {
                        showingProfileSetup = true
                    }
                    return result
                }
            )
        }
        .sheet(isPresented: $showingProfileSetup) {
            ProfileSetupView(
                prefilledEmail: appViewModel.registrationEmail,
                prefilledProfile: appViewModel.currentUser
            ) { profile, imageDatas in
                appViewModel.completeProfileSetup(profile: profile, imageDatas: imageDatas)
                showingProfileSetup = false
            }
        }
        .sheet(isPresented: $showingProfileEdit) {
            NavigationStack {
                EditProfileView(profile: appViewModel.currentUser ?? MockProfiles.currentUser) { profile in
                    appViewModel.updateEditableProfile(profile: profile, imageDatas: [])
                    showingProfileEdit = false
                }
            }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(UnlockContactManager())
}
