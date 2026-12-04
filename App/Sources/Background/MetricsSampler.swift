import Foundation
import OSLog

struct MetricsSample {
    let cpu: CPUSample
    let filteredCPU: Double?
    let memory: Double?
}

final class MetricsSampler {
    static let intervalRange = 1...60
    static let storageMinuteRange = 1...60
    private let storageMinutesKey = "storageRefreshIntervalMinutes"
    private let storageOnlyOnOpenKey = "storageOnlyOnMenuOpen"
    private let intervalKey = "cpuRefreshIntervalSeconds"
    private var cpuSampler = CPUSampler()
    private var filteredUsage: Double?
    private var timer: Timer?
    private var storageTimer: Timer?
    private var didReadStorage: ((StorageUsage?) -> Void)?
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
        scheduleStorageTimer()
    }

    func pause() {
        timer?.invalidate()
        timer = nil
        storageTimer?.invalidate()
        storageTimer = nil
        filteredUsage = nil
    }

    deinit {
        timer?.invalidate()
        storageTimer?.invalidate()
    }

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
        guard timer != nil else { return }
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
        guard timer != nil, let didReadStorage, !storageOnlyOnOpen else { return }
        let interval = TimeInterval(storageMinutes * 60)
        let timer = Timer(fire: Date(timeIntervalSinceNow: interval), interval: interval, repeats: true) { _ in
            didReadStorage(StorageUsage.startupVolume())
        }
        RunLoop.main.add(timer, forMode: .common)
        storageTimer = timer
    }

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
