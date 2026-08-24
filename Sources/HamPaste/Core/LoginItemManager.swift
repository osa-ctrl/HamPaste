import Foundation
import ServiceManagement

/// Registers/unregisters HamPaste as a login item via `SMAppService`. Only
/// works once the app is a properly signed `.app` bundle — silently no-ops
/// (with a log) when run as a bare SPM executable during development.
enum LoginItemManager {
    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
        } catch {
            NSLog("HamPaste: failed to update login item registration: \(error)")
        }
    }
}
