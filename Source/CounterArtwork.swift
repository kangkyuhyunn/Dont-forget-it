import AppKit
import CoreText

enum CounterArtwork {
    private static let depth = CGSize(width: 0.95, height: 1.65)
    private static let edge = CGColor(red: 0.36, green: 0.19, blue: 0.08, alpha: 1)
    private static let faceEdge = CGColor(red: 0.53, green: 0.30, blue: 0.11, alpha: 1)
    private static let faceBottom = CGColor(red: 0.98, green: 0.67, blue: 0.26, alpha: 1)
    private static let faceTop = CGColor(red: 1.00, green: 0.95, blue: 0.72, alpha: 1)
    private static let faceGradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                                 colors: [faceBottom, faceTop] as CFArray,
                                                 locations: [0, 1])

    static func image(for count: Int) -> NSImage {
        let label = String(max(0, count))
        let font = NSFont.monospacedDigitSystemFont(ofSize: 18, weight: .semibold) as CTFont
        let characters = Array(label.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        CTFontGetGlyphsForCharacters(font, characters, &glyphs, glyphs.count)

        var advances = [CGSize](repeating: .zero, count: glyphs.count)
        CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, &advances, glyphs.count)
        let numeral = CGMutablePath()
        var x: CGFloat = 0
        for (glyph, advance) in zip(glyphs, advances) {
            if let outline = CTFontCreatePathForGlyph(font, glyph, nil) {
                numeral.addPath(outline, transform: CGAffineTransform(translationX: x, y: 0))
            }
            x += advance.width + 0.6
        }

        let bounds = numeral.boundingBoxOfPath
        let size = NSSize(width: ceil(max(x - 0.6, bounds.width + depth.width) + 2), height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.saveGState()
            defer { context.restoreGState() }
            context.translateBy(x: rect.midX - bounds.midX,
                                y: rect.midY - bounds.midY)
            context.setFillColor(NSColor.black.cgColor)
            context.addPath(numeral)
            context.fillPath()
            return true
        }
        image.accessibilityDescription = label
        image.isTemplate = true
        return image
    }

    private static func draw(_ numeral: CGPath, bounds: CGRect, in context: CGContext) {
        context.setLineJoin(.round)
        context.setLineWidth(0.8)
        context.setFillColor(edge)
        context.setStrokeColor(edge)
        // Sweep the glyph a short distance down and right to form the side wall.
        for slice in stride(from: 8, through: 1, by: -1) {
            addDepthSlice(numeral, fraction: CGFloat(slice) / 8, to: context)
            context.drawPath(using: .fillStroke)
        }
        for slice in stride(from: 8, through: 1, by: -1) {
            let fraction = CGFloat(slice) / 8
            context.setFillColor(CGColor(red: 0.73 - fraction * 0.12,
                                         green: 0.36 - fraction * 0.10,
                                         blue: 0.15 - fraction * 0.05, alpha: 1))
            addDepthSlice(numeral, fraction: fraction, to: context)
            context.fillPath()
        }

        context.saveGState()
        context.addPath(numeral)
        context.clip()
        if let faceGradient {
            context.drawLinearGradient(faceGradient, start: CGPoint(x: bounds.midX, y: bounds.minY),
                                       end: CGPoint(x: bounds.midX, y: bounds.maxY), options: [])
        } else {
            context.setFillColor(faceBottom)
            context.fill(bounds)
        }
        context.restoreGState()

        context.setLineWidth(0.55)
        context.setStrokeColor(faceEdge)
        context.addPath(numeral)
        context.strokePath()
    }

    private static func addDepthSlice(_ numeral: CGPath, fraction: CGFloat, to context: CGContext) {
        context.saveGState()
        context.translateBy(x: depth.width * fraction, y: -depth.height * fraction)
        context.addPath(numeral)
        context.restoreGState()
    }
}
