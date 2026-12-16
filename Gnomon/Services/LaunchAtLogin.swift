import ServiceManagement
import SwiftUI

@MainActor
enum LaunchAtLogin {
    static func registerIfNeeded() {
        let key = "didConfigureLaunchAtLogin"
        guard Bundle.main.bundleURL.deletingLastPathComponent().path == "/Applications",
              !UserDefaults.standard.bool(forKey: key) else { return }
        do {
            if SMAppService.mainApp.status == .notRegistered {
                try SMAppService.mainApp.register()
            }
            UserDefaults.standard.set(true, forKey: key)
        } catch {
            print("[login] \(error.localizedDescription)")
        }
    }
}

struct LaunchAtLoginToggle: View {
    @Environment(\.scenePhase) private var phase
    @State private var status = SMAppService.mainApp.status
    @State private var failure: String?

    var body: some View {
        Toggle("Launch Gnomon at login", isOn: Binding(
            get: { status == .enabled },
            set: { enabled in
                failure = nil
                do {
                    if enabled, status == .requiresApproval {
                        SMAppService.openSystemSettingsLoginItems()
                    } else if enabled {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                } catch {
                    failure = error.localizedDescription
                }
                status = SMAppService.mainApp.status
            }
        ))
        .font(.caption)
        .onChange(of: phase, initial: true) { _, _ in status = SMAppService.mainApp.status }
        if status == .requiresApproval {
            Button("Allow in Login Items") { SMAppService.openSystemSettingsLoginItems() }
        }
        if let failure {
            Text(failure).font(.caption).foregroundStyle(Theme.gold)
        }
    }
}
