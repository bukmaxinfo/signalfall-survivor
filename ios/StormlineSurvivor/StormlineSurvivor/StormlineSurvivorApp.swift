import SwiftUI

@main
struct StormlineSurvivorApp: App {
    init() {
        FirebaseFoundation.configure()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
