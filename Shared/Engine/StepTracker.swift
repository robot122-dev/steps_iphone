import Foundation
import HealthKit
import CoreMotion
import WidgetKit

/// Collects steps from three independent live sources and merges them (see `StepStore`):
///
/// 1. `CMPedometer` on this device: real-time, no Health sync delay, this device's own steps.
/// 2. HealthKit (observer query + statistics): total across iPhone + Watch, de-duplicated by
///    HealthKit itself, but only as fresh as Health's own sync.
/// 3. The counterpart device over WatchConnectivity: its own real-time number.
@MainActor
final class StepTracker: ObservableObject {
    static let shared = StepTracker()

    @Published private(set) var snapshot = StepStore.shared.load()
    @Published private(set) var pedometerAvailable = CMPedometer.isStepCountingAvailable()

    private nonisolated let health = HKHealthStore()
    private nonisolated let stepType = HKQuantityType(.stepCount)
    private nonisolated let distanceType = HKQuantityType(.distanceWalkingRunning)
    private let pedometer = CMPedometer()
    private let store = StepStore.shared
    private let connectivity = Connectivity.shared

    private var started = false
    private var pedometerDay = ""
    private var timer: Timer?
    private var lastWidgetReload = Date.distantPast
    private var widgetDirty = false

    var goal: Int {
        get { store.goal }
        set { store.goal = newValue; reloadWidgets(force: true); objectWillChange.send() }
    }

    /// Call as early as possible (App.init) – HealthKit background delivery and
    /// WatchConnectivity background wake-ups relaunch the app and need these observers in place.
    func start() {
        guard !started else { return }
        started = true

        connectivity.onSnapshot = { [weak self] snap in
            Task { @MainActor in self?.apply(snap, fromRemote: true) }
        }
        connectivity.onReady = { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.connectivity.send(self.snapshot, force: true)
            }
        }
        connectivity.activate()

        startPedometer()
        Task { await setupHealth() }

        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    /// Pull everything now (app became active, user tapped "sync").
    func refresh() {
        tick()
        connectivity.send(snapshot, force: true)
    }

    // MARK: - Merge + fan-out

    private func apply(_ incoming: StepSnapshot, fromRemote: Bool = false) {
        guard let merged = store.merge(incoming) else { return }
        snapshot = merged
        reloadWidgets()
        if !fromRemote { connectivity.send(merged) }
    }

    private func reloadWidgets(force: Bool = false) {
        if force || Date().timeIntervalSince(lastWidgetReload) > 10 {
            WidgetCenter.shared.reloadAllTimelines()
            lastWidgetReload = Date()
            widgetDirty = false
        } else {
            widgetDirty = true // flushed by the next tick
        }
    }

    private func tick() {
        if StepSnapshot.dayKey() != pedometerDay {
            startPedometer() // midnight rollover
            snapshot = store.load()
            reloadWidgets(force: true)
        }
        if widgetDirty { reloadWidgets() }
        Task { await refreshHealth() }
    }

    // MARK: - CMPedometer (real-time, local device)

    private func startPedometer() {
        guard CMPedometer.isStepCountingAvailable() else { return }
        pedometer.stopUpdates()
        let now = Date()
        let day = StepSnapshot.dayKey(for: now)
        pedometerDay = day
        pedometer.startUpdates(from: Calendar.current.startOfDay(for: now)) { [weak self] data, _ in
            guard let data else { return }
            let snap = StepSnapshot(
                day: day,
                steps: data.numberOfSteps.intValue,
                distanceMeters: data.distance?.doubleValue ?? 0,
                source: .local,
                updatedAt: data.endDate
            )
            Task { @MainActor in self?.apply(snap) }
        }
    }

    // MARK: - HealthKit (total across devices)

    private func setupHealth() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        do {
            try await health.requestAuthorization(toShare: [], read: [stepType, distanceType])
        } catch {
            return
        }

        let observer = HKObserverQuery(sampleType: stepType, predicate: nil) { [weak self] _, completion, _ in
            Task {
                await self?.refreshHealth()
                completion()
            }
        }
        health.execute(observer)
        health.enableBackgroundDelivery(for: stepType, frequency: .immediate) { _, _ in }

        await refreshHealth()
    }

    private func refreshHealth() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let now = Date()
        let start = Calendar.current.startOfDay(for: now)
        async let steps = cumulativeSum(stepType, unit: .count(), since: start)
        async let meters = cumulativeSum(distanceType, unit: .meter(), since: start)
        let (s, m) = await (steps, meters)
        apply(StepSnapshot(
            day: StepSnapshot.dayKey(for: now),
            steps: Int(s.rounded()),
            distanceMeters: m,
            source: .health,
            updatedAt: Date()
        ))
    }

    private nonisolated func cumulativeSum(_ type: HKQuantityType, unit: HKUnit, since start: Date) async -> Double {
        await withCheckedContinuation { cont in
            let predicate = HKQuery.predicateForSamples(withStart: start, end: nil, options: .strictStartDate)
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, _ in
                cont.resume(returning: stats?.sumQuantity()?.doubleValue(for: unit) ?? 0)
            }
            health.execute(query)
        }
    }
}
