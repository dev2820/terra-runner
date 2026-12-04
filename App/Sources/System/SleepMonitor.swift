import AppKit

final class SleepMonitor: NSObject {
    private var systemSleeping = false
    private var screensSleeping = false
    private let didChange: (Bool) -> Void

    init(didChange: @escaping (Bool) -> Void) {
        self.didChange = didChange
        super.init()
        
        let notifier = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
                     NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification] {
            notifier.addObserver(self, selector: #selector(powerChanged(_:)), name: name, object: nil)
        }
    }

    @objc private func powerChanged(_ note: Notification) {
        let wasSleeping = systemSleeping || screensSleeping
        
        switch note.name {
        case NSWorkspace.willSleepNotification: systemSleeping = true
        case NSWorkspace.didWakeNotification: systemSleeping = false
        case NSWorkspace.screensDidSleepNotification: screensSleeping = true
        case NSWorkspace.screensDidWakeNotification: screensSleeping = false
        default: return
        }
        
        let sleeping = systemSleeping || screensSleeping
        if sleeping != wasSleeping { didChange(sleeping) }
    }
}
