import Darwin
import OSLog

enum CPUSample {
    case waiting, unavailable
    case usage(Double)

    var usage: Double? {
        if case .usage(let value) = self { return value }
        return nil
    }
}

final class CPUSampler {
    private let onSample: (CPUSample) -> Void
    private var previous: [UInt32]?
    private var hasReading = false

    init(onSample: @escaping (CPUSample) -> Void) {
        self.onSample = onSample
    }

    func sample() {
        let result = read()
        let hasUsage = result.usage != nil
        if hasUsage && !hasReading { Logger().info("CPU sampling started") }
        hasReading = hasUsage
        onSample(result)
    }

    func resetBaseline() {
        previous = nil
        hasReading = false
    }

    func primeBaseline() { _ = read() }

    private func read() -> CPUSample {
        var load = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: load) / MemoryLayout<integer_t>.size)
        let capacity = Int(count)
        let result = withUnsafeMutablePointer(to: &load) {
            $0.withMemoryRebound(to: integer_t.self, capacity: capacity) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            previous = nil
            return .unavailable
        }
        let (user, system, idle, nice) = load.cpu_ticks
        let ticks = [user, system, idle, nice]
        defer { previous = ticks }
        guard let previous else { return .waiting }
        let delta = zip(ticks, previous).map { UInt64($0 &- $1) }
        let total = delta.reduce(0, +)
        guard total > 0 else { return .unavailable }
        return .usage(Double(total - delta[Int(CPU_STATE_IDLE)]) / Double(total))
    }
}
