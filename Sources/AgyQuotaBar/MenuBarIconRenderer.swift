import AppKit
import SwiftUI

enum MenuBarIconRenderer {
    private struct CacheKey: Hashable {
        let provider: QuotaProvider
        let style: MenuBarIconStyle
        let mode: MenuBarWindowMode
        let p5: Int?
        let p7: Int?
        let b5: Int?
        let b7: Int?
    }

    private static var lastKey: CacheKey?
    private static var lastImage: NSImage?

    /// Renders (or returns cached) monochrome macOS template image for the menu bar.
    static func render(
        provider: QuotaProvider = .antigravity,
        style: MenuBarIconStyle,
        mode: MenuBarWindowMode,
        fiveHourFraction: Double?,
        weeklyFraction: Double?,
        fiveHourPercent: Int?,
        weeklyPercent: Int?
    ) -> NSImage {
        var effectiveMode = mode
        if mode == .both {
            let has5 = fiveHourFraction != nil || fiveHourPercent != nil
            let has7 = weeklyFraction != nil || weeklyPercent != nil
            if has7 && !has5 { effectiveMode = .weekly }
            if has5 && !has7 { effectiveMode = .fiveHour }
        }

        // Quantize progress bars to 1% buckets for cache hits
        let b5 = fiveHourFraction.map { Int(($0 * 100.0).rounded()) }
        let b7 = weeklyFraction.map { Int(($0 * 100.0).rounded()) }
        let key = CacheKey(
            provider: provider,
            style: style,
            mode: effectiveMode,
            p5: fiveHourPercent,
            p7: weeklyPercent,
            b5: b5,
            b7: b7
        )

        if key == lastKey, let cached = lastImage {
            return cached
        }

        let image: NSImage
        switch style {
        case .microBars:
            image = renderMicroBars(
                provider: provider,
                mode: effectiveMode,
                fiveHourFraction: fiveHourFraction,
                weeklyFraction: weeklyFraction
            )
        case .compactText:
            image = renderCompactText(
                provider: provider,
                mode: effectiveMode,
                fiveHourPercent: fiveHourPercent,
                weeklyPercent: weeklyPercent
            )
        }

        lastKey = key
        lastImage = image
        return image
    }

    // MARK: - Style 2: Micro Progress Bars

    private static func renderMicroBars(
        provider: QuotaProvider,
        mode: MenuBarWindowMode,
        fiveHourFraction: Double?,
        weeklyFraction: Double?
    ) -> NSImage {
        let width: CGFloat = 38
        let height: CGFloat = 18

        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            let solid = NSColor.black.withAlphaComponent(1.0)
            let track = NSColor.black.withAlphaComponent(0.28)

            drawProviderMark(provider, in: NSRect(x: 1, y: 3.5, width: 11, height: 11), color: solid)

            let barX: CGFloat = 15
            let barW: CGFloat = 22

            switch mode {
            case .both:
                drawBar(
                    rect: NSRect(x: barX, y: 10.75, width: barW, height: 4.0),
                    fraction: fiveHourFraction ?? 0,
                    fillColor: solid,
                    trackColor: track
                )
                drawBar(
                    rect: NSRect(x: barX, y: 3.25, width: barW, height: 4.0),
                    fraction: weeklyFraction ?? 0,
                    fillColor: solid,
                    trackColor: track
                )

            case .fiveHour:
                drawBar(
                    rect: NSRect(x: barX, y: 6.5, width: barW, height: 5.0),
                    fraction: fiveHourFraction ?? 0,
                    fillColor: solid,
                    trackColor: track
                )

            case .weekly:
                drawBar(
                    rect: NSRect(x: barX, y: 6.5, width: barW, height: 5.0),
                    fraction: weeklyFraction ?? 0,
                    fillColor: solid,
                    trackColor: track
                )
            }

            return true
        }

        image.isTemplate = true
        return image
    }

    // MARK: - Style 3: Compact Stacked / Single Typography

    private static func renderCompactText(
        provider: QuotaProvider,
        mode: MenuBarWindowMode,
        fiveHourPercent: Int?,
        weeklyPercent: Int?
    ) -> NSImage {
        let height: CGFloat = 18
        let solid = NSColor.black.withAlphaComponent(1.0)
        let muted = NSColor.black.withAlphaComponent(0.58)

        switch mode {
        case .both:
            let p5Str = fiveHourPercent.map { "\($0)%" } ?? "—"
            let p7Str = weeklyPercent.map { "\($0)%" } ?? "—"

            let keyFont = NSFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .medium)
            let valFont = NSFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .semibold)

            let k5Attr: [NSAttributedString.Key: Any] = [.font: keyFont, .foregroundColor: muted]
            let v5Attr: [NSAttributedString.Key: Any] = [.font: valFont, .foregroundColor: solid]

            let valW = max(
                (p5Str as NSString).size(withAttributes: v5Attr).width,
                (p7Str as NSString).size(withAttributes: v5Attr).width
            )
            let keyW: CGFloat = 13
            let textX: CGFloat = 14.5
            let totalW = ceil(textX + keyW + 3 + valW + 1)

            let image = NSImage(size: NSSize(width: totalW, height: height), flipped: false) { _ in
                drawProviderMark(provider, in: NSRect(x: 1, y: 3.5, width: 10.5, height: 10.5), color: solid)

                ("5h" as NSString).draw(at: NSPoint(x: textX, y: 9.0), withAttributes: k5Attr)
                let p5W = (p5Str as NSString).size(withAttributes: v5Attr).width
                (p5Str as NSString).draw(at: NSPoint(x: totalW - 1 - p5W, y: 9.0), withAttributes: v5Attr)

                ("7d" as NSString).draw(at: NSPoint(x: textX, y: 0.2), withAttributes: k5Attr)
                let p7W = (p7Str as NSString).size(withAttributes: v5Attr).width
                (p7Str as NSString).draw(at: NSPoint(x: totalW - 1 - p7W, y: 0.2), withAttributes: v5Attr)

                return true
            }
            image.isTemplate = true
            return image

        case .fiveHour, .weekly:
            let pct = (mode == .fiveHour ? fiveHourPercent : weeklyPercent)
            let text = pct.map { "\($0)%" } ?? "—"
            let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: solid]
            let textSize = (text as NSString).size(withAttributes: attrs)
            let textX: CGFloat = 14.5
            let totalW = ceil(textX + textSize.width + 1)

            let image = NSImage(size: NSSize(width: totalW, height: height), flipped: false) { _ in
                drawProviderMark(provider, in: NSRect(x: 1, y: 3.5, width: 10.5, height: 10.5), color: solid)
                let y = (height - textSize.height) / 2.0
                (text as NSString).draw(at: NSPoint(x: textX, y: y), withAttributes: attrs)
                return true
            }
            image.isTemplate = true
            return image
        }
    }

    // MARK: - Drawing Primitives

    private static func drawProviderMark(_ provider: QuotaProvider, in rect: NSRect, color: NSColor) {
        switch provider {
        case .antigravity: drawAntigravityMark(in: rect, color: color)
        case .codex: drawCodexMark(in: rect, color: color)
        }
    }

    private static func drawAntigravityMark(in rect: NSRect, color: NSColor) {
        let x = rect.minX
        let y = rect.minY
        let w = rect.width
        let h = rect.height

        let path = NSBezierPath()
        path.move(to: NSPoint(x: x + w * 0.12, y: y + h * 0.08))
        path.curve(
            to: NSPoint(x: x + w * 0.50, y: y + h * 0.92),
            controlPoint1: NSPoint(x: x + w * 0.25, y: y + h * 0.44),
            controlPoint2: NSPoint(x: x + w * 0.37, y: y + h * 0.92)
        )
        path.curve(
            to: NSPoint(x: x + w * 0.88, y: y + h * 0.08),
            controlPoint1: NSPoint(x: x + w * 0.63, y: y + h * 0.92),
            controlPoint2: NSPoint(x: x + w * 0.75, y: y + h * 0.44)
        )
        path.curve(
            to: NSPoint(x: x + w * 0.50, y: y + h * 0.38),
            controlPoint1: NSPoint(x: x + w * 0.76, y: y + h * 0.22),
            controlPoint2: NSPoint(x: x + w * 0.64, y: y + h * 0.38)
        )
        path.curve(
            to: NSPoint(x: x + w * 0.12, y: y + h * 0.08),
            controlPoint1: NSPoint(x: x + w * 0.36, y: y + h * 0.38),
            controlPoint2: NSPoint(x: x + w * 0.24, y: y + h * 0.22)
        )
        path.close()
        color.setFill()
        path.fill()
    }

    private static func drawCodexMark(in rect: NSRect, color: NSColor) {
        let x = rect.minX
        let y = rect.minY
        let w = rect.width
        let h = rect.height
        let path = NSBezierPath()
        path.lineWidth = max(1.4, w * 0.15)
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.move(to: NSPoint(x: x + w * 0.10, y: y + h * 0.82))
        path.line(to: NSPoint(x: x + w * 0.46, y: y + h * 0.50))
        path.line(to: NSPoint(x: x + w * 0.10, y: y + h * 0.18))
        path.move(to: NSPoint(x: x + w * 0.56, y: y + h * 0.14))
        path.line(to: NSPoint(x: x + w * 0.94, y: y + h * 0.14))
        color.setStroke()
        path.stroke()
    }

    private static func drawBar(rect: NSRect, fraction: Double, fillColor: NSColor, trackColor: NSColor) {
        let radius = rect.height / 2.0
        let trackPath = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        trackColor.setFill()
        trackPath.fill()

        let clamped = max(0, min(1, fraction))
        guard clamped > 0.0001 else { return }

        let fillW = max(rect.height, rect.width * CGFloat(clamped))
        let fillRect = NSRect(x: rect.minX, y: rect.minY, width: min(rect.width, fillW), height: rect.height)
        let fillPath = NSBezierPath(roundedRect: fillRect, xRadius: radius, yRadius: radius)
        fillColor.setFill()
        fillPath.fill()
    }
}
