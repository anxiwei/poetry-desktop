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
    override var isOpaque: Bool { preferences.mode == .artwork || previewWallpaper != nil }
    override var acceptsFirstResponder: Bool { false }

    init(poem: Poem, preferences: Preferences) {
        self.poem = poem
        self.preferences = preferences
        super.init(frame: .zero)
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        bounds.fill(using: .copy)
        guard bounds.width > 0 && bounds.height > 0 else { return }
        if preferences.mode == .artwork {
            if preferences.adaptsAtmosphere {
                let atmosphere = PoemAtmosphere.resolve(poem)
                PoeticLandscape.draw(in: bounds, poem: poem, style: atmosphere, watermark: preferences.showWatermark)
                PoeticLandscape.textClearance(in: bounds, style: atmosphere, position: preferences.position)
            } else { drawLandscape() }
        }
        else if let image = previewWallpaper { drawWallpaper(image) }
        drawPoem()
    }

    private func drawWallpaper(_ image: NSImage) {
        guard image.size.width > 0 && image.size.height > 0 else { return }
        let factor = max(bounds.width / image.size.width, bounds.height / image.size.height)
        let size = NSSize(width: image.size.width * factor, height: image.size.height * factor)
        image.draw(in: NSRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2,
                              width: size.width, height: size.height), from: .zero, operation: .sourceOver, fraction: 1)
    }

    private func drawLandscape() {
        let theme = preferences.theme
        let mood: PoeticMood = theme == .night ? .moon : (theme == .sand ? .autumn : .mountain)
        let style = AtmosphereStyle(mood: mood, isNight: theme == .night,
                                    skyHex: theme.backgroundHex, backgroundHex: theme.backgroundHex,
                                    foregroundHex: theme.foregroundHex, mountainHex: theme.mountainHex,
                                    waterHex: theme.mountainHex, accentHex: theme.mountainHex)
        PoeticLandscape.draw(in: bounds, poem: poem, style: style,
                             watermark: preferences.showWatermark, watermarkText: theme.name)
        PoeticLandscape.textClearance(in: bounds, style: style, position: preferences.position)
    }

    private func drawPoem() {
        let w = bounds.width
        let h = bounds.height
        let overlay = preferences.mode == .overlay
        let artworkInk = preferences.adaptsAtmosphere ? PoemAtmosphere.resolve(poem).foregroundHex : preferences.theme.foregroundHex
        let ink = overlay ? NSColor(hex: preferences.overlayInk == .light ? "FCFAF4" : "252B28") : NSColor(hex: artworkInk)
        let maxWidth = w * 0.79
        let baseSize = w * 0.034 * preferences.fontScale
        var lines = poem.quote.split(separator: "\n").map(String.init)
        var fontSize = baseSize

        func attributes(_ size: CGFloat) -> [NSAttributedString.Key: Any] {
            var attrs = Typography.inkAttributes(preferences.font, weight: preferences.weight, size: size, color: ink)
            attrs[.kern] = size * 0.035
            if overlay {
                let shadow = NSShadow()
                shadow.shadowColor = NSColor.black.withAlphaComponent(preferences.overlayInk == .light ? 0.45 : 0.12)
                shadow.shadowBlurRadius = max(2, size * 0.12)
                shadow.shadowOffset = NSSize(width: 0, height: -1)
                attrs[.shadow] = shadow
            }
            return attrs
        }
        let initialWidth = lines.map { ($0 as NSString).size(withAttributes: attributes(baseSize)).width }.max() ?? 0
        if initialWidth > maxWidth && lines.count == 1 {
            // Break at a natural caesura before making long lines smaller.
            let quote = poem.quote
            let punctuation = quote.indices.filter { "，。；！？、".contains(quote[$0]) }
            if let midpoint = punctuation.min(by: { abs(quote.distance(from: quote.startIndex, to: $0) - quote.count / 2) < abs(quote.distance(from: quote.startIndex, to: $1) - quote.count / 2) }), quote.index(after: midpoint) != quote.endIndex {
                lines = [String(quote[...midpoint]), String(quote[quote.index(after: midpoint)...])]
            }
        }
        let widest = lines.map { ($0 as NSString).size(withAttributes: attributes(fontSize)).width }.max() ?? 1
        if widest > maxWidth { fontSize *= maxWidth / widest }
        let lineHeight = fontSize * 1.5
        let totalHeight = CGFloat(lines.count) * lineHeight
        let centerY = h * preferences.position.verticalFraction
        for (index, line) in lines.enumerated() {
            let attrs = attributes(fontSize)
            let size = (line as NSString).size(withAttributes: attrs)
            let y = centerY + totalHeight / 2 - CGFloat(index + 1) * lineHeight
            (line as NSString).draw(at: NSPoint(x: (w - size.width) / 2, y: y), withAttributes: attrs)
        }

        let smallSize = w * 0.0135 * min(1.3, preferences.fontScale)
        var attrs = Typography.inkAttributes(preferences.font, weight: preferences.weight, size: smallSize, color: ink.withAlphaComponent(0.88))
        attrs[.kern] = smallSize * 0.06
        let title = "「\(poem.title)」" as NSString
        let author = poem.author as NSString
        let titleSize = title.size(withAttributes: attrs)
        let authorAttrs = Typography.inkAttributes(preferences.font, weight: preferences.weight, size: smallSize * 0.9, color: NSColor(hex: "FFF8EB"))
        let authorSize = author.size(withAttributes: authorAttrs)
        let pad = smallSize * 0.32
        let sealWidth = authorSize.width + pad * 2
        let sealHeight = smallSize * 1.38
        let gap = smallSize * 0.65
        let groupWidth = titleSize.width + gap + sealWidth
        let x = (w - groupWidth) / 2
        let y = centerY - totalHeight / 2 - fontSize * 0.65 - sealHeight
        title.draw(at: NSPoint(x: x, y: y + (sealHeight - titleSize.height) / 2), withAttributes: attrs)
        let seal = NSRect(x: x + titleSize.width + gap, y: y, width: sealWidth, height: sealHeight)
        NSColor(hex: "B94C42", alpha: 0.94).setFill()
        NSBezierPath(roundedRect: seal, xRadius: smallSize * 0.1, yRadius: smallSize * 0.1).fill()
        author.draw(at: NSPoint(x: seal.midX - authorSize.width / 2, y: seal.midY - authorSize.height / 2), withAttributes: authorAttrs)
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
