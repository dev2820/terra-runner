import AppKit

final class StatusMenuController: NSObject, NSMenuDelegate {
    private let metrics = MetricMenuSection()
    private weak var button: NSStatusBarButton?
    private let onOpen: () -> Void
    private let onOpenSettings: () -> Void
    private let approvalRow = NSMenuItem()

    init(onOpen: @escaping () -> Void, onOpenSettings: @escaping () -> Void) {
        self.onOpen = onOpen
        self.onOpenSettings = onOpenSettings
    }

    func updateCPU(_ cpu: CPUSample) { metrics.updateCPU(cpu, button: button) }
    func updateMemory(_ memory: MemorySample) { metrics.updateMemory(memory) }
    func updateStorage(_ storage: StorageSample) { metrics.updateStorage(storage) }

    func configureMenu(for item: NSStatusItem) {
        button = item.button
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
        onOpen()
    }

    func menuDidClose(_ menu: NSMenu) {
        metrics.menuDidClose()
    }

    @objc private func openLoginSettings() { LoginItem.openSettings() }

    @objc private func openSettings() { onOpenSettings() }

    @objc private func openActivityMonitor() {
        let workspace = NSWorkspace.shared
        guard let url = workspace.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor"),
              workspace.open(url) else { NSSound.beep(); return }
    }
}
