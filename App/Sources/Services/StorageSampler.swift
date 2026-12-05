import Foundation

enum StorageSample {
    case available(usage: Int, total: Int)
    case unavailable
}

struct StorageSampler {
    let onSample: (StorageSample) -> Void

    func sample() { onSample(read()) }

    private func read() -> StorageSample {
        let volume = URL(fileURLWithPath: "/", isDirectory: true)
        guard let values = try? volume.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey]),
              let total = values.volumeTotalCapacity, let available = values.volumeAvailableCapacity,
              total > 0, (0...total).contains(available) else { return .unavailable }
        return .available(usage: total - available, total: total)
    }
}
