import Foundation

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
