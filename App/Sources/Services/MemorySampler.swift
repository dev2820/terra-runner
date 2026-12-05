import Foundation
import Darwin

enum MemorySample {
    case unavailable
    case usage(Double)

    var usage: Double? {
        if case .usage(let value) = self { return value }
        return nil
    }
}

struct MemorySampler {
    let onSample: (MemorySample) -> Void

    func sample() { onSample(read()) }

    private func read() -> MemorySample {
        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: stats) / MemoryLayout<integer_t>.size)
        let capacity = Int(count)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: capacity) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return .unavailable }

        // Count non-purgeable anonymous, wired, and physically compressed pages.
        let appPages = max(0, Int64(stats.internal_page_count) - Int64(stats.purgeable_count))
        let usedPages = appPages + Int64(stats.wire_count) + Int64(stats.compressor_page_count)
        let usedBytes = Double(usedPages) * Double(getpagesize())
        return .usage(min(1, usedBytes / Double(ProcessInfo.processInfo.physicalMemory)))
    }
}
