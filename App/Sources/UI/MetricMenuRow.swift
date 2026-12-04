import AppKit

class MetricMenuRow: NSView {
    static let chartColor = NSColor.secondaryLabelColor
    static let trackColor = NSColor.quaternaryLabelColor

    let inset: CGFloat = 16
    private let metric: String
    private var reading = ""

    init(metric: String) {
        self.metric = metric
        super.init(frame: NSRect(x: 0, y: 0, width: 260, height: 48))
        autoresizingMask = [.width]
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        setAccessibilityLabel(metric)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setReading(_ value: String) {
        reading = value
        setAccessibilityValue(value)
    }

    override func draw(_ dirtyRect: NSRect) {
        let font = NSFont.menuFont(ofSize: 0)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.labelColor]
        let label = metric as NSString
        let value = reading as NSString
        let y = (bounds.maxY - 4 - label.size(withAttributes: attributes).height).rounded()
        label.draw(at: NSPoint(x: inset, y: y), withAttributes: attributes)
        let rightEdge = bounds.maxX - inset
        let valueX = (rightEdge - value.size(withAttributes: attributes).width).rounded()
        value.draw(at: NSPoint(x: valueX, y: y), withAttributes: attributes)
    }
}
