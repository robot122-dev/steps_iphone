import Foundation

enum Config {
    static let bundlePrefix = "com.example.stepsgateway"

    /// iPhone app + iPhone widget share one group, Watch app + Watch widget share another
    /// (app groups are not shared between the two devices).
    #if os(watchOS)
    static let appGroup = "group.com.example.stepsgateway.watch"
    #else
    static let appGroup = "group.com.example.stepsgateway"
    #endif

    static let widgetKind = "StepsWidget"
    static let defaultGoal = 10_000
}
