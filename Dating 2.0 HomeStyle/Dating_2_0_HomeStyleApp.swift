import SwiftUI

@main
struct Dating_2_0_HomeStyleApp: App {
    @StateObject private var unlockManager = UnlockContactManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(unlockManager)
        }
    }
}
