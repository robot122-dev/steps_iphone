import Foundation
import WatchConnectivity

/// Two-way iPhone <-> Apple Watch channel. Both sides run the same code.
///
/// Three transports are used together, each for what it is good at:
/// - `sendMessage`: instant delivery while both apps are reachable (real-time path)
/// - `updateApplicationContext`: latest state, delivered when the other side wakes up
/// - `transferCurrentComplicationUserInfo` (iPhone -> Watch): wakes the Watch app in the
///   background so the complication gets fresh data (limited to ~50/day by the system)
final class Connectivity: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = Connectivity()

    @Published private(set) var isReachable = false
    @Published private(set) var statusText = "Нет связи"

    /// Called (on an arbitrary queue) with every snapshot received from the counterpart.
    var onSnapshot: ((StepSnapshot) -> Void)?
    /// Called when the session becomes active or reachable, so the owner can push its state.
    var onReady: (() -> Void)?

    private var lastContext = Date.distantPast
    private var lastComplication = Date.distantPast
    private let payloadKey = "snapshot"

    func activate() {
        guard WCSession.isSupported() else { return }
        let s = WCSession.default
        s.delegate = self
        s.activate()
    }

    func send(_ snapshot: StepSnapshot, force: Bool = false) {
        let s = WCSession.default
        guard WCSession.isSupported(), s.activationState == .activated,
              let data = try? JSONEncoder().encode(snapshot) else { return }
        let payload: [String: Any] = [payloadKey: data]
        let now = Date()

        if s.isReachable {
            s.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        }

        if force || now.timeIntervalSince(lastContext) > 5 {
            try? s.updateApplicationContext(payload)
            lastContext = now
        }

        #if os(iOS)
        if s.isPaired, s.isWatchAppInstalled, s.isComplicationEnabled,
           force || now.timeIntervalSince(lastComplication) > 15 * 60 {
            s.transferCurrentComplicationUserInfo(payload)
            lastComplication = now
        }
        #endif
    }

    // MARK: - WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        updateStatus(session)
        if activationState == .activated { onReady?() }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        updateStatus(session)
        if session.isReachable { onReady?() }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { handle(message) }
    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) { handle(applicationContext) }
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) { handle(userInfo) }

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    func sessionWatchStateDidChange(_ session: WCSession) { updateStatus(session) }
    #endif

    // MARK: - Private

    private func handle(_ dict: [String: Any]) {
        guard let data = dict[payloadKey] as? Data,
              let snap = try? JSONDecoder().decode(StepSnapshot.self, from: data) else { return }
        onSnapshot?(snap)
    }

    private func updateStatus(_ s: WCSession) {
        let text: String
        #if os(iOS)
        if !s.isPaired { text = "Часы не подключены" }
        else if !s.isWatchAppInstalled { text = "Приложение не установлено на часах" }
        else { text = s.isReachable ? "На связи (реальное время)" : "Часы не активны, данные придут позже" }
        #else
        text = s.isReachable ? "На связи (реальное время)" : "iPhone не активен, данные придут позже"
        #endif
        DispatchQueue.main.async {
            self.isReachable = s.isReachable
            self.statusText = text
        }
    }
}
