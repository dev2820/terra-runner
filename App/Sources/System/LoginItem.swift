import ServiceManagement
import OSLog

enum LoginItem {
    static var requiresApproval: Bool { SMAppService.mainApp.status == .requiresApproval }

    static func openSettings() { SMAppService.openSystemSettingsLoginItems() }

    static func registerIfNeeded() {
        let service = SMAppService.mainApp
        let defaults = UserDefaults.standard
        let key = "hasRegisteredLoginItem"

        guard !defaults.bool(forKey: key) else { return }

        var needsRegistration: Bool {
            let status = service.status
            return status != .enabled && status != .requiresApproval
        }

        if needsRegistration {
            do { 
              try service.register() 
            }
            catch { 
              Logger().error("Login registration: \(error.localizedDescription, privacy: .public)") }
        }
        
        Logger().notice("Login item status: \(service.status.rawValue)")
        if !needsRegistration {
            defaults.set(true, forKey: key)
        }
    }
}
