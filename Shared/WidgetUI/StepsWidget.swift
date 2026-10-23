import SwiftUI
import WidgetKit

struct StepsEntry: TimelineEntry {
    let date: Date
    let snapshot: StepSnapshot
    let goal: Int

    var progress: Double { min(1, Double(snapshot.steps) / Double(max(goal, 1))) }
}

struct StepsProvider: TimelineProvider {
    func placeholder(in context: Context) -> StepsEntry {
        StepsEntry(date: Date(), snapshot: StepSnapshot(day: "", steps: 6_240, distanceMeters: 4_800, source: .local, updatedAt: Date()), goal: Config.defaultGoal)
    }

    func getSnapshot(in context: Context, completion: @escaping (StepsEntry) -> Void) {
        completion(current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StepsEntry>) -> Void) {
        // The app pushes reloads whenever the number changes; this is the fallback refresh.
        completion(Timeline(entries: [current()], policy: .after(Date().addingTimeInterval(15 * 60))))
    }

    private func current() -> StepsEntry {
        StepsEntry(date: Date(), snapshot: StepStore.shared.load(), goal: StepStore.shared.goal)
    }
}

struct StepsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StepsEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: entry.progress) {
                Image(systemName: "figure.walk")
            } currentValueLabel: {
                Text(compact(entry.snapshot.steps))
            }
            .gaugeStyle(.accessoryCircularCapacity)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label("Шаги", systemImage: "figure.walk").font(.caption2)
                Text("\(entry.snapshot.steps)").font(.title2.bold()).minimumScaleFactor(0.6)
                ProgressView(value: entry.progress)
            }
        case .accessoryInline:
            Label("\(entry.snapshot.steps) шагов", systemImage: "figure.walk")
        #if os(watchOS)
        case .accessoryCorner:
            Text("\(entry.snapshot.steps)")
                .widgetLabel { ProgressView(value: entry.progress) }
        #endif
        default:
            VStack(alignment: .leading, spacing: 6) {
                Label("Шаги", systemImage: "figure.walk").font(.caption).foregroundStyle(.secondary)
                Text("\(entry.snapshot.steps)").font(.system(size: 34, weight: .bold, design: .rounded)).minimumScaleFactor(0.5)
                ProgressView(value: entry.progress).tint(.green)
                Text("\(String(format: "%.2f", entry.snapshot.distanceMeters / 1000)) км · цель \(entry.goal)")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    private func compact(_ n: Int) -> String {
        n >= 10_000 ? String(format: "%.1fK", Double(n) / 1000) : "\(n)"
    }
}

struct StepsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Config.widgetKind, provider: StepsProvider()) { entry in
            StepsWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Шаги")
        .description("Шаги за сегодня в реальном времени.")
        .supportedFamilies(Self.families)
    }

    private static var families: [WidgetFamily] {
        #if os(watchOS)
        [.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner]
        #else
        [.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline]
        #endif
    }
}
