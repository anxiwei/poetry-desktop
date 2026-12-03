import AppKit
import CoreText
import SwiftUI

extension NSColor {
    convenience init(hex: String, alpha: CGFloat = 1) {
        let value = UInt64(hex, radix: 16) ?? 0
        self.init(srgbRed: CGFloat((value >> 16) & 255) / 255,
                  green: CGFloat((value >> 8) & 255) / 255,
                  blue: CGFloat(value & 255) / 255, alpha: alpha)
    }
}

enum Typography {
    static func registerBundledFont() {
        if let url = Bundle.main.url(forResource: "MaShanZheng-Regular", withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        // macOS may keep its downloaded Chinese fonts in its font assets,
        // without activating them globally. Register only in this process.
        let root = URL(fileURLWithPath: "/System/Library/AssetsV2")
        let manager = FileManager.default
        let collections = (try? manager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        for collection in collections where collection.lastPathComponent.hasPrefix("com_apple_MobileAsset_Font") {
            let assets = (try? manager.contentsOfDirectory(at: collection, includingPropertiesForKeys: nil)) ?? []
            for asset in assets {
                for file in ["Xingkai.ttc", "Kaiti.ttc", "Baoli.ttc"] {
                    let url = asset.appendingPathComponent("AssetData").appendingPathComponent(file)
                    if manager.fileExists(atPath: url.path) { CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) }
                }
            }
        }
    }

    static func font(_ style: PoemFont, size: CGFloat, weight: PoemWeight = .light) -> NSFont {
        switch style {
        case .brush:
            return NSFont(name: "MaShanZheng-Regular", size: size)
                ?? NSFont(name: "STXingkaiSC-Bold", size: size)
                ?? NSFont(name: "STXingkai-SC-Bold", size: size)
                ?? NSFont(name: "STKaiti", size: size)
                ?? NSFont(name: "STSongti-SC-Bold", size: size)
                ?? NSFont.systemFont(ofSize: size, weight: .medium)
        case .song:
            let name: String
            switch weight {
            case .light: name = "STSongti-SC-Regular"
            case .medium: name = "STSongti-SC-Bold"
            case .bold: name = "STSongti-SC-Black"
            }
            return NSFont(name: name, size: size)
                ?? NSFont(name: "STSongti-SC-Regular", size: size)
                ?? NSFont.systemFont(ofSize: size, weight: weight == .light ? .regular : .semibold)
        case .modern:
            let nativeWeight: NSFont.Weight = weight == .light ? .light : (weight == .medium ? .medium : .semibold)
            return NSFont.systemFont(ofSize: size, weight: nativeWeight)
        }
    }

    static func inkAttributes(_ style: PoemFont, weight: PoemWeight, size: CGFloat, color: NSColor) -> [NSAttributedString.Key: Any] {
        var attrs: [NSAttributedString.Key: Any] = [.font: font(style, size: size, weight: weight), .foregroundColor: color]
        // The installed calligraphy face has one usable weight. A fine, filled
        // outline preserves its shape; Songti and system fonts use native weights.
        if style == .brush && weight != .light {
            attrs[.strokeColor] = color
            attrs[.strokeWidth] = weight == .medium ? -0.4 : -1.0
        }
        return attrs
    }
}

final class PoemCanvas: NSView {
    var poem: Poem
    var preferences: Preferences
    var previewWallpaper: NSImage?
    var forceNightOverride: Bool?
    var showFooterOverride: Bool?
    override var isOpaque: Bool { preferences.mode == .artwork || previewWallpaper != nil }
    override var acceptsFirstResponder: Bool { false }

    static var isSystemDarkMode: Bool {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }

    init(poem: Poem, preferences: Preferences) {
        self.poem = poem
        self.preferences = preferences
        super.init(frame: .zero)
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    private func resolvedAtmosphere() -> AtmosphereStyle {
        let shouldForceNight = forceNightOverride ?? (preferences.adaptsSystemAppearance && Self.isSystemDarkMode)
        if preferences.adaptsAtmosphere {
            return PoemAtmosphere.resolve(poem, forceNight: shouldForceNight)
        }
        let theme = preferences.theme
        if shouldForceNight && theme != .night {
            let mood: PoeticMood = theme == .sand ? .autumn : .mountain
            return PoemAtmosphere.style(for: mood, night: true)
        }
        let mood: PoeticMood = theme == .night ? .moon : (theme == .sand ? .autumn : .mountain)
        return AtmosphereStyle(mood: mood, isNight: theme == .night,
                               skyHex: theme.backgroundHex, backgroundHex: theme.backgroundHex,
                               foregroundHex: theme.foregroundHex, mountainHex: theme.mountainHex,
                               waterHex: theme.mountainHex, accentHex: theme.mountainHex)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        bounds.fill(using: .copy)
        guard bounds.width > 0 && bounds.height > 0 else { return }
        let style = resolvedAtmosphere()
        let isVertical = preferences.layout == .vertical
        if preferences.mode == .artwork {
            let watermarkLabel = preferences.adaptsAtmosphere ? style.mood.name : preferences.theme.name
            let showFooter = showFooterOverride ?? preferences.showsFooterBrand
            PoeticLandscape.draw(in: bounds, poem: poem, style: style,
                                 watermark: preferences.showWatermark, watermarkText: watermarkLabel,
                                 showFooter: showFooter, verticalText: isVertical)
            PoeticLandscape.textClearance(in: bounds, style: style, position: preferences.position)
        } else if let image = previewWallpaper {
            drawWallpaper(image)
        }
        if isVertical {
            drawVerticalPoem(style: style)
        } else {
            drawHorizontalPoem(style: style)
        }
    }

    private func drawWallpaper(_ image: NSImage) {
        guard image.size.width > 0 && image.size.height > 0 else { return }
        let factor = max(bounds.width / image.size.width, bounds.height / image.size.height)
        let size = NSSize(width: image.size.width * factor, height: image.size.height * factor)
        image.draw(in: NSRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2,
                              width: size.width, height: size.height), from: .zero, operation: .sourceOver, fraction: 1)
    }

    private func textInk(for style: AtmosphereStyle) -> NSColor {
        if preferences.mode == .overlay {
            return NSColor(hex: preferences.overlayInk == .light ? "FCFAF4" : "252B28")
        }
        return NSColor(hex: style.foregroundHex)
    }

    private func sealColor(for style: AtmosphereStyle) -> NSColor {
        let darkBackground = (preferences.mode == .artwork && style.isNight)
            || (preferences.mode == .overlay && preferences.overlayInk == .light)
        return darkBackground ? NSColor(hex: "9E433B", alpha: 0.88) : NSColor(hex: "B94C42", alpha: 0.92)
    }

    private func textAttributes(size: CGFloat, color: NSColor, kernFactor: CGFloat = 0.035) -> [NSAttributedString.Key: Any] {
        var attrs = Typography.inkAttributes(preferences.font, weight: preferences.weight, size: size, color: color)
        attrs[.kern] = size * kernFactor
        if preferences.mode == .overlay {
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(preferences.overlayInk == .light ? 0.45 : 0.14)
            shadow.shadowBlurRadius = max(2, size * 0.12)
            shadow.shadowOffset = NSSize(width: 0, height: -1)
            attrs[.shadow] = shadow
        }
        return attrs
    }

    private func drawHorizontalPoem(style: AtmosphereStyle) {
        let w = bounds.width
        let h = bounds.height
        let ink = textInk(for: style)
        let leftAligned = preferences.alignment == .left
        let maxWidth: CGFloat = leftAligned ? w * 0.62 : w * 0.76
        let fontScale = CGFloat(preferences.fontScale)
        let baseSize: CGFloat = w * 0.034 * fontScale
        var lines = PoemLineFormatter.formatLines(
            quote: poem.quote,
            layout: .horizontal,
            minimalPunctuation: preferences.usesMinimalPunctuation
        )
        if lines.isEmpty { lines = [poem.quote] }

        var fontSize: CGFloat = baseSize
        let widest = lines.map { ($0 as NSString).size(withAttributes: textAttributes(size: fontSize, color: ink)).width }.max() ?? 1
        if widest > maxWidth { fontSize *= maxWidth / widest }
        let lineHeight: CGFloat = fontSize * 1.52
        let totalHeight: CGFloat = CGFloat(lines.count) * lineHeight
        let centerY: CGFloat = h * CGFloat(preferences.position.verticalFraction)
        let anchorX: CGFloat = w * CGFloat(preferences.alignment.horizontalFraction)
        let minMargin: CGFloat = w * 0.06
        let attrs = textAttributes(size: fontSize, color: ink)

        for (index, line) in lines.enumerated() {
            let nsLine = line as NSString
            let size = nsLine.size(withAttributes: attrs)
            // Optical centering: hang trailing punctuation slightly past center so glyphs look balanced.
            var opticalShift: CGFloat = 0
            if let last = line.last, PoemLineFormatter.hangingPunctuation.contains(last) {
                let punctWidth = (String(last) as NSString).size(withAttributes: attrs).width
                opticalShift = punctWidth * 0.42
            }
            let rawX: CGFloat = anchorX - size.width / 2 + opticalShift
            let maxX: CGFloat = w - minMargin - size.width
            let x: CGFloat = max(minMargin, min(maxX, rawX))
            let y: CGFloat = centerY + totalHeight / 2 - CGFloat(index + 1) * lineHeight
            nsLine.draw(at: NSPoint(x: x, y: y), withAttributes: attrs)
        }

        let smallScale: CGFloat = min(1.3, fontScale)
        let smallSize: CGFloat = w * 0.0135 * smallScale
        let titleAttrs = textAttributes(size: smallSize, color: ink.withAlphaComponent(0.86), kernFactor: 0.06)
        let title = "《\(poem.compactTitle)》" as NSString
        let author = poem.author as NSString
        let titleSize = title.size(withAttributes: titleAttrs)
        var authorAttrs = Typography.inkAttributes(preferences.font, weight: preferences.weight, size: smallSize * 0.88, color: NSColor(hex: "FFF8EB"))
        authorAttrs[.kern] = smallSize * 0.07
        let authorSize = author.size(withAttributes: authorAttrs)
        let padX: CGFloat = smallSize * 0.44
        let sealWidth: CGFloat = authorSize.width + padX * 2
        let sealHeight: CGFloat = smallSize * 1.42
        let gap: CGFloat = smallSize * 0.60
        let groupWidth: CGFloat = titleSize.width + gap + sealWidth
        let rawGroupX: CGFloat = anchorX - groupWidth / 2
        let maxGroupX: CGFloat = w - minMargin - groupWidth
        let x: CGFloat = max(minMargin, min(maxGroupX, rawGroupX))
        let y: CGFloat = centerY - totalHeight / 2 - fontSize * 0.62 - sealHeight
        title.draw(at: NSPoint(x: x, y: y + (sealHeight - titleSize.height) / 2), withAttributes: titleAttrs)
        let seal = NSRect(x: x + titleSize.width + gap, y: y, width: sealWidth, height: sealHeight)
        sealColor(for: style).setFill()
        NSBezierPath(roundedRect: seal, xRadius: smallSize * 0.14, yRadius: smallSize * 0.14).fill()
        author.draw(at: NSPoint(x: seal.midX - authorSize.width / 2, y: seal.midY - authorSize.height / 2), withAttributes: authorAttrs)
    }

    private func drawVerticalPoem(style: AtmosphereStyle) {
        let w = bounds.width
        let h = bounds.height
        let ink = textInk(for: style)
        var columns = PoemLineFormatter.formatLines(
            quote: poem.quote,
            layout: .vertical,
            minimalPunctuation: preferences.usesMinimalPunctuation
        )
        if columns.isEmpty { columns = [poem.quote] }

        let maxColumnChars = columns.map { $0.count }.max() ?? 1
        let maxColumnHeight: CGFloat = h * 0.64
        let fontScale = CGFloat(preferences.fontScale)
        var fontSize: CGFloat = min(w, h) * 0.052 * fontScale
        let estimatedHeight: CGFloat = CGFloat(maxColumnChars) * fontSize * 1.15
        if estimatedHeight > maxColumnHeight {
            fontSize *= maxColumnHeight / estimatedHeight
        }
        let colStep: CGFloat = fontSize * 1.68
        let charStep: CGFloat = fontSize * 1.14
        let smallSize: CGFloat = max(11, fontSize * 0.36)
        let attributionColWidth: CGFloat = smallSize * 1.9
        let bodyWidth: CGFloat = CGFloat(columns.count) * colStep
        let totalBlockWidth: CGFloat = bodyWidth + attributionColWidth + fontSize * 0.55

        let anchorX: CGFloat = w * CGFloat(preferences.alignment.horizontalFraction)
        let minMargin: CGFloat = w * 0.08
        let maxBlockLeft: CGFloat = w - minMargin - totalBlockWidth
        let rawBlockLeft: CGFloat = anchorX - totalBlockWidth / 2
        let blockLeft: CGFloat = max(minMargin, min(maxBlockLeft, rawBlockLeft))
        let rightmostColX: CGFloat = blockLeft + totalBlockWidth - colStep * 0.5

        let colHeights: [CGFloat] = columns.map { col in
            col.reduce(CGFloat(0)) { acc, ch in
                if ch == " " || ch == "　" { return acc + fontSize * 0.45 }
                if "，。！？；".contains(ch) { return acc + fontSize * 0.68 }
                return acc + charStep
            }
        }
        let tallest: CGFloat = colHeights.max() ?? fontSize
        let rawCenterY: CGFloat = h * CGFloat(preferences.position.verticalFraction)
        let minTopY: CGFloat = h * 0.18 + tallest
        let desiredTopY: CGFloat = rawCenterY + tallest * 0.5
        let clampedLowerTopY: CGFloat = max(minTopY, desiredTopY)
        let topY: CGFloat = min(h * 0.86, clampedLowerTopY)
        let attrs = textAttributes(size: fontSize, color: ink, kernFactor: 0)
        let punctAttrs = textAttributes(size: fontSize * 0.78, color: ink.withAlphaComponent(0.86), kernFactor: 0)

        for (colIndex, col) in columns.enumerated() {
            let colCenterX: CGFloat = rightmostColX - CGFloat(colIndex) * colStep
            var cursorY: CGFloat = topY
            for ch in col {
                if ch == " " || ch == "　" {
                    cursorY -= fontSize * 0.45
                    continue
                }
                let isPunct = "，。！？；".contains(ch)
                let activeAttrs = isPunct ? punctAttrs : attrs
                let glyph = String(ch) as NSString
                let size = glyph.size(withAttributes: activeAttrs)
                let step: CGFloat = isPunct ? fontSize * 0.68 : charStep
                let xOffset: CGFloat = isPunct ? fontSize * 0.24 : 0
                let drawY: CGFloat = cursorY - step + (step - size.height) / 2
                glyph.draw(at: NSPoint(x: colCenterX - size.width / 2 + xOffset, y: drawY), withAttributes: activeAttrs)
                cursorY -= step
            }
        }

        // Draw vertical title and traditional vertical vermilion seal on the left side.
        let attrColX: CGFloat = blockLeft + attributionColWidth * 0.5
        let titleChars = Array("︽\(poem.compactTitle)︾")
        let titleAttrs = textAttributes(size: smallSize, color: ink.withAlphaComponent(0.84), kernFactor: 0)
        let titleStep: CGFloat = smallSize * 1.15
        let authorChars = Array(poem.author)
        let authorAttrs = Typography.inkAttributes(preferences.font, weight: preferences.weight, size: smallSize * 0.88, color: NSColor(hex: "FFF8EB"))
        let authorStep: CGFloat = smallSize * 0.98
        let sealPadY: CGFloat = smallSize * 0.36
        let sealWidth: CGFloat = smallSize * 1.48
        let sealHeight: CGFloat = CGFloat(authorChars.count) * authorStep + sealPadY * 2
        let titleHeight: CGFloat = CGFloat(titleChars.count) * titleStep
        let attrTotalHeight: CGFloat = titleHeight + smallSize * 0.8 + sealHeight
        let attrUpperBound: CGFloat = topY - fontSize * 0.35
        let attrLowerBound: CGFloat = h * 0.14 + attrTotalHeight
        let attrAlignedTop: CGFloat = topY - tallest + attrTotalHeight
        let attrTopY: CGFloat = min(attrUpperBound, max(attrLowerBound, attrAlignedTop))

        var cursorY = attrTopY
        for ch in titleChars {
            let glyph = String(ch) as NSString
            let size = glyph.size(withAttributes: titleAttrs)
            glyph.draw(at: NSPoint(x: attrColX - size.width / 2, y: cursorY - titleStep + (titleStep - size.height) / 2), withAttributes: titleAttrs)
            cursorY -= titleStep
        }

        let sealTop = cursorY - smallSize * 0.7
        let seal = NSRect(x: attrColX - sealWidth / 2, y: sealTop - sealHeight, width: sealWidth, height: sealHeight)
        sealColor(for: style).setFill()
        NSBezierPath(roundedRect: seal, xRadius: smallSize * 0.16, yRadius: smallSize * 0.16).fill()
        var authorY = seal.maxY - sealPadY
        for ch in authorChars {
            let glyph = String(ch) as NSString
            let size = glyph.size(withAttributes: authorAttrs)
            glyph.draw(at: NSPoint(x: seal.midX - size.width / 2, y: authorY - authorStep + (authorStep - size.height) / 2), withAttributes: authorAttrs)
            authorY -= authorStep
        }
    }

    func png(size: NSSize, scale: CGFloat = 2) -> Data? {
        frame = NSRect(origin: .zero, size: size)
        let width = Int(size.width * scale), height = Int(size.height * scale)
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        draw(bounds)
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }
}

struct CanvasPreview: NSViewRepresentable {
    var poem: Poem
    var preferences: Preferences
    var wallpaper: NSImage?
    func makeNSView(context: Context) -> PoemCanvas { PoemCanvas(poem: poem, preferences: preferences) }
    func updateNSView(_ view: PoemCanvas, context: Context) {
        view.poem = poem
        view.preferences = preferences
        view.previewWallpaper = wallpaper
        view.needsDisplay = true
    }
}
