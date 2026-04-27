import SwiftUI

@main
struct WatcherApp: App {
    @State private var phoneSession = PhoneSession()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(phoneSession)
                .onAppear { phoneSession.activate() }
        }
    }
}
