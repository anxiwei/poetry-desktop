import AppKit

let app = NSApplication.shared
Typography.registerBundledFont()

// Local, deterministic render commands use the same view as the real desktop.
if let index = CommandLine.arguments.firstIndex(of: "--render"), CommandLine.arguments.count > index + 1 {
    do {
        guard let url = Bundle.main.url(forResource: "poems", withExtension: "json") else { throw LibraryError.emptyLibrary }
        let poems = try Library.load(from: url)
        var preferences = Preferences()
        if let themeIndex = CommandLine.arguments.firstIndex(of: "--theme"), CommandLine.arguments.count > themeIndex + 1 {
            preferences.followsPoem = false
            preferences.theme = ArtworkTheme(rawValue: CommandLine.arguments[themeIndex + 1]) ?? .vermilion
        }
        if let positionIndex = CommandLine.arguments.firstIndex(of: "--position"), CommandLine.arguments.count > positionIndex + 1 {
            preferences.position = PoemPosition(rawValue: CommandLine.arguments[positionIndex + 1]) ?? .upper
        }
        if let fontIndex = CommandLine.arguments.firstIndex(of: "--font"), CommandLine.arguments.count > fontIndex + 1 {
            preferences.font = PoemFont(rawValue: CommandLine.arguments[fontIndex + 1]) ?? .brush
        }
        if let weightIndex = CommandLine.arguments.firstIndex(of: "--weight"), CommandLine.arguments.count > weightIndex + 1 {
            preferences.fontWeight = PoemWeight(rawValue: CommandLine.arguments[weightIndex + 1]) ?? .medium
        }
        if let scaleIndex = CommandLine.arguments.firstIndex(of: "--font-scale"), CommandLine.arguments.count > scaleIndex + 1,
           let scale = Double(CommandLine.arguments[scaleIndex + 1]), scale.isFinite {
            preferences.fontScale = max(0.6, min(1.6, scale))
        }
        if let layoutIndex = CommandLine.arguments.firstIndex(of: "--layout"), CommandLine.arguments.count > layoutIndex + 1 {
            preferences.layoutDirection = PoemLayout(rawValue: CommandLine.arguments[layoutIndex + 1]) ?? .horizontal
        }
        if let alignIndex = CommandLine.arguments.firstIndex(of: "--align"), CommandLine.arguments.count > alignIndex + 1 {
            preferences.horizontalAlignment = PoemAlignment(rawValue: CommandLine.arguments[alignIndex + 1]) ?? .center
        }
        if CommandLine.arguments.contains("--minimal-punct") {
            preferences.minimalPunctuation = true
        }
        let poem: Poem
        if let poemIndex = CommandLine.arguments.firstIndex(of: "--poem"), CommandLine.arguments.count > poemIndex + 1 {
            poem = poems.first { $0.id == CommandLine.arguments[poemIndex + 1] } ?? poems[0]
        } else { poem = poems[0] }
        func dimension(_ flag: String, fallback: Double) -> Double {
            guard let i = CommandLine.arguments.firstIndex(of: flag), CommandLine.arguments.count > i + 1,
                  let value = Double(CommandLine.arguments[i + 1]), value > 0, value <= 8192 else { return fallback }
            return value
        }
        let canvas = PoemCanvas(poem: poem, preferences: preferences)
        if CommandLine.arguments.contains("--night") { canvas.forceNightOverride = true }
        if CommandLine.arguments.contains("--footer") { canvas.showFooterOverride = true }
        let renderSize = NSSize(width: dimension("--width", fallback: 1600), height: dimension("--height", fallback: 1000))
        guard let png = canvas.png(size: renderSize, scale: 1) else { throw LibraryError.invalidPoem }
        try png.write(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
        print("Rendered: \(poem.title) · \(preferences.adaptsAtmosphere ? PoemAtmosphere.resolve(poem, forceNight: canvas.forceNightOverride ?? false).caption : preferences.theme.name)")
        exit(0)
    } catch { fputs("\(error.localizedDescription)\n", stderr); exit(1) }
}

if let index = CommandLine.arguments.firstIndex(of: "--icon"), CommandLine.arguments.count > index + 1 {
    let size = NSSize(width: 1024, height: 1024)
    let image = NSImage(size: size, flipped: false) { _ in
        NSColor(hex: "F4F0E9").setFill()
        NSBezierPath(roundedRect: NSRect(x: 20, y: 20, width: 984, height: 984), xRadius: 220, yRadius: 220).fill()
        NSColor(hex: "B95E51").setFill()
        NSBezierPath(roundedRect: NSRect(x: 192, y: 180, width: 640, height: 664), xRadius: 64, yRadius: 64).fill()
        let attrs: [NSAttributedString.Key: Any] = [.font: Typography.font(.brush, size: 565), .foregroundColor: NSColor(hex: "FBF4E5")]
        let text = "诗" as NSString
        let measured = text.size(withAttributes: attrs)
        text.draw(at: NSPoint(x: (1024 - measured.width) / 2, y: (1024 - measured.height) / 2), withAttributes: attrs)
        return true
    }
    if let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff), let png = bitmap.representation(using: .png, properties: [:]) {
        do { try png.write(to: URL(fileURLWithPath: CommandLine.arguments[index + 1])); exit(0) }
        catch { fputs("\(error.localizedDescription)\n", stderr) }
    }
    exit(1)
}

MainActor.assumeIsolated {
    let delegate = AppDelegate()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}
