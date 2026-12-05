import AppKit

final class SettingsWindow: NSWindow, NSTextFieldDelegate {
    private let onApply: (SamplingIntervals) -> Void
    private let cpuField = NSTextField()
    private let memoryField = NSTextField()
    private let applyButton = NSButton()

    init(onApply: @escaping (SamplingIntervals) -> Void) {
        self.onApply = onApply
        super.init(contentRect: NSRect(x: 0, y: 0, width: 340, height: 220),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "\(ProcessInfo.processInfo.processName) 설정"
        isReleasedWhenClosed = false

        let cpuRow = intervalRow(cpuField, metric: "CPU", label: "갱신 주기", unit: "초", range: SamplingIntervals.range)
        let memoryRow = intervalRow(memoryField, metric: "Memory", label: "갱신 주기", unit: "초", range: SamplingIntervals.range)

        let rows = NSStackView(views: [
            sectionTitle("CPU"), cpuRow,
            sectionTitle("Memory"), memoryRow
        ])
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 10
        rows.setCustomSpacing(20, after: cpuRow)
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

    func present(intervals: SamplingIntervals) {
        if !isVisible {
            cpuField.integerValue = intervals.cpu
            memoryField.integerValue = intervals.memory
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

    private var cpuSeconds: Int? { value(cpuField, in: SamplingIntervals.range) }
    private var memorySeconds: Int? { value(memoryField, in: SamplingIntervals.range) }

    private func updateControls() {
        applyButton.isEnabled = cpuSeconds != nil && memorySeconds != nil
    }

    func controlTextDidChange(_ notification: Notification) { updateControls() }

    @objc private func applySettings() {
        guard let cpuSeconds, let memorySeconds else { NSSound.beep(); return }
        onApply(SamplingIntervals(cpu: cpuSeconds, memory: memorySeconds))
        close()
    }
}
