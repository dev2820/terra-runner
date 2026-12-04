import Foundation
import OSLog

final class MetricsSampler {
    static let intervalRange = 1...60
    static let storageMinuteRange = 1...60
    private let storageIntervalKey = "storageRefreshIntervalMinutes"
    private let storageOnlyOnOpenKey = "storageOnlyOnMenuOpen"
    private let cpuIntervalKey = "cpuRefreshIntervalSeconds"
    private let memoryIntervalKey = "memoryRefreshIntervalSeconds"
    private var cpuSampler = CPUSampler()
    private let memorySampler = MemorySampler()
    private let storageSampler = StorageSampler()
    private var hasCPUReading = false
    private var cpuTimer: Timer?
    private var memoryTimer: Timer?
    private var storageTimer: Timer?
    private var storageUpdatesActive = false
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

    var storageInterval: Int {
        get {
            let value = UserDefaults.standard.integer(forKey: storageIntervalKey)
            return Self.storageMinuteRange.contains(value) ? value : 1
        }
        set {
            guard Self.storageMinuteRange.contains(newValue), newValue != storageInterval else { return }
            UserDefaults.standard.set(newValue, forKey: storageIntervalKey)
            scheduleStorage()
        }
    }

    var storageOnlyOnOpen: Bool {
        get { UserDefaults.standard.bool(forKey: storageOnlyOnOpenKey) }
        set {
            guard newValue != storageOnlyOnOpen else { return }
            UserDefaults.standard.set(newValue, forKey: storageOnlyOnOpenKey)
            scheduleStorage()
        }
    }

    func resume() {
        guard cpuTimer == nil else { return }
        cpuSampler = CPUSampler()
        
        sampleCPU()
        sampleMemory()
        scheduleCPU()
        scheduleMemory()
        scheduleStorage()
    }

    func pause() {
        cpuTimer?.invalidate()
        cpuTimer = nil
        memoryTimer?.invalidate()
        memoryTimer = nil
        storageTimer?.invalidate()
        storageTimer = nil
        hasCPUReading = false
    }

    deinit { pause() }

    func startStorageUpdates() {
        storageUpdatesActive = true
        guard cpuTimer != nil else { return }
        
        sampleStorage()
        scheduleStorage()
    }

    func stopStorageUpdates() {
        storageTimer?.invalidate()
        storageTimer = nil
        storageUpdatesActive = false
    }

    private func scheduleStorage() {
        storageTimer?.invalidate()
        storageTimer = nil
        
        guard cpuTimer != nil, storageUpdatesActive, !storageOnlyOnOpen else { return }
        
        storageTimer = repeatingTimer(seconds: storageInterval * 60) { [weak self] in
            self?.sampleStorage()
        }
    }

    private func scheduleCPU() {
        cpuTimer?.invalidate()
        cpuTimer = repeatingTimer(seconds: cpuInterval, tolerance: 0.08) { [weak self] in self?.sampleCPU() }
    }

    private func scheduleMemory() {
        memoryTimer?.invalidate()
        memoryTimer = repeatingTimer(seconds: memoryInterval, tolerance: 0.08) { [weak self] in
            self?.sampleMemory()
        }
    }

    private func repeatingTimer(seconds: Int, tolerance: Double = 0, sample: @escaping () -> Void) -> Timer {
        let interval = TimeInterval(seconds)
        let timer = Timer(fire: Date(timeIntervalSinceNow: interval), interval: interval, repeats: true) { _ in
            sample()
        }
        timer.tolerance = interval * tolerance
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    private func sampleMemory() { didSampleMemory(memorySampler.read()) }

    private func sampleStorage() { didSampleStorage(storageSampler.read()) }

    private func sampleCPU() {
        let cpu = cpuSampler.read()
        let hasUsage = cpu.usage != nil
        if hasUsage && !hasCPUReading { Logger().info("CPU sampling started") }
        hasCPUReading = hasUsage
        didSampleCPU(cpu)
    }
}
