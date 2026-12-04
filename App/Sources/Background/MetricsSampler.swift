import Foundation
import OSLog

struct MetricsSample {
    let cpu: CPUSample
    let filteredCPU: Double?
    let memory: Double?
}

final class MetricsSampler {
    static let intervalRange = 1...60
    private let intervalKey = "cpuRefreshIntervalSeconds"
    private var cpuSampler = CPUSampler()
    private var filteredUsage: Double?
    private var timer: Timer?
    private let didSample: (MetricsSample) -> Void

    init(didSample: @escaping (MetricsSample) -> Void) {
        self.didSample = didSample
    }

    var interval: Int {
        let value = UserDefaults.standard.integer(forKey: intervalKey)
        return Self.intervalRange.contains(value) ? value : 3
    }

    func setInterval(_ seconds: Int) {
        guard Self.intervalRange.contains(seconds), seconds != interval else { return }
        UserDefaults.standard.set(seconds, forKey: intervalKey)
        guard timer != nil else { return }
        _ = cpuSampler.read()
        scheduleTimer()
    }

    func resume() {
        guard timer == nil else { return }
        cpuSampler = CPUSampler()
        sample()
        scheduleTimer()
    }

    func pause() {
        timer?.invalidate()
        timer = nil
        filteredUsage = nil
    }

    deinit { timer?.invalidate() }

    private func scheduleTimer() {
        timer?.invalidate()
        let timer = Timer(timeInterval: Double(interval), repeats: true) { [weak self] _ in
            self?.sample()
        }
        timer.tolerance = timer.timeInterval * 0.08
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func sample() {
        let cpu = cpuSampler.read()
        if let raw = cpu.usage {
            if filteredUsage == nil { Logger().info("CPU sampling started") }
            filteredUsage = filteredUsage.map { ($0 + raw) / 2 } ?? raw
        } else {
            filteredUsage = nil
        }
        didSample(MetricsSample(cpu: cpu, filteredCPU: filteredUsage, memory: systemMemoryUsage()))
    }
}
