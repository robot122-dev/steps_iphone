import SwiftUI

@main
struct StepsWatchApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        StepTracker.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            WatchContentView()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { StepTracker.shared.refresh() }
        }
        // Lets the system wake the app to deliver iPhone data even when it is not on screen.
        .backgroundTask(.watchConnectivity) { }
    }
}
