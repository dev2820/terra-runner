import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private lazy var item = NSStatusBar.system.statusItem(withLength: 40)
    private var character: CharacterSpriteView?
    private var sleepMonitor: SleepMonitor?
    private var intervals = SamplingIntervals.load()

    private lazy var cpuSampler = CPUSampler { [weak self] cpu in
        guard let self else { return }
        
        menuController.updateCPU(cpu)
        character?.update(cpu: cpu.usage)
    }
    private lazy var memorySampler = MemorySampler(onSample: menuController.updateMemory)
    private lazy var storageSampler = StorageSampler(onSample: menuController.updateStorage)

    private lazy var cpuSchedule = SamplingScheduler(interval: intervals.cpu, action: cpuSampler.sample)
    private lazy var memorySchedule = SamplingScheduler(interval: intervals.memory, action: memorySampler.sample)

    private lazy var settingsWindow = SettingsWindow { [weak self] updated in
        guard let self else { return }

        if updated.cpu != intervals.cpu && cpuSchedule.isRunning {
            cpuSampler.primeBaseline()
        }
        cpuSchedule.setInterval(updated.cpu)
        memorySchedule.setInterval(updated.memory)
        intervals = updated
        intervals.save()
    }
    private lazy var menuController: StatusMenuController = StatusMenuController(onOpen: { [weak self] in
        self?.storageSampler.sample()
    }, onOpenSettings: { [weak self] in
        guard let self else { return }

        settingsWindow.present(intervals: intervals)
    })

    private func stopSampling() {
        cpuSchedule.stop()
        memorySchedule.stop()
        character?.pause()
    }

    private func resumeSampling() {
        guard !cpuSchedule.isRunning else { return }

        cpuSampler.resetBaseline()
        cpuSampler.sample()
        memorySampler.sample()
        cpuSchedule.start()
        memorySchedule.start()
    }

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
                stopSampling()
            } else {
                resumeSampling()
            }
        }
        resumeSampling()
    }
}
