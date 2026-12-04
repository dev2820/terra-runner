import AppKit

final class MetricMenuSection {
    private let cpuRow = NSMenuItem()
    private let memoryRow = NSMenuItem()
    private let storageRow = NSMenuItem()
    private let storageView = StorageGagueRow(metric: "Storage")
    private let cpuGraph = MetricGraphRow(metric: "CPU")
    private let memoryGraph = MetricGraphRow(metric: "Memory")
    private var menuIsOpen = false

    func addRows(to menu: NSMenu) {
        cpuRow.view = cpuGraph
        cpuRow.isEnabled = false
        menu.addItem(cpuRow)
        menu.addItem(.separator())
        memoryRow.view = memoryGraph
        memoryRow.isEnabled = false
        menu.addItem(memoryRow)
        menu.addItem(.separator())
        storageRow.view = storageView
        storageRow.isEnabled = false
        menu.addItem(storageRow)
    }

    func menuWillOpen() {
        menuIsOpen = true
        cpuGraph.needsDisplay = true
        memoryGraph.needsDisplay = true
    }

    func menuDidClose() { menuIsOpen = false }

    func updateStorage(_ storage: StorageSample) {
        func gigabytes(_ bytes: Int) -> String {
            (Double(bytes) / 1_000_000_000).formatted(.number.precision(.fractionLength(0))) + " GB"
        }

        let reading: String
        let usedFraction: Double?
        switch storage {
        case .available(let usage, let total):
            reading = "\(gigabytes(usage)) / \(gigabytes(total))"
            usedFraction = Double(usage) / Double(total)
        case .unavailable:
            reading = "측정할 수 없음"
            usedFraction = nil
        }
        storageRow.title = "Storage   " + reading
        storageView.update(usedFraction: usedFraction, reading: reading)
    }

    func updateCPU(_ cpu: CPUSample, button: NSStatusBarButton?) {
        let cpuReading: String
        switch cpu {
        case .usage(let raw): cpuReading = raw.formatted(.percent.precision(.fractionLength(1)))
        case .waiting: cpuReading = "측정 중"
        case .unavailable: cpuReading = "측정할 수 없음"
        }
        cpuRow.title = "CPU   \(cpuReading)"
        cpuGraph.record(usage: cpu.usage, reading: cpuReading)
        if menuIsOpen { cpuGraph.needsDisplay = true }
        button?.toolTip = "\(ProcessInfo.processInfo.processName) · \(cpuRow.title)"
        button?.setAccessibilityValue(cpuRow.title)
    }

    func updateMemory(_ memory: MemorySample) {
        let usage = memory.usage
        let reading = usage?.formatted(.percent.precision(.fractionLength(1))) ?? "측정할 수 없음"
        memoryRow.title = "Memory   \(reading)"
        memoryGraph.record(usage: usage, reading: reading)
        if menuIsOpen { memoryGraph.needsDisplay = true }
    }
}
