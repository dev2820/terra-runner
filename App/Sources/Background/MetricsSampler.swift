import Foundation
import OSLog

final class MetricsSampler {
    static let intervalRange = 1...60
    private let cpuIntervalKey = "cpuRefreshIntervalSeconds"
    private let memoryIntervalKey = "memoryRefreshIntervalSeconds"
    private var cpuSampler = CPUSampler()
    private let memorySampler = MemorySampler()
    private let storageSampler = StorageSampler()
    private var hasCPUReading = false
    private var cpuTimer: Timer?
    private var memoryTimer: Timer?
    private let didSampleCPU: (CPUSample) -> Void
    private let didSampleMemory: (MemorySample) -> Void
    private let didSampleStorage: (StorageSample) -> Void

    init(
        didSampleCPU: @escaping (CPUSample) -> Void,
        didSampleMemory: @escaping (MemorySample) -> Void,
        didSampleStorage: @escaping (StorageSample) -> Void
    ) {
        self.didSampleCPU = didSampleCPU
        self.didSampleMemory = didSampleMemory
        self.didSampleStorage = didSampleStorage
        let defaults = UserDefaults.standard
        if defaults.object(forKey: memoryIntervalKey) == nil {
            defaults.set(cpuInterval, forKey: memoryIntervalKey)
        }
    }

    private func seconds(forKey key: String) -> Int {
        let value = UserDefaults.standard.integer(forKey: key)
        return Self.intervalRange.contains(value) ? value : 3
    }

    var cpuInterval: Int {
        get { seconds(forKey: cpuIntervalKey) }
        set {
            guard Self.intervalRange.contains(newValue), newValue != cpuInterval else { return }
            UserDefaults.standard.set(newValue, forKey: cpuIntervalKey)
            guard cpuTimer != nil else { return }
            _ = cpuSampler.read()
            scheduleCPU()
        }
    }

    var memoryInterval: Int {
        get { seconds(forKey: memoryIntervalKey) }
        set {
            guard Self.intervalRange.contains(newValue), newValue != memoryInterval else { return }
            UserDefaults.standard.set(newValue, forKey: memoryIntervalKey)
            if memoryTimer != nil { scheduleMemory() }
        }
    }

    func resume() {
        guard cpuTimer == nil else { return }
        cpuSampler = CPUSampler()
        
        sampleCPU()
        sampleMemory()
        scheduleCPU()
        scheduleMemory()
    }

    func pause() {
        cpuTimer?.invalidate()
        cpuTimer = nil
        memoryTimer?.invalidate()
        memoryTimer = nil
        hasCPUReading = false
    }

    deinit { pause() }

    private func scheduleCPU() {
        cpuTimer?.invalidate()
        cpuTimer = repeatingTimer(seconds: cpuInterval) { [weak self] in self?.sampleCPU() }
    }

    private func scheduleMemory() {
        memoryTimer?.invalidate()
        memoryTimer = repeatingTimer(seconds: memoryInterval) { [weak self] in
            self?.sampleMemory()
        }
    }

    private func repeatingTimer(seconds: Int, sample: @escaping () -> Void) -> Timer {
        let interval = TimeInterval(seconds)
        let timer = Timer(fire: Date(timeIntervalSinceNow: interval), interval: interval, repeats: true) { _ in
            sample()
        }
        timer.tolerance = interval * 0.08
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    private func sampleMemory() { didSampleMemory(memorySampler.read()) }

    func sampleStorage() { didSampleStorage(storageSampler.read()) }

    private func sampleCPU() {
        let cpu = cpuSampler.read()
        let hasUsage = cpu.usage != nil
        if hasUsage && !hasCPUReading { Logger().info("CPU sampling started") }
        hasCPUReading = hasUsage
        didSampleCPU(cpu)
    }
}
