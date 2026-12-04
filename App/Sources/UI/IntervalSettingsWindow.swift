import AppKit

final class IntervalSettingsWindow: NSWindow, NSTextFieldDelegate {
    private let sampler: MetricsSampler
    private let cpuField = NSTextField()
    private let memoryField = NSTextField()
    private let storageField = NSTextField()
    private let onlyOnOpen = NSButton(checkboxWithTitle: "메뉴를 열 때만 조회", target: nil, action: nil)
    private let applyButton = NSButton()

    init(sampler: MetricsSampler) {
        self.sampler = sampler
        super.init(contentRect: NSRect(x: 0, y: 0, width: 340, height: 332),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "\(ProcessInfo.processInfo.processName) 설정"
        isReleasedWhenClosed = false

        let cpuRow = intervalRow(cpuField, metric: "CPU", label: "갱신 주기", unit: "초", range: MetricsSampler.intervalRange)
        let memoryRow = intervalRow(memoryField, metric: "Memory", label: "갱신 주기", unit: "초", range: MetricsSampler.intervalRange)
        let storageRow = intervalRow(storageField, metric: "Storage", label: "조회 주기", unit: "분", range: MetricsSampler.storageMinuteRange)
        onlyOnOpen.target = self
        onlyOnOpen.action = #selector(updateControls)

        let rows = NSStackView(views: [
            sectionTitle("CPU"), cpuRow,
            sectionTitle("Memory"), memoryRow,
            sectionTitle("Storage"), onlyOnOpen, storageRow
        ])
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 10
        rows.setCustomSpacing(20, after: cpuRow)
        rows.setCustomSpacing(20, after: memoryRow)
        applyButton.title = "적용"
        applyButton.bezelStyle = .rounded
        applyButton.target = self
        applyButton.action = #selector(applySettings)
        applyButton.keyEquivalent = "\r"

        guard let content = contentView else { return }
        for view in [rows, applyButton] {
            content.addSubview(view)
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        NSLayoutConstraint.activate([
            rows.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 22),
            rows.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            applyButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -18),
            applyButton.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -14)
        ])
        center()
    }

    private func sectionTitle(_ title: String) -> NSTextField {
        let heading = NSTextField(labelWithString: title)
        heading.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        return heading
    }

    private func intervalRow(_ field: NSTextField, metric: String, label: String, unit: String, range: ClosedRange<Int>) -> NSStackView {
        field.alignment = .right
        field.delegate = self
        field.target = self
        field.action = #selector(applySettings)
        field.widthAnchor.constraint(equalToConstant: 48).isActive = true
        field.setAccessibilityLabel("\(metric) \(label)(\(unit))")
        let hint = "\(range.lowerBound)~\(range.upperBound)\(unit)"
        field.setAccessibilityHelp(hint)
        let rangeLabel = NSTextField(labelWithString: "(\(hint))")
        rangeLabel.textColor = .secondaryLabelColor
        rangeLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        let row = NSStackView(views: [NSTextField(labelWithString: label), field, NSTextField(labelWithString: unit), rangeLabel])
        row.spacing = 6
        return row
    }

    func present() {
        if !isVisible {
            cpuField.integerValue = sampler.cpuInterval
            memoryField.integerValue = sampler.memoryInterval
            storageField.integerValue = sampler.storageInterval
            onlyOnOpen.state = sampler.storageOnlyOnOpen ? .on : .off
            updateControls()
        }
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
        cpuField.selectText(nil)
    }

    private func value(_ field: NSTextField, in range: ClosedRange<Int>) -> Int? {
        guard let n = Int(field.stringValue.trimmingCharacters(in: .whitespaces)), range.contains(n) else { return nil }
        return n
    }

    private var cpuSeconds: Int? { value(cpuField, in: MetricsSampler.intervalRange) }
    private var memorySeconds: Int? { value(memoryField, in: MetricsSampler.intervalRange) }
    private var storageInterval: Int? { value(storageField, in: MetricsSampler.storageMinuteRange) }

    @objc private func updateControls() {
        storageField.isEnabled = onlyOnOpen.state != .on
        applyButton.isEnabled = cpuSeconds != nil && memorySeconds != nil && (!storageField.isEnabled || storageInterval != nil)
    }

    func controlTextDidChange(_ notification: Notification) { updateControls() }

    @objc private func applySettings() {
        let openOnly = onlyOnOpen.state == .on
        guard let cpuSeconds, let memorySeconds, openOnly || storageInterval != nil else { NSSound.beep(); return }
        sampler.cpuInterval = cpuSeconds
        sampler.memoryInterval = memorySeconds
        sampler.storageOnlyOnOpen = openOnly
        if !openOnly, let minutes = storageInterval { sampler.storageInterval = minutes }
        close()
    }
}
