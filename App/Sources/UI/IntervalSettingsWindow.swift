import AppKit

final class IntervalSettingsWindow: NSWindow, NSTextFieldDelegate {
    private let sampler: MetricsSampler
    private let cpuField = NSTextField()
    private let storageField = NSTextField()
    private let onlyOnOpen = NSButton(checkboxWithTitle: "메뉴를 열 때만 조회", target: nil, action: nil)
    private let applyButton = NSButton()

    init(sampler: MetricsSampler) {
        self.sampler = sampler
        super.init(contentRect: NSRect(x: 0, y: 0, width: 340, height: 246),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "\(ProcessInfo.processInfo.processName) 설정"
        isReleasedWhenClosed = false

        let cpuRow = intervalRow(cpuField, label: "CPU·메모리 갱신 간격", unit: "초", range: MetricsSampler.intervalRange)
        let storageTitle = NSTextField(labelWithString: "저장 공간")
        storageTitle.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        onlyOnOpen.target = self
        onlyOnOpen.action = #selector(updateControls)
        let storageRow = intervalRow(storageField, label: "조회 주기", unit: "분", range: MetricsSampler.storageMinuteRange)
        storageField.setAccessibilityLabel("저장 공간 조회 주기(분)")

        let rows = NSStackView(views: [cpuRow, storageTitle, onlyOnOpen, storageRow])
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

    private func intervalRow(_ field: NSTextField, label: String, unit: String, range: ClosedRange<Int>) -> NSStackView {
        field.alignment = .right
        field.delegate = self
        field.target = self
        field.action = #selector(applySettings)
        field.widthAnchor.constraint(equalToConstant: 48).isActive = true
        field.setAccessibilityLabel("\(label)(\(unit))")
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
            cpuField.integerValue = sampler.interval
            storageField.integerValue = sampler.storageMinutes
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
    private var storageMinutes: Int? { value(storageField, in: MetricsSampler.storageMinuteRange) }

    @objc private func updateControls() {
        storageField.isEnabled = onlyOnOpen.state != .on
        applyButton.isEnabled = cpuSeconds != nil && (!storageField.isEnabled || storageMinutes != nil)
    }

    func controlTextDidChange(_ notification: Notification) { updateControls() }

    @objc private func applySettings() {
        let openOnly = onlyOnOpen.state == .on
        guard let seconds = cpuSeconds, openOnly || storageMinutes != nil else { NSSound.beep(); return }
        sampler.setInterval(seconds)
        sampler.storageOnlyOnOpen = openOnly
        if !openOnly, let minutes = storageMinutes { sampler.storageMinutes = minutes }
        close()
    }
}
