import AppKit

final class Runner: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private lazy var item = NSStatusBar.system.statusItem(withLength: 40)
    private let metrics = MetricMenuSection()
    private let approvalRow = NSMenuItem()
    private var cat: CatSpriteView?
    private var sleepMonitor: SleepMonitor?

    private lazy var sampler = MetricsSampler(didSampleCPU: { [weak self] cpu, filtered in
        guard let self else { return }
        metrics.updateCPU(cpu, button: item.button)
        cat?.update(cpu: cpu.usage, filteredUsage: filtered)
    }, didSampleMemory: { [weak self] usage in
        self?.metrics.updateMemory(usage)
    })
    private lazy var settingsWindow = IntervalSettingsWindow(sampler: sampler)

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let button = item.button {
            cat = CatSpriteView(button: button)
            button.setAccessibilityLabel(ProcessInfo.processInfo.processName)
        }
        configureMenu()
        LoginItem.registerIfNeeded()
        sleepMonitor = SleepMonitor { [weak self] sleeping in
            guard let self else { return }
            if sleeping {
                sampler.pause()
                cat?.pause()
            } else {
                sampler.resume()
            }
        }
        sampler.resume()
    }

    private func configureMenu() {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        metrics.addRows(to: menu)
        approvalRow.title = "로그인 항목 설정 열기"
        approvalRow.target = self
        approvalRow.action = #selector(openLoginSettings)
        menu.addItem(approvalRow)
        menu.addItem(.separator())
        let monitor = menu.addItem(withTitle: "활성 상태 보기 열기", action: #selector(openActivityMonitor), keyEquivalent: "")
        monitor.target = self
        let settings = menu.addItem(withTitle: "설정…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        if #available(macOS 27.0, *) {
            settings.preferredImageVisibility = .hidden
        }
        let quit = menu.addItem(withTitle: "종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        item.menu = menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        approvalRow.isHidden = !LoginItem.requiresApproval
        metrics.menuWillOpen()
        sampler.startStorageUpdates(metrics.updateStorage)
    }

    func menuDidClose(_ menu: NSMenu) {
        sampler.stopStorageUpdates()
        metrics.menuDidClose()
    }

    @objc private func openLoginSettings() { LoginItem.openSettings() }

    @objc private func openSettings() { settingsWindow.present() }

    @objc private func openActivityMonitor() {
        let workspace = NSWorkspace.shared
        guard let url = workspace.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor"),
              workspace.open(url) else { NSSound.beep(); return }
    }
}

let app = NSApplication.shared
let runner = Runner()
app.delegate = runner
app.run()
