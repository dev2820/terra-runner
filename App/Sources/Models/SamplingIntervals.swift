import Foundation

struct SamplingIntervals {
    static let range = 1...60
    private static let cpuKey = "cpuRefreshIntervalSeconds"
    private static let memoryKey = "memoryRefreshIntervalSeconds"

    let cpu: Int
    let memory: Int

    static func load() -> Self {
        let defaults = UserDefaults.standard
        func seconds(forKey key: String) -> Int {
            let value = defaults.integer(forKey: key)
            return range.contains(value) ? value : 3
        }

        let cpu = seconds(forKey: cpuKey)
        if defaults.object(forKey: memoryKey) == nil {
            defaults.set(cpu, forKey: memoryKey)
        }
        return Self(cpu: cpu, memory: seconds(forKey: memoryKey))
    }

    func save() {
        UserDefaults.standard.set(cpu, forKey: Self.cpuKey)
        UserDefaults.standard.set(memory, forKey: Self.memoryKey)
    }
}
