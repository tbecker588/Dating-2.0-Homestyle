import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var unlockManager: UnlockContactManager
    @StateObject private var appViewModel = AppViewModel()
    @State private var showingAuthSheet = false
    @State private var showingProfileSetup = false
    @State private var showingProfileEdit = false

    private var displayedCurrentUser: UserProfile {
        if let currentUser = appViewModel.currentUser {
            return currentUser
        }

        if appViewModel.isLoggedIn {
            return UserProfile(
                id: UUID(),
                name: "Profil wird geladen",
                age: 0,
                city: "Bitte Profil vervollstaendigen",
                gender: .male,
                seekingGender: .female,
                searchingFor: "",
                bio: appViewModel.currentUserLoadError ?? "Dein Profil konnte noch nicht aus PocketBase geladen werden.",
                interests: [],
                hobbies: [],
                personalityTraits: [],
                occupation: "",
                photoSystemName: "person.crop.square.fill",
                verificationStatus: .pending,
                distanceKm: 0
            )
        }

        return UserProfile(
            id: UUID(),
            name: "Nicht eingeloggt",
            age: 0,
            city: "Bitte anmelden",
            gender: .male,
            seekingGender: .female,
            searchingFor: "",
            bio: "Melde dich an, um Profile vom Server zu laden.",
            interests: [],
            hobbies: [],
            personalityTraits: [],
            occupation: "",
            photoSystemName: "person.crop.square.fill",
            verificationStatus: .unverified,
            distanceKm: 0
        )
    }

    var body: some View {
        MainTabView(
            currentUser: displayedCurrentUser,
            discoveryProfiles: appViewModel.discoveryProfiles,
            isLoggedIn: appViewModel.isLoggedIn,
            onAuthTap: {
                if appViewModel.isLoggedIn {
                    appViewModel.logout()
                } else {
                    showingAuthSheet = true
                }
            },
            onFullReset: {
                appViewModel.resetLocalAppState()
                unlockManager.resetLocalState()
            },
            onEditProfileTap: {
                showingProfileEdit = true
            },
            onVerificationSubmit: { frontData, backData, hologramData, selfieData, precheckResult in
                await appViewModel.submitVerificationDocuments(
                    frontData: frontData,
                    backData: backData,
                    hologramData: hologramData,
                    selfieData: selfieData,
                    precheckResult: precheckResult
                )
            },
            onMarkVerifiedForTesting: {
                await appViewModel.markCurrentUserVerifiedForTesting()
            },
            onRefresh: {
                await appViewModel.refreshFromServer()
                await unlockManager.refreshStateFromCurrentSession()
            }
        )
        .id(appViewModel.rootViewResetID)
        .sheet(isPresented: $showingAuthSheet) {
            LoginView(
                hasRegisteredAccount: appViewModel.hasRegisteredAccount,
                onLogin: { email, password in
                    await appViewModel.login(email: email, password: password)
                },
                onRegister: { email, password in
                    let result = await appViewModel.registerAccount(email: email, password: password)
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
            } onSaveImages: { _ in
            }
        }
        .sheet(isPresented: $showingProfileEdit) {
            NavigationStack {
                ProfileSetupView(prefilledProfile: displayedCurrentUser) { profile, imageDatas in
                    appViewModel.updateEditableProfile(profile: profile, imageDatas: imageDatas)
                    showingProfileEdit = false
                } onSaveImages: { imageDatas in
                    appViewModel.updateProfileImages(imageDatas: imageDatas)
                    showingProfileEdit = false
                }
            }
        }
        .task {
            await appViewModel.refreshFromServer()
            await unlockManager.refreshStateFromCurrentSession()
        }
        .onChange(of: appViewModel.isLoggedIn) { _, _ in
            Task {
                await appViewModel.refreshFromServer()
                await unlockManager.refreshStateFromCurrentSession()
            }
        }
        .onChange(of: appViewModel.currentUser?.id) { _, _ in
            Task {
                await unlockManager.refreshStateFromCurrentSession()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else {
                return
            }

            Task {
                await appViewModel.refreshFromServer()
                await unlockManager.refreshStateFromCurrentSession()
            }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(UnlockContactManager())
}
