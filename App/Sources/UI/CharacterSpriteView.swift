import AppKit
import ImageIO
import QuartzCore

final class CharacterSpriteView: NSView {
    private enum Activity { case breathing, walking, running }

    private let sprite = CALayer()
    private let breathingFrames = CharacterSpriteView.loadFrames(named: "idle")
    private let walkingFrames = CharacterSpriteView.loadFrames(named: "walker")
    private let runningFrames = CharacterSpriteView.loadFrames(named: "runner")
    private var activity = Activity.breathing
    private var displayedBand: Int?
    private var pendingBand: Int?
    private var fps = 0
    private var displayedActivity: Activity?

    init(button: NSStatusBarButton) {
        let bounds = button.bounds
        super.init(frame: NSRect(x: bounds.midX - 16, y: bounds.midY - 9, width: 32, height: 18))
        autoresizingMask = [.minXMargin, .maxXMargin, .minYMargin, .maxYMargin]
        wantsLayer = true
        sprite.frame = self.bounds
        layer?.addSublayer(sprite)
        setAccessibilityElement(false)
        button.addSubview(self)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(updateAnimation),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil
        )
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // Keep the native status button responsible for clicks and menu tracking.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func update(cpu: Double?) {
        guard let cpu else {
            activity = .breathing
            pause()
            return
        }
        let band = Int(cpu * 10)
        if let displayedBand, abs(band - displayedBand) == 1, pendingBand != band {
            pendingBand = band
            return
        }
        pendingBand = nil
        displayedBand = band
        switch band {
        case 0..<3: activity = .breathing
        case 3..<6: activity = .walking
        default: activity = .running
        }
        updateAnimation()
    }

    func pause() {
        pendingBand = nil
        displayedBand = nil
        updateAnimation()
    }

    private static func loadFrames(named name: String) -> [CGImage] {
        guard let url = Bundle.main.url(forResource: name, withExtension: "gif"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            preconditionFailure("Missing \(name).gif")
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 64,
            kCGImageSourceShouldCacheImmediately: true
        ]
        return (0..<CGImageSourceGetCount(source)).map { index in
            guard let frame = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary) else {
                preconditionFailure("Invalid \(name).gif frame")
            }
            return frame
        }
    }

    @objc private func updateAnimation() {
        var targetFPS = 0
        if let band = displayedBand, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            switch activity {
            case .breathing: targetFPS = [4, 8, 12][band]
            case .walking: targetFPS = [4, 8, 12][band - 3]
            case .running: targetFPS = [16, 20, 24, 28, 32][band - 6]
            }
        }
        guard targetFPS != fps || displayedActivity != activity else { return }
        fps = targetFPS
        displayedActivity = activity

        let frames: [CGImage]
        switch activity {
        case .breathing: frames = breathingFrames
        case .walking: frames = walkingFrames
        case .running: frames = runningFrames
        }
        let now = sprite.convertTime(CACurrentMediaTime(), from: nil)
        var phase = 0.0
        if let previous = sprite.animation(forKey: "gait") {
            phase = (now - previous.beginTime).truncatingRemainder(dividingBy: previous.duration) / previous.duration
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        sprite.contents = frames[0]
        if fps == 0 {
            sprite.removeAnimation(forKey: "gait")
        } else {
            let animation = CAKeyframeAnimation(keyPath: "contents")
            animation.values = frames
            animation.calculationMode = .discrete
            animation.duration = Double(frames.count) / Double(fps)
            animation.beginTime = now - phase * animation.duration
            animation.repeatCount = .infinity
            sprite.add(animation, forKey: "gait")
        }
        CATransaction.commit()
    }
}
