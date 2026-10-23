import SwiftUI

struct WatchContentView: View {
    @StateObject private var tracker = StepTracker.shared
    @StateObject private var link = Connectivity.shared

    var body: some View {
        let snap = tracker.snapshot
        let progress = min(1, Double(snap.steps) / Double(max(tracker.goal, 1)))

        VStack(spacing: 6) {
            ZStack {
                Circle().stroke(.quaternary, lineWidth: 8)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(.green, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut, value: progress)
                VStack(spacing: 0) {
                    Text("\(snap.steps)")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                    Text("шагов").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 110, height: 110)

            HStack(spacing: 4) {
                Circle().fill(link.isReachable ? .green : .orange).frame(width: 6, height: 6)
                Text(String(format: "%.2f км", snap.distanceMeters / 1000))
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal)
    }
}
