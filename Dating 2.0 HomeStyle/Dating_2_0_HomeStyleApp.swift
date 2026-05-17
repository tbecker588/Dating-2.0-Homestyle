//
//  Dating_2_0_HomeStyleApp.swift
//  Dating 2.0 HomeStyle
//
//  Created by Thomas Becker on 17.05.26.
//

import SwiftUI
import SwiftData

@main
struct Dating_2_0_HomeStyleApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Item.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
