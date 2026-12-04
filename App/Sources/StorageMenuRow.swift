import AppKit

struct StorageUsage {
    let totalBytes: Int
    let availableBytes: Int

    init?(totalBytes: Int, availableBytes: Int) {
        guard totalBytes > 0, (0...totalBytes).contains(availableBytes) else { return nil }
        self.totalBytes = totalBytes
        self.availableBytes = availableBytes
    }

    static func startupVolume() -> StorageUsage? {
        let volume = URL(fileURLWithPath: "/", isDirectory: true)
        guard let values = try? volume.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey]),
              let total = values.volumeTotalCapacity, let available = values.volumeAvailableCapacity else { return nil }
        return StorageUsage(totalBytes: total, availableBytes: available)
    }

    private var usedBytes: Int { totalBytes - availableBytes }

    var usedFraction: Double { Double(usedBytes) / Double(totalBytes) }

    var reading: String {
        func gigabytes(_ bytes: Int) -> String {
            (Double(bytes) / 1_000_000_000).formatted(.number.precision(.fractionLength(0))) + " GB"
        }
        return "\(gigabytes(usedBytes)) / \(gigabytes(totalBytes))"
    }
}

final class StorageMenuRow: MetricMenuRow {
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
