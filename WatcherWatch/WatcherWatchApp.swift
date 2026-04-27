import SwiftUI

@main
struct WatcherWatchApp: App {
    @State private var session = SafetySession()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(session)
                .onAppear { session.activatePhoneSession() }
        }
    }
}
