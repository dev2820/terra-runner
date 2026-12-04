import AppKit
import CoreText

final class MetricGraphRow: MetricMenuRow {
    private static let capacity = 40
    private static let glyphs: [CGPath?] = {
        guard let url = Bundle.main.url(forResource: "Wavefont", withExtension: "ttf", subdirectory: "Wavefont"),
              let provider = CGDataProvider(url: url as CFURL),
              let graphicsFont = CGFont(provider) else { return [] }
        let font = CTFontCreateWithGraphicsFont(graphicsFont, 100, nil, nil)
        return (0...100).map { level in
            var character = UniChar(0x0100 + level)
            var glyph = CGGlyph()
            guard CTFontGetGlyphsForCharacters(font, &character, &glyph, 1) else { return nil }
            return CTFontCreatePathForGlyph(font, glyph, nil)
        }
    }()

    private var levels: [Int?] = []

    func record(usage: Double?, reading: String) {
        setReading(reading)
        levels.append(usage.map { Int((min(1, max(0, $0)) * 100).rounded()) })
        if levels.count > Self.capacity { levels.removeFirst() }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let rightEdge = bounds.maxX - inset
        let glyphs = Self.glyphs
        guard !glyphs.isEmpty, let context = NSGraphicsContext.current?.cgContext else { return }
        let gap: CGFloat = 2
        let step = (rightEdge - inset + gap) / CGFloat(Self.capacity)
        let barWidth = step - gap
        let height: CGFloat = 18
        let baseline: CGFloat = 5
        context.setFillColor(Self.chartColor.cgColor)
        for (index, level) in levels.enumerated() {
            guard let level, level > 0, let bar = glyphs[level] else { continue }
            let reference = bar.boundingBoxOfPath
            let barHeight = height * CGFloat(level) / 100
            let slot = Self.capacity - levels.count + index
            let x = inset + CGFloat(slot) * step
            context.saveGState()
            context.translateBy(x: x, y: baseline)
            context.scaleBy(x: barWidth / reference.width, y: barHeight / reference.height)
            context.translateBy(x: -reference.minX, y: -reference.minY)
            context.addPath(bar)
            context.fillPath()
            context.restoreGState()
        }
    }
}
