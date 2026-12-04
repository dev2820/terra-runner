import AppKit
import ImageIO
import QuartzCore
import ServiceManagement
import OSLog

private final class CatSpriteView: NSView {
    let sprite = CALayer()

    init(button: NSStatusBarButton) {
        let bounds = button.bounds
        super.init(frame: NSRect(x: bounds.midX - 16, y: bounds.midY - 9, width: 32, height: 18))
        autoresizingMask = [.minXMargin, .maxXMargin, .minYMargin, .maxYMargin]
        wantsLayer = true
        sprite.frame = self.bounds
        layer?.addSublayer(sprite)
        setAccessibilityElement(false)
        button.addSubview(self)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // Keep the native status button responsible for clicks and menu tracking.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class Runner: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private lazy var item = NSStatusBar.system.statusItem(withLength: 40)
    private let menu = NSMenu()
    private let cpuRow = NSMenuItem()
    private let memoryRow = NSMenuItem()
    private let storageRow = NSMenuItem()
    private let storageView = StorageMenuRow(metric: "저장 공간")
    private let cpuGraph = MetricGraphRow(metric: "CPU")
    private let memoryGraph = MetricGraphRow(metric: "메모리")
    private var menuIsOpen = false
    private let approvalRow = NSMenuItem()
    private let workspace = NSWorkspace.shared
    private let walkingFrames = Runner.loadFrames(named: "walker")
    private let runningFrames = Runner.loadFrames(named: "runner")
    private var isRunning = false
    private var spriteView: CatSpriteView?
    private var displayedGaitIsRunning: Bool?

    private static func loadFrames(named name: String) -> [CGImage] {
        guard let url = Bundle.main.url(forResource: name, withExtension: "gif"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            preconditionFailure("Missing \(name).gif")
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 64,
            kCGImageSourceShouldCacheImmediately: true
        ]
        return (0..<CGImageSourceGetCount(source)).map { index in
            guard let frame = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary) else {
                preconditionFailure("Invalid \(name).gif frame")
            }
            return frame
        }
    }

    private var sampler = CPUSampler()
    private let intervalKey = "cpuRefreshIntervalSeconds"
    private var samplingSeconds: Int {
        let value = UserDefaults.standard.integer(forKey: intervalKey)
        return IntervalSettingsWindow.range.contains(value) ? value : 3
    }
    private lazy var settingsWindow = IntervalSettingsWindow { [weak self] seconds in
        self?.setSamplingSeconds(seconds)
    }
    private var samplingTimer: Timer?
    private var filteredUsage: Double?
    private var fps = 0
    private var systemSleeping = false
    private var screensSleeping = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let button = item.button {
            spriteView = CatSpriteView(button: button)
            button.setAccessibilityLabel(ProcessInfo.processInfo.processName)
        }
        menu.autoenablesItems = false
        menu.delegate = self
        cpuRow.view = cpuGraph
        cpuRow.isEnabled = false
        menu.addItem(cpuRow)
        memoryRow.view = memoryGraph
        memoryRow.isEnabled = false
        menu.addItem(memoryRow)
        storageRow.view = storageView
        storageRow.isEnabled = false
        menu.addItem(storageRow)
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
        registerForLogin()
        updateApprovalRow()

        let center = workspace.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
                     NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification] {
            center.addObserver(self, selector: #selector(powerChanged(_:)), name: name, object: nil)
        }
        center.addObserver(self, selector: #selector(updateAnimation),
                           name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        resumeSampling()
    }

    private func registerForLogin() {
        let service = SMAppService.mainApp
        let defaults = UserDefaults.standard
        let key = "hasRegisteredLoginItem"
        guard !defaults.bool(forKey: key) else { return }
        if service.status != .enabled && service.status != .requiresApproval {
            do { try service.register() }
            catch { Logger().error("Login registration: \(error.localizedDescription, privacy: .public)") }
        }
        Logger().notice("Login item status: \(service.status.rawValue)")
        if service.status == .enabled || service.status == .requiresApproval {
            defaults.set(true, forKey: key)
        }
    }

    private func updateApprovalRow() {
        approvalRow.isHidden = SMAppService.mainApp.status != .requiresApproval
    }

    func menuWillOpen(_ menu: NSMenu) {
        menuIsOpen = true
        updateApprovalRow()
        refreshMenuMetrics()
    }

    func menuDidClose(_ menu: NSMenu) { menuIsOpen = false }

    private func refreshMenuMetrics() {
        cpuGraph.needsDisplay = true
        memoryGraph.needsDisplay = true
        let storage = StorageUsage.startupVolume()
        let reading = storage?.reading ?? "측정할 수 없음"
        storageRow.title = "저장 공간   " + reading
        storageView.update(usedFraction: storage?.usedFraction, reading: reading)
    }

    @objc private func openLoginSettings() { SMAppService.openSystemSettingsLoginItems() }

    @objc private func powerChanged(_ note: Notification) {
        switch note.name {
        case NSWorkspace.willSleepNotification: systemSleeping = true
        case NSWorkspace.didWakeNotification: systemSleeping = false
        case NSWorkspace.screensDidSleepNotification: screensSleeping = true
        case NSWorkspace.screensDidWakeNotification: screensSleeping = false
        default: return
        }
        if systemSleeping || screensSleeping {
            samplingTimer?.invalidate()
            samplingTimer = nil
            filteredUsage = nil
            updateAnimation()
        } else if samplingTimer == nil {
            resumeSampling()
        }
    }

    @objc private func openActivityMonitor() {
        guard let url = workspace.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor"),
              workspace.open(url) else { NSSound.beep(); return }
    }

    @objc private func openSettings() {
        settingsWindow.present(seconds: samplingSeconds)
    }

    private func setSamplingSeconds(_ seconds: Int) {
        guard seconds != samplingSeconds else { return }
        UserDefaults.standard.set(seconds, forKey: intervalKey)
        guard samplingTimer != nil else { return }
        // Start a fresh measurement window while keeping the last reading visible.
        _ = sampler.read()
        scheduleSamplingTimer()
    }

    private func resumeSampling() {
        sampler = CPUSampler()
        sample()
        scheduleSamplingTimer()
    }

    private func scheduleSamplingTimer() {
        samplingTimer?.invalidate()
        samplingTimer = timer(interval: Double(samplingSeconds), selector: #selector(sample))
    }

    private func timer(interval: TimeInterval, selector: Selector) -> Timer {
        let timer = Timer(timeInterval: interval, target: self, selector: selector, userInfo: nil, repeats: true)
        timer.tolerance = interval * 0.08
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    @objc private func sample() {
        let cpuUsage: Double?
        let cpuReading: String
        switch sampler.read() {
        case .usage(let raw):
            if filteredUsage == nil { Logger().info("CPU sampling started") }
            filteredUsage = filteredUsage.map { ($0 + raw) / 2 } ?? raw
            cpuUsage = raw
            cpuReading = raw.formatted(.percent.precision(.fractionLength(1)))
        case .waiting:
            cpuUsage = nil
            cpuReading = "측정 중"
            filteredUsage = nil
        case .unavailable:
            cpuUsage = nil
            cpuReading = "측정할 수 없음"
            filteredUsage = nil
        }
        isRunning = (cpuUsage ?? 0) >= 0.4
        let memoryUsage = systemMemoryUsage()
        let memoryReading = memoryUsage?.formatted(.percent.precision(.fractionLength(1))) ?? "측정할 수 없음"
        cpuRow.title = "CPU   \(cpuReading)"
        memoryRow.title = "메모리   \(memoryReading)"
        cpuGraph.record(usage: cpuUsage, reading: cpuReading)
        memoryGraph.record(usage: memoryUsage, reading: memoryReading)
        if menuIsOpen { refreshMenuMetrics() }
        item.button?.toolTip = "\(ProcessInfo.processInfo.processName) · \(cpuRow.title)"
        item.button?.setAccessibilityValue(cpuRow.title)
        updateAnimation()
    }

    @objc private func updateAnimation() {
        var targetFPS = 0
        if let filteredUsage, !workspace.accessibilityDisplayShouldReduceMotion {
            targetFPS = min(40, (Int(filteredUsage * 10) + 1) * 4)
        }
        guard let sprite = spriteView?.sprite,
              targetFPS != fps || displayedGaitIsRunning != isRunning else { return }
        fps = targetFPS
        displayedGaitIsRunning = isRunning

        let frames = isRunning ? runningFrames : walkingFrames
        let now = sprite.convertTime(CACurrentMediaTime(), from: nil)
        var phase = 0.0
        if let previous = sprite.animation(forKey: "gait") {
            phase = (now - previous.beginTime).truncatingRemainder(dividingBy: previous.duration) / previous.duration
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        sprite.contents = frames[0]
        if fps == 0 {
            sprite.removeAnimation(forKey: "gait")
        } else {
            let animation = CAKeyframeAnimation(keyPath: "contents")
            animation.values = frames
            animation.calculationMode = .discrete
            animation.duration = Double(frames.count) / Double(fps)
            animation.beginTime = now - phase * animation.duration
            animation.repeatCount = .infinity
            sprite.add(animation, forKey: "gait")
        }
        CATransaction.commit()
    }
}

let app = NSApplication.shared
let runner = Runner()
app.delegate = runner
app.run()
