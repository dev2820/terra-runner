import AppKit

final class StorageGaugeRow: MetricMenuRow {
    private var usedFraction: Double?

    func update(usedFraction: Double?, reading: String) {
        self.usedFraction = usedFraction
        setReading(reading)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let usedFraction else { return }

        let track = NSRect(x: inset, y: 10, width: bounds.width - 2 * inset, height: 6)
        let outline = NSBezierPath(roundedRect: track, xRadius: 3, yRadius: 3)
        let (used, available) = track.divided(atDistance: track.width * usedFraction, from: .minXEdge)

        NSGraphicsContext.saveGraphicsState()
        outline.addClip()
        Self.chartColor.setFill()
        used.fill()
        Self.trackColor.setFill()
        available.fill()
        NSGraphicsContext.restoreGraphicsState()
    }
}
