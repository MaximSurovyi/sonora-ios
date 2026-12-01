import SwiftUI
import LocalAuthentication

/// Необязательная блокировка приложения Face ID / Touch ID / паролем устройства.
final class AppLock: ObservableObject {
    @Published var locked = false
    private var backgroundedAt: Date?

    static var enabled: Bool { UserDefaults.standard.bool(forKey: "appLock") }
    static func setEnabled(_ on: Bool) { UserDefaults.standard.set(on, forKey: "appLock") }

    init() {
        if AppLock.enabled {
            locked = true
            DispatchQueue.main.async { self.authenticate() }
        }
    }

    func scenePhaseChanged(_ phase: ScenePhase) {
        guard AppLock.enabled else { locked = false; return }
        switch phase {
        case .background:
            backgroundedAt = Date()
        case .active:
            if let t = backgroundedAt, Date().timeIntervalSince(t) > 5 {
                locked = true
                authenticate()
            }
            backgroundedAt = nil
        default:
            break
        }
    }

    func authenticate() {
        let ctx = LAContext()
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else { locked = false; return }
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Разблокируйте Sonora") { ok, _ in
            DispatchQueue.main.async { if ok { self.locked = false } }
        }
    }
}

struct LockView: View {
    @ObservedObject var lock: AppLock

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "lock.fill").font(.system(size: 44)).foregroundColor(Color.white)
                Text("Sonora заблокирована").foregroundColor(Color.white)
                Button("Разблокировать") { lock.authenticate() }.buttonStyle(.borderedProminent)
            }
        }
    }
}
