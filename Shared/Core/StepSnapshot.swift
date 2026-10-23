import Foundation

/// Today's step total as seen by one device (or by HealthKit), exchanged between iPhone and Watch.
struct StepSnapshot: Codable, Equatable {
    enum Source: String, Codable {
        case phone      // iPhone motion coprocessor (CMPedometer)
        case watch      // Apple Watch motion coprocessor (CMPedometer)
        case health     // HealthKit total, already de-duplicated across all sources

        static var local: Source {
            #if os(watchOS)
            return .watch
            #else
            return .phone
            #endif
        }
    }

    var day: String
    var steps: Int
    var distanceMeters: Double
    var source: Source
    var updatedAt: Date

    static func dayKey(for date: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func empty(at date: Date = Date()) -> StepSnapshot {
        StepSnapshot(day: dayKey(for: date), steps: 0, distanceMeters: 0, source: .local, updatedAt: date)
    }
}
