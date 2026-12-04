import Foundation
import OSLog

final class MetricsSampler {
    static let intervalRange = 1...60
    static let storageMinuteRange = 1...60
    private let storageMinutesKey = "storageRefreshIntervalMinutes"
    private let storageOnlyOnOpenKey = "storageOnlyOnMenuOpen"
    private let cpuIntervalKey = "cpuRefreshIntervalSeconds"
    private let memoryIntervalKey = "memoryRefreshIntervalSeconds"
    private var cpuSampler = CPUSampler()
    private var filteredUsage: Double?
    private var cpuTimer: Timer?
    private var memoryTimer: Timer?
    private var storageTimer: Timer?
    private var didReadStorage: ((StorageUsage?) -> Void)?
    private let didSampleCPU: (CPUSample, Double?) -> Void
    private let didSampleMemory: (Double?) -> Void

    init(didSampleCPU: @escaping (CPUSample, Double?) -> Void, didSampleMemory: @escaping (Double?) -> Void) {
        self.didSampleCPU = didSampleCPU
        self.didSampleMemory = didSampleMemory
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
        scheduleStorageTimer()
    }

    func pause() {
        cpuTimer?.invalidate()
        cpuTimer = nil
        memoryTimer?.invalidate()
        memoryTimer = nil
        storageTimer?.invalidate()
        storageTimer = nil
        filteredUsage = nil
    }

    deinit { pause() }

    var storageOnlyOnOpen: Bool {
        get { UserDefaults.standard.bool(forKey: storageOnlyOnOpenKey) }
        set {
            guard newValue != storageOnlyOnOpen else { return }
            UserDefaults.standard.set(newValue, forKey: storageOnlyOnOpenKey)
            scheduleStorageTimer()
        }
    }

    var storageMinutes: Int {
        get {
            let value = UserDefaults.standard.integer(forKey: storageMinutesKey)
            return Self.storageMinuteRange.contains(value) ? value : 1
        }
        set {
            guard Self.storageMinuteRange.contains(newValue), newValue != storageMinutes else { return }
            UserDefaults.standard.set(newValue, forKey: storageMinutesKey)
            scheduleStorageTimer()
        }
    }

    func startStorageUpdates(_ didRead: @escaping (StorageUsage?) -> Void) {
        didReadStorage = didRead
        guard cpuTimer != nil else { return }
        didRead(StorageUsage.startupVolume())
        scheduleStorageTimer()
    }

    func stopStorageUpdates() {
        storageTimer?.invalidate()
        storageTimer = nil
        didReadStorage = nil
    }

    private func scheduleStorageTimer() {
        storageTimer?.invalidate()
        storageTimer = nil
        guard cpuTimer != nil, let didReadStorage, !storageOnlyOnOpen else { return }
        storageTimer = repeatingTimer(seconds: storageMinutes * 60) {
            didReadStorage(StorageUsage.startupVolume())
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

    private func sampleMemory() { didSampleMemory(systemMemoryUsage()) }

    private func sampleCPU() {
        let cpu = cpuSampler.read()
        if let raw = cpu.usage {
            if filteredUsage == nil { Logger().info("CPU sampling started") }
            filteredUsage = filteredUsage.map { ($0 + raw) / 2 } ?? raw
        } else {
            filteredUsage = nil
        }
        didSampleCPU(cpu, filteredUsage)
    }
}
