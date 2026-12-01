import SwiftUI

@main
struct SonoraApp: App {
    @StateObject private var store = ServerStore()
    @StateObject private var lock = AppLock()
    @Environment(\.scenePhase) private var phase

    init() { _ = Notifier.shared }

    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(red: 0.06, green: 0.07, blue: 0.09).ignoresSafeArea()
                if let url = store.url {
                    WebView(url: url, store: store).ignoresSafeArea(.container)
                } else {
                    ConnectView(store: store)
                }
                if lock.locked { LockView(lock: lock) }
            }
            .onChange(of: phase) { newPhase in lock.scenePhaseChanged(newPhase) }
        }
    }
}
