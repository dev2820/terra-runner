import AppKit

final class MetricMenuSection {
    private let cpuRow = NSMenuItem()
    private let memoryRow = NSMenuItem()
    private let storageRow = NSMenuItem()
    private let storageView = StorageGagueRow(metric: "저장 공간")
    private let cpuGraph = MetricGraphRow(metric: "CPU")
    private let memoryGraph = MetricGraphRow(metric: "메모리")
    private var menuIsOpen = false

    func addRows(to menu: NSMenu) {
        cpuRow.view = cpuGraph
        cpuRow.isEnabled = false
        menu.addItem(cpuRow)
        memoryRow.view = memoryGraph
        memoryRow.isEnabled = false
        menu.addItem(memoryRow)
        storageRow.view = storageView
        storageRow.isEnabled = false
        menu.addItem(storageRow)
    }

    func menuWillOpen() {
        menuIsOpen = true
        refreshMenuMetrics()
    }

    func menuDidClose() { menuIsOpen = false }

    private func refreshMenuMetrics() {
        cpuGraph.needsDisplay = true
        memoryGraph.needsDisplay = true
        let storage = StorageUsage.startupVolume()
        let reading = storage?.reading ?? "측정할 수 없음"
        storageRow.title = "저장 공간   " + reading
        storageView.update(usedFraction: storage?.usedFraction, reading: reading)
    }

    func update(_ sample: MetricsSample, button: NSStatusBarButton?) {
        let cpuReading: String
        switch sample.cpu {
        case .usage(let raw): cpuReading = raw.formatted(.percent.precision(.fractionLength(1)))
        case .waiting: cpuReading = "측정 중"
        case .unavailable: cpuReading = "측정할 수 없음"
        }
        let memoryReading = sample.memory?.formatted(.percent.precision(.fractionLength(1))) ?? "측정할 수 없음"
        cpuRow.title = "CPU   \(cpuReading)"
        memoryRow.title = "메모리   \(memoryReading)"
        cpuGraph.record(usage: sample.cpu.usage, reading: cpuReading)
        memoryGraph.record(usage: sample.memory, reading: memoryReading)
        if menuIsOpen { refreshMenuMetrics() }
        button?.toolTip = "\(ProcessInfo.processInfo.processName) · \(cpuRow.title)"
        button?.setAccessibilityValue(cpuRow.title)
    }
}
