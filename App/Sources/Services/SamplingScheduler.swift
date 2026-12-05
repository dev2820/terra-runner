import Foundation

final class SamplingScheduler {
    private var timer: Timer?
    private var interval: Int
    private let action: () -> Void

    var isRunning: Bool { timer != nil }

    init(interval: Int, action: @escaping () -> Void) {
        self.interval = interval
        self.action = action
    }

    func start() {
        guard !isRunning else { return }
        let seconds = TimeInterval(interval)
        let timer = Timer(fire: Date(timeIntervalSinceNow: seconds), interval: seconds, repeats: true) { [action] _ in
            action()
        }
        timer.tolerance = seconds * 0.08
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func setInterval(_ seconds: Int) {
        guard seconds != interval else { return }
        interval = seconds
        if isRunning {
            stop()
            start()
        }
    }

    deinit { stop() }
}
