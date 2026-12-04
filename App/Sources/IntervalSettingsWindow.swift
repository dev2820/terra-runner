import AppKit

final class IntervalSettingsWindow: NSWindow, NSTextFieldDelegate {
    static let range = 1...60
    private let field = NSTextField()
    private let applyButton = NSButton()
    private let save: (Int) -> Void

    init(save: @escaping (Int) -> Void) {
        self.save = save
        super.init(contentRect: NSRect(x: 0, y: 0, width: 314, height: 126),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "\(ProcessInfo.processInfo.processName) 설정"
        isReleasedWhenClosed = false

        let label = NSTextField(labelWithString: "사용량 갱신 간격")
        field.alignment = .right
        field.delegate = self
        field.setAccessibilityLabel("사용량 갱신 간격(초)")
        field.widthAnchor.constraint(equalToConstant: 54).isActive = true
        field.target = self
        field.action = #selector(applyInterval)

        let row = NSStackView(views: [label, field, NSTextField(labelWithString: "초")])
        row.spacing = 8
        let hint = NSTextField(labelWithString: "1~60초 사이의 정수를 입력하세요.")
        hint.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        hint.textColor = .secondaryLabelColor
        field.setAccessibilityHelp(hint.stringValue)

        applyButton.title = "적용"
        applyButton.bezelStyle = .rounded
        applyButton.target = self
        applyButton.action = #selector(applyInterval)
        applyButton.keyEquivalent = "\r"

        guard let content = contentView else { return }
        for view in [row, hint, applyButton] {
            content.addSubview(view)
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 22),
            row.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            hint.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            hint.topAnchor.constraint(equalTo: row.bottomAnchor, constant: 6),
            applyButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -18),
            applyButton.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -14)
        ])
        center()
    }

    func present(seconds: Int) {
        if !isVisible {
            field.integerValue = seconds
            applyButton.isEnabled = true
        }
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
        field.selectText(nil)
    }

    private var enteredSeconds: Int? {
        guard let value = Int(field.stringValue.trimmingCharacters(in: .whitespaces)),
              Self.range.contains(value) else { return nil }
        return value
    }

    func controlTextDidChange(_ notification: Notification) {
        applyButton.isEnabled = enteredSeconds != nil
    }

    @objc private func applyInterval() {
        guard let seconds = enteredSeconds else { NSSound.beep(); return }
        save(seconds)
        close()
    }
}
