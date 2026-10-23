import SwiftUI

@main
struct StepsGatewayApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Must run on every launch, including background relaunches
        // (HealthKit background delivery, WatchConnectivity wake-ups).
        StepTracker.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { StepTracker.shared.refresh() }
        }
    }
}
