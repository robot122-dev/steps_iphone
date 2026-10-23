import Foundation

/// Persists the latest merged snapshot in the app group so widgets can read it.
///
/// Merge rule: steps only grow within a day, so for the same day the larger total wins.
/// This makes merging commutative and idempotent, which is what we need when the same
/// number can arrive via HealthKit, the local pedometer and WatchConnectivity.
final class StepStore {
    static let shared = StepStore()

    private let defaults = UserDefaults(suiteName: Config.appGroup) ?? .standard
    private let snapshotKey = "snapshot"
    private let goalKey = "goal"
    private let lock = NSLock()

    var goal: Int {
        get {
            let v = defaults.integer(forKey: goalKey)
            return v > 0 ? v : Config.defaultGoal
        }
        set { defaults.set(newValue, forKey: goalKey) }
    }

    func load() -> StepSnapshot {
        lock.lock(); defer { lock.unlock() }
        return loadLocked()
    }

    /// Returns the new snapshot if `incoming` changed the stored value, nil otherwise.
    @discardableResult
    func merge(_ incoming: StepSnapshot) -> StepSnapshot? {
        lock.lock(); defer { lock.unlock() }
        let current = loadLocked()

        let result: StepSnapshot
        if incoming.day == current.day {
            guard incoming.steps > current.steps
                    || (incoming.steps == current.steps && incoming.distanceMeters > current.distanceMeters)
            else { return nil }
            result = StepSnapshot(
                day: current.day,
                steps: max(incoming.steps, current.steps),
                distanceMeters: max(incoming.distanceMeters, current.distanceMeters),
                source: incoming.steps >= current.steps ? incoming.source : current.source,
                updatedAt: incoming.updatedAt
            )
        } else if incoming.day > current.day {
            result = incoming
        } else {
            return nil // stale data from a previous day
        }

        if let data = try? JSONEncoder().encode(result) {
            defaults.set(data, forKey: snapshotKey)
        }
        return result
    }

    private func loadLocked() -> StepSnapshot {
        if let data = defaults.data(forKey: snapshotKey),
           let snap = try? JSONDecoder().decode(StepSnapshot.self, from: data),
           snap.day == StepSnapshot.dayKey() {
            return snap
        }
        return .empty()
    }
}
