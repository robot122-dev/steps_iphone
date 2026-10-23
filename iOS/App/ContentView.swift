import SwiftUI

struct ContentView: View {
    @StateObject private var tracker = StepTracker.shared
    @StateObject private var link = Connectivity.shared

    var body: some View {
        let snap = tracker.snapshot
        let progress = min(1, Double(snap.steps) / Double(max(tracker.goal, 1)))

        NavigationStack {
            List {
                Section {
                    VStack(spacing: 12) {
                        ZStack {
                            Circle().stroke(.quaternary, lineWidth: 16)
                            Circle()
                                .trim(from: 0, to: progress)
                                .stroke(.green, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .animation(.easeOut, value: progress)
                            VStack {
                                Text("\(snap.steps)")
                                    .font(.system(size: 48, weight: .bold, design: .rounded))
                                    .contentTransition(.numericText())
                                Text("шагов сегодня").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        .frame(width: 220, height: 220)
                        .padding(.vertical, 8)

                        Text(String(format: "%.2f км", snap.distanceMeters / 1000))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }

                Section("Источник и связь") {
                    row("Последний источник", sourceName(snap.source))
                    row("Обновлено", snap.updatedAt.formatted(date: .omitted, time: .standard))
                    row("Apple Watch", link.statusText)
                    if !tracker.pedometerAvailable {
                        Text("Шагомер на этом устройстве недоступен").foregroundStyle(.orange)
                    }
                }

                Section("Цель") {
                    Stepper("\(tracker.goal) шагов", value: Binding(get: { tracker.goal }, set: { tracker.goal = $0 }), in: 1_000...50_000, step: 500)
                }

                Section {
                    Button("Синхронизировать сейчас") { tracker.refresh() }
                } footer: {
                    Text("Приложение объединяет живой шагомер iPhone, данные «Здоровья» и живые данные с часов. Для точности держите разрешения на «Здоровье» и «Движение и фитнес» включёнными.")
                }
            }
            .navigationTitle("Шаги")
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
        }
    }

    private func sourceName(_ s: StepSnapshot.Source) -> String {
        switch s {
        case .phone: return "Шагомер iPhone"
        case .watch: return "Apple Watch"
        case .health: return "Здоровье"
        }
    }
}
