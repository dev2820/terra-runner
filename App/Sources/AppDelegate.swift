import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private lazy var item = NSStatusBar.system.statusItem(withLength: 40)
    private let metrics = MetricMenuSection()
    private var character: CharacterSpriteView?
    private var sleepMonitor: SleepMonitor?
    private lazy var sampler = MetricsSampler(didSampleCPU: { [weak self] cpu in
        guard let self else { return }
        
        metrics.updateCPU(cpu, button: item.button)
        character?.update(cpu: cpu.usage)
    }, didSampleMemory: { [weak self] memory in
        guard let self else { return }

        metrics.updateMemory(memory)
    }, didSampleStorage: { [weak self] storage in
        guard let self else { return }

        metrics.updateStorage(storage)
    })
    private lazy var menuController = StatusMenuController(metrics: metrics, sampler: sampler)

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let button = item.button {
            character = CharacterSpriteView(button: button)
            button.setAccessibilityLabel(ProcessInfo.processInfo.processName)
        }
        menuController.configureMenu(for: item)
        LoginItem.registerIfNeeded()
        sleepMonitor = SleepMonitor { [weak self] sleeping in
            guard let self else { return }
            if sleeping {
                sampler.pause()
                character?.pause()
            } else {
                sampler.resume()
            }
        }
        sampler.resume()
    }
}
