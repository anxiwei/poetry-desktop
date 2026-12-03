import AppKit

enum PoeticLandscape {
    static func draw(in bounds: NSRect, poem: Poem, style: AtmosphereStyle, watermark: Bool, watermarkText: String? = nil, showFooter: Bool = false, verticalText: Bool = false) {
        let w = bounds.width, h = bounds.height
        let seed = PoemAtmosphere.seed(for: poem)
        let sky = NSColor(hex: style.skyHex)
        let base = NSColor(hex: style.backgroundHex)
        NSGradient(starting: sky, ending: base)?.draw(in: bounds, angle: -90)
        paperGrain(bounds, color: NSColor(hex: style.foregroundHex), alpha: 0.028, count: 1400, salt: 17)

        switch style.mood {
        case .rain:
            rainCourtyard(bounds, style: style, seed: seed)
        case .moon:
            moonLake(bounds, style: style, seed: seed)
        case .autumn:
            autumnGrove(bounds, style: style, seed: seed)
        case .snow:
            snowSilence(bounds, style: style, seed: seed, waterScene: poem.quote.contains("舟") || poem.quote.contains("江"))
        case .spring:
            springGarden(bounds, style: style, seed: seed)
        case .river:
            riverBend(bounds, style: style, seed: seed)
        case .dusk:
            duskPavilion(bounds, style: style, seed: seed)
        case .mountain:
            inkCliffs(bounds, style: style, seed: seed)
        }

        // Subtle paper fiber pass over landscape elements to unify vector layers and break gradient banding.
        paperGrain(bounds, color: NSColor(hex: style.foregroundHex), alpha: style.isNight ? 0.022 : 0.018, count: 1100, salt: 97)

        if watermark { drawWatermark(watermarkText ?? style.mood.name, bounds: bounds, style: style, verticalText: verticalText) }
        if showFooter {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: w * 0.0065), .kern: w * 0.0013,
                .foregroundColor: NSColor(hex: style.foregroundHex, alpha: 0.25)
            ]
            let footer = "诗 在 桌 面" as NSString
            let size = footer.size(withAttributes: attrs)
            footer.draw(at: NSPoint(x: (w - size.width) / 2, y: h * 0.075), withAttributes: attrs)
        }
    }

    static func textClearance(in bounds: NSRect, style: AtmosphereStyle, position: PoemPosition) {
        let color = NSColor(hex: style.backgroundHex)
        let strength: CGFloat = position == .upper ? 0.25 : 0.64
        let gradient = NSGradient(colorsAndLocations: (color.withAlphaComponent(0), 0),
                                  (color.withAlphaComponent(strength), 0.45),
                                  (color.withAlphaComponent(strength), 0.68),
                                  (color.withAlphaComponent(0), 1))
        let rect = NSRect(x: 0, y: bounds.height * (position.verticalFraction - 0.22),
                          width: bounds.width, height: bounds.height * 0.36)
        gradient?.draw(in: rect, angle: 90)
    }

    private static func random(_ index: Int, _ seed: UInt64) -> CGFloat {
        var value = seed &+ UInt64(index) &* 0x9E3779B97F4A7C15
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return CGFloat((value ^ (value >> 31)) & 65535) / 65535
    }

    private static func point(_ b: NSRect, _ x: CGFloat, _ y: CGFloat) -> NSPoint {
        NSPoint(x: b.width * x, y: b.height * y)
    }

    private static func cubicPoint(_ t: CGFloat, _ p0: NSPoint, _ p1: NSPoint, _ p2: NSPoint, _ p3: NSPoint) -> NSPoint {
        let u = 1 - t
        let x = u*u*u*p0.x + 3*u*u*t*p1.x + 3*u*t*t*p2.x + t*t*t*p3.x
        let y = u*u*u*p0.y + 3*u*u*t*p1.y + 3*u*t*t*p2.y + t*t*t*p3.y
        return NSPoint(x: x, y: y)
    }

    private static func polygon(_ b: NSRect, _ coordinates: [(CGFloat, CGFloat)], color: NSColor) {
        guard let first = coordinates.first else { return }
        let path = NSBezierPath()
        path.move(to: point(b, first.0, first.1))
        for pair in coordinates.dropFirst() { path.line(to: point(b, pair.0, pair.1)) }
        path.close(); color.setFill(); path.fill()
    }

    private static func line(_ b: NSRect, from: (CGFloat, CGFloat), to: (CGFloat, CGFloat), color: NSColor, width: CGFloat = 0.0006) {
        let path = NSBezierPath()
        path.lineWidth = max(0.5, b.width * width)
        path.move(to: point(b, from.0, from.1)); path.line(to: point(b, to.0, to.1))
        color.setStroke(); path.stroke()
    }

    private static func rainCourtyard(_ b: NSRect, style: AtmosphereStyle, seed: UInt64) {
        water(b, style: style, horizon: 0.15, seed: seed)
        rain(b, style: style, seed: seed)
        let ink = NSColor(hex: style.foregroundHex)
        let roof = NSBezierPath()
        roof.move(to: point(b, 0, 0.95))
        roof.curve(to: point(b, 0.32, 0.875), controlPoint1: point(b, 0.15, 0.932), controlPoint2: point(b, 0.23, 0.886))
        roof.curve(to: point(b, 0.295, 0.903), controlPoint1: point(b, 0.312, 0.886), controlPoint2: point(b, 0.302, 0.899))
        roof.curve(to: point(b, 0.09, 1.01), controlPoint1: point(b, 0.20, 0.931), controlPoint2: point(b, 0.16, 0.975))
        roof.line(to: point(b, 0, 1.01)); roof.close()
        ink.withAlphaComponent(0.23).setFill(); roof.fill()
        line(b, from: (0.046, 0.08), to: (0.046, 0.93), color: ink.withAlphaComponent(0.20), width: 0.004)
        line(b, from: (0.058, 0.08), to: (0.058, 0.93), color: ink.withAlphaComponent(0.07), width: 0.001)
        for i in 0..<8 {
            let x = 0.075 + CGFloat(i) * 0.026
            line(b, from: (x, 0.948 - CGFloat(i) * 0.008), to: (x + 0.016, 0.928 - CGFloat(i) * 0.006), color: ink.withAlphaComponent(0.13), width: 0.001)
        }
        // The window is deliberately cropped at the screen edge, leaving the poem open.
        let frame = NSRect(x: b.width * 0.92, y: b.height * 0.25, width: b.width * 0.095, height: b.height * 0.58)
        ink.withAlphaComponent(0.19).setStroke()
        let outline = NSBezierPath(rect: frame); outline.lineWidth = b.width * 0.0022; outline.stroke()
        for i in 1...3 {
            let x = 0.92 + CGFloat(i) * 0.027
            line(b, from: (x, 0.25), to: (x, 0.83), color: ink.withAlphaComponent(0.12), width: 0.001)
        }
        for i in 1...5 {
            let y = 0.25 + CGFloat(i) * 0.095
            line(b, from: (0.92, y), to: (1.015, y), color: ink.withAlphaComponent(0.12), width: 0.001)
        }
        polygon(b, [(0,0),(0.23,0),(0.41,0.15),(0.35,0.15),(0.04,0.03)], color: ink.withAlphaComponent(0.035))
        for i in 0..<6 {
            let t = CGFloat(i) / 6
            let x = 0.15 + t * 0.25
            let y = 0.025 + t * 0.11
            let width = 0.065 * (1 - t * 0.65)
            polygon(b, [(x,y),(x+width,y+0.006),(x+width*0.86,y+0.021),(x+0.009,y+0.018)], color: ink.withAlphaComponent(0.085))
        }
        bamboo(b, style: style, seed: seed)
    }

    private static func moonLake(_ b: NSRect, style: AtmosphereStyle, seed: UInt64) {
        moon(b, style: style, seed: seed)
        water(b, style: style, horizon: 0.29, seed: seed)
        line(b, from: (0,0.29), to: (1,0.29), color: NSColor(hex: style.mountainHex, alpha: 0.13))
        polygon(b, [(0,0),(0.22,0),(0.20,0.055),(0.14,0.105),(0.07,0.14),(0,0.15)], color: NSColor(hex: style.skyHex, alpha: 0.42))
        polygon(b, [(0.85,0.28),(0.90,0.315),(0.94,0.30),(0.98,0.32),(1,0.31),(1,0.25)], color: NSColor(hex: style.mountainHex, alpha: 0.16))
        reflection(b, style: style, x: moonX(seed), seed: seed)
        boat(b, x: 0.53, y: 0.17, color: NSColor(hex: style.foregroundHex, alpha: 0.40))
        reeds(b, style: style, seed: seed, side: -1)
    }

    private static func autumnGrove(_ b: NSRect, style: AtmosphereStyle, seed: UInt64) {
        NSColor(hex: style.mountainHex, alpha: 0.055).setFill()
        NSRect(x: 0, y: 0, width: b.width, height: b.height * 0.16).fill()
        let path = NSBezierPath()
        path.move(to: point(b, 0.25, 0))
        path.curve(to: point(b, 0.455, 0.145), controlPoint1: point(b, 0.37, 0.05), controlPoint2: point(b, 0.41, 0.105))
        path.curve(to: point(b, 0.49, 0.23), controlPoint1: point(b, 0.475, 0.175), controlPoint2: point(b, 0.475, 0.21))
        path.line(to: point(b, 0.502, 0.23))
        path.curve(to: point(b, 0.505, 0.14), controlPoint1: point(b, 0.502, 0.205), controlPoint2: point(b, 0.515, 0.17))
        path.curve(to: point(b, 0.525, 0), controlPoint1: point(b, 0.495, 0.095), controlPoint2: point(b, 0.54, 0.045))
        path.close(); NSColor(hex: style.accentHex, alpha: 0.12).setFill(); path.fill()
        // Blend the far end of the path gently into horizon mist.
        let mist = NSGradient(colorsAndLocations:
            (NSColor(hex: style.backgroundHex, alpha: 0), 0),
            (NSColor(hex: style.backgroundHex, alpha: 0.85), 0.72),
            (NSColor(hex: style.backgroundHex, alpha: 0), 1))
        mist?.draw(in: NSRect(x: b.width * 0.36, y: b.height * 0.14, width: b.width * 0.28, height: b.height * 0.13), angle: 90)
        tree(b, root: (0.07, 0), height: 0.78, spread: 0.19, style: style, seed: seed, foliage: true, snow: false)
        tree(b, root: (0.965, 0.02), height: 0.62, spread: 0.16, style: style, seed: seed &+ 19, foliage: true, snow: false)
        tree(b, root: (0.17, 0.12), height: 0.41, spread: 0.10, style: style, seed: seed &+ 42, foliage: true, snow: false, opacity: 0.22)
        fallingLeaves(b, style: style, seed: seed)
        for i in 0..<32 {
            let x = random(i + 1800, seed) * b.width
            let y = random(i + 1850, seed) * b.height * 0.14
            leaf(at: NSPoint(x: x, y: y), length: b.width * 0.005, angle: random(i + 1900, seed) * .pi, color: NSColor(hex: style.accentHex, alpha: 0.20))
        }
    }

    private static func snowSilence(_ b: NSRect, style: AtmosphereStyle, seed: UInt64, waterScene: Bool) {
        if waterScene { water(b, style: style, horizon: 0.20, seed: seed) }
        let snowFill = style.isNight ? NSColor(hex: style.foregroundHex, alpha: 0.14) : NSColor.white.withAlphaComponent(0.55)
        let field = NSBezierPath()
        field.move(to: .zero)
        field.line(to: point(b, 0, 0.22))
        field.curve(to: point(b, 0.48, 0.09), controlPoint1: point(b, 0.18, 0.22), controlPoint2: point(b, 0.25, 0.09))
        field.line(to: point(b, waterScene ? 0.42 : 1, 0))
        field.close(); snowFill.setFill(); field.fill()
        tree(b, root: (0.075, 0.025), height: 0.59, spread: 0.21, style: style, seed: seed, foliage: false, snow: true)
        if waterScene {
            boat(b, x: 0.55, y: 0.12, color: NSColor(hex: style.foregroundHex, alpha: 0.58))
            line(b, from: (0.39,0.085), to: (0.77,0.085), color: NSColor(hex: style.mountainHex, alpha: 0.09))
        }
        // Layered distant snow ridges instead of a single blocky polygon.
        polygon(b, [(0.74, 0.02), (0.80, 0.068), (0.84, 0.058), (0.89, 0.098), (0.93, 0.078), (0.97, 0.086), (1.0, 0.055), (1.0, 0.01)], color: NSColor(hex: style.mountainHex, alpha: 0.14))
        polygon(b, [(0.83, 0.015), (0.88, 0.064), (0.915, 0.092), (0.945, 0.070), (0.98, 0.042), (1.0, 0.015)], color: NSColor(hex: style.mountainHex, alpha: 0.21))
        let capColor = style.isNight ? NSColor(hex: style.foregroundHex, alpha: 0.30) : NSColor.white.withAlphaComponent(0.82)
        polygon(b, [(0.88, 0.064), (0.915, 0.092), (0.945, 0.070), (0.926, 0.076), (0.912, 0.068), (0.896, 0.071)], color: capColor)
        snowflakes(b, seed: seed)
    }

    private static func tree(_ b: NSRect, root: (CGFloat, CGFloat), height: CGFloat, spread: CGFloat, style: AtmosphereStyle, seed: UInt64, foliage: Bool, snow: Bool, opacity: CGFloat = 0.43) {
        let base = point(b, root.0, root.1)
        let top = point(b, root.0 + (root.0 < 0.5 ? 0.024 : -0.021), root.1 + height)
        let c1 = point(b, root.0 - 0.018, root.1 + height * 0.30)
        let c2 = point(b, root.0 + 0.030, root.1 + height * 0.72)
        let ink = NSColor(hex: style.foregroundHex, alpha: opacity)
        let trunk = NSBezierPath()
        trunk.lineWidth = b.width * 0.0022
        trunk.lineCapStyle = .round
        trunk.move(to: base); trunk.curve(to: top, controlPoint1: c1, controlPoint2: c2)
        ink.setStroke(); trunk.stroke()
        for i in 0..<13 {
            let t = 0.30 + CGFloat(i) / 13 * 0.65
            let u = 1 - t
            let x = u*u*u*base.x + 3*u*u*t*c1.x + 3*u*t*t*c2.x + t*t*t*top.x
            let y = u*u*u*base.y + 3*u*u*t*c1.y + 3*u*t*t*c2.y + t*t*t*top.y
            let direction: CGFloat = i % 2 == 0 ? -1 : 1
            let reach = b.width * spread * (1.1 - t) * (0.55 + random(i + 2000, seed) * 0.45)
            let end = NSPoint(x: x + direction * reach, y: y + b.height * height * (0.10 + random(i + 2040, seed) * 0.12))
            let fork = NSPoint(x: x + direction * reach * 0.50, y: y + b.height * height * 0.085)
            let twig = NSBezierPath(); twig.lineCapStyle = .round
            twig.lineWidth = max(0.65, b.width * 0.0011 * (1 - t * 0.55))
            let branchBase = NSPoint(x: x, y: y)
            let control = NSPoint(x: end.x, y: end.y - b.height * 0.025)
            twig.move(to: branchBase); twig.curve(to: end, controlPoint1: fork, controlPoint2: control)
            ink.setStroke(); twig.stroke()
            for j in 0..<3 {
                let fraction = 0.38 + CGFloat(j) * 0.20
                let start = cubicPoint(fraction, branchBase, fork, control, end)
                let finish = NSPoint(x: start.x + direction * reach * 0.22, y: start.y + b.height * 0.035)
                let small = NSBezierPath(); small.lineWidth = max(0.5, b.width * 0.00045)
                small.move(to: start); small.line(to: finish); small.stroke()
                if foliage {
                    for k in 0..<3 {
                        let center = NSPoint(x: finish.x + (random(i * 10 + j * 3 + k + 2100, seed) - 0.5) * b.width * 0.025,
                                             y: finish.y + (random(i * 10 + j * 3 + k + 2250, seed) - 0.5) * b.height * 0.018)
                        leaf(at: center, length: b.width * (0.005 + random(i + j + k + 2400, seed) * 0.005), angle: random(i + j + k + 2500, seed) * .pi * 2,
                             color: NSColor(hex: (i + j) % 3 == 0 ? style.mountainHex : style.accentHex, alpha: opacity * 0.80))
                    }
                }
            }
            if snow {
                let transform = NSAffineTransform(); transform.translateX(by: 0, yBy: b.height * 0.002)
                twig.transform(using: transform as AffineTransform)
                twig.lineWidth *= 0.75
                NSColor.white.withAlphaComponent(0.88).setStroke(); twig.stroke()
            }
        }
    }

    private static func bamboo(_ b: NSRect, style: AtmosphereStyle, seed: UInt64) {
        polygon(b, [(0.091,0.08),(0.139,0.08),(0.147,0.135),(0.084,0.135)], color: NSColor(hex: style.mountainHex, alpha: 0.27))
        for i in 0..<4 {
            let x = 0.096 + CGFloat(i) * 0.012
            let top = 0.27 + random(i + 2700, seed) * 0.13
            line(b, from: (x,0.13), to: (x + CGFloat(i - 2) * 0.008,top), color: NSColor(hex: style.foregroundHex, alpha: 0.30))
            for j in 0..<5 {
                let y = 0.17 + CGFloat(j) / 5 * (top - 0.17)
                leaf(at: point(b, x, y), length: b.width * 0.023, angle: j % 2 == 0 ? 0.5 : 2.5, color: NSColor(hex: style.mountainHex, alpha: 0.45))
            }
        }
    }

    private static func springGarden(_ b: NSRect, style: AtmosphereStyle, seed: UInt64) {
        NSGradient(starting: NSColor(hex: style.mountainHex, alpha: 0), ending: NSColor(hex: style.mountainHex, alpha: 0.13))?
            .draw(in: NSRect(x: 0, y: 0, width: b.width, height: b.height * 0.15), angle: -90)
        let trunk = NSBezierPath()
        trunk.move(to: point(b, -0.01, 0))
        trunk.curve(to: point(b, 0.155, 0.91), controlPoint1: point(b, 0.06, 0.27), controlPoint2: point(b, 0.025, 0.79))
        trunk.lineWidth = b.width * 0.0028; trunk.lineCapStyle = .round
        NSColor(hex: style.mountainHex, alpha: 0.32).setStroke(); trunk.stroke()
        for i in 0..<9 {
            let x = 0.07 + CGFloat(i) * 0.014
            let top = 0.83 + random(i + 2800, seed) * 0.06
            let bottom = 0.33 + random(i + 2840, seed) * 0.22
            let stem = NSBezierPath()
            let start = point(b, 0.11, 0.87)
            let c1 = point(b, x, top)
            let c2 = point(b, x - 0.025, bottom + 0.16)
            let end = point(b, x + 0.015, bottom)
            stem.move(to: start)
            stem.curve(to: end, controlPoint1: c1, controlPoint2: c2)
            stem.lineWidth = max(0.6, b.width * 0.00055)
            NSColor(hex: style.mountainHex, alpha: 0.24).setStroke(); stem.stroke()
            for j in 0..<9 {
                let anchor = cubicPoint(0.20 + CGFloat(j) / 9 * 0.74, start, c1, c2, end)
                leaf(at: anchor, length: b.width * 0.010, angle: j % 2 == 0 ? -0.8 : 3.8, color: NSColor(hex: style.mountainHex, alpha: 0.38))
            }
        }
        branch(b, style: style, seed: seed, blossoms: true)
        birds(b, style: style, seed: seed, count: 2)
        for i in 0..<18 {
            let x = random(i + 2900, seed) * b.width
            let y = random(i + 2940, seed) * b.height * 0.12
            leaf(at: NSPoint(x: x, y: y), length: b.width * 0.004, angle: random(i + 2970, seed) * .pi,
                 color: NSColor(hex: style.accentHex, alpha: 0.28))
        }
    }

    private static func riverBend(_ b: NSRect, style: AtmosphereStyle, seed: UInt64) {
        water(b, style: style, horizon: 0.42, seed: seed)
        let right = NSBezierPath()
        right.move(to: point(b, 1, 0)); right.line(to: point(b, 1, 0.47))
        right.curve(to: point(b, 0.60, 0.36), controlPoint1: point(b, 0.81, 0.45), controlPoint2: point(b, 0.69, 0.43))
        right.curve(to: point(b, 0.82, 0.17), controlPoint1: point(b, 0.57, 0.30), controlPoint2: point(b, 0.81, 0.24))
        right.curve(to: point(b, 0.85, 0), controlPoint1: point(b, 0.87, 0.12), controlPoint2: point(b, 0.92, 0.06))
        right.close(); NSColor(hex: style.mountainHex, alpha: 0.22).setFill(); right.fill()
        let left = NSBezierPath()
        left.move(to: .zero); left.line(to: point(b, 0, 0.22))
        left.curve(to: point(b, 0.20, 0.14), controlPoint1: point(b, 0.07, 0.18), controlPoint2: point(b, 0.18, 0.21))
        left.curve(to: point(b, 0.24, 0), controlPoint1: point(b, 0.16, 0.10), controlPoint2: point(b, 0.30, 0.04))
        left.close(); NSColor(hex: style.mountainHex, alpha: 0.27).setFill(); left.fill()
        polygon(b, [(0.83,0.43),(0.86,0.49),(0.88,0.51),(0.91,0.49),(0.935,0.52),(0.95,0.49),(0.97,0.44),(1,0.43)], color: NSColor(hex: style.mountainHex, alpha: 0.14))
        boat(b, x: 0.38, y: 0.24, color: NSColor(hex: style.foregroundHex, alpha: 0.66))
        reeds(b, style: style, seed: seed, side: -1)
        birds(b, style: style, seed: seed, count: 3)
    }

    private static func duskPavilion(_ b: NSRect, style: AtmosphereStyle, seed: UInt64) {
        sunset(b, style: style)
        NSGradient(starting: NSColor(hex: style.mountainHex, alpha: 0), ending: NSColor(hex: style.mountainHex, alpha: 0.15))?
            .draw(in: NSRect(x: 0, y: 0, width: b.width, height: b.height * 0.23), angle: -90)
        line(b, from: (0.10,0.13), to: (0.96,0.13), color: NSColor(hex: style.mountainHex, alpha: 0.10))
        pavilion(b, x: 0.80, y: 0.11, width: 0.13, height: 0.23, style: style)
        tree(b, root: (0.035,0.01), height: 0.37, spread: 0.13, style: style, seed: seed, foliage: false, snow: false, opacity: 0.22)
        birds(b, style: style, seed: seed, count: 5)
        for i in 0..<4 {
            let y = 0.11 + CGFloat(i) * 0.018
            line(b, from: (0.26 + CGFloat(i) * 0.08,y), to: (0.61 + CGFloat(i) * 0.06,y), color: NSColor(hex: style.mountainHex, alpha: 0.045))
        }
    }

    private static func pavilion(_ b: NSRect, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, style: AtmosphereStyle) {
        let ink = NSColor(hex: style.foregroundHex, alpha: 0.37)
        let roof = NSBezierPath()
        // Slightly upturned Chinese pavilion eaves with a subtle top finial.
        roof.move(to: point(b, x - width * 0.15, y + height * 0.585))
        roof.curve(to: point(b, x + width * 0.5, y + height),
                   controlPoint1: point(b, x + width * 0.12, y + height * 0.54),
                   controlPoint2: point(b, x + width * 0.36, y + height * 0.78))
        roof.curve(to: point(b, x + width * 1.15, y + height * 0.585),
                   controlPoint1: point(b, x + width * 0.64, y + height * 0.78),
                   controlPoint2: point(b, x + width * 0.88, y + height * 0.54))
        roof.curve(to: point(b, x - width * 0.15, y + height * 0.585),
                   controlPoint1: point(b, x + width * 0.76, y + height * 0.62),
                   controlPoint2: point(b, x + width * 0.24, y + height * 0.62))
        roof.close(); ink.setFill(); roof.fill()
        // Finial spire at roof apex.
        line(b, from: (x + width * 0.5, y + height * 0.98), to: (x + width * 0.5, y + height * 1.07), color: ink, width: 0.0014)
        let fractions: [CGFloat] = [0.14, 0.34, 0.68, 0.87]
        for fraction in fractions {
            line(b, from: (x + width * fraction,y + height * 0.035), to: (x + width * fraction,y + height * 0.57), color: ink, width: 0.0018)
        }
        line(b, from: (x + width * 0.1,y + height * 0.08), to: (x + width * 0.9,y + height * 0.08), color: ink, width: 0.0012)
        line(b, from: (x + width * 0.1,y + height * 0.24), to: (x + width * 0.9,y + height * 0.24), color: ink, width: 0.0008)
        for i in 0..<3 {
            let inset = CGFloat(i) * width * 0.04
            line(b, from: (x - width * 0.06 - inset,y - CGFloat(i) * height * 0.026), to: (x + width * 1.06 + inset,y - CGFloat(i) * height * 0.026), color: ink, width: 0.0012)
        }
    }

    private static func inkCliffs(_ b: NSRect, style: AtmosphereStyle, seed: UInt64) {
        polygon(b, [(0,0),(0.35,0),(0.32,0.15),(0.29,0.23),(0.28,0.39),(0.25,0.46),(0.22,0.43),(0.21,0.33),(0.16,0.28),(0.12,0.12),(0,0.09)], color: NSColor(hex: style.mountainHex, alpha: 0.12))
        polygon(b, [(0.70,0),(1,0),(1,0.22),(0.97,0.24),(0.95,0.39),(0.925,0.40),(0.90,0.47),(0.88,0.44),(0.84,0.25),(0.78,0.20)], color: NSColor(hex: style.mountainHex, alpha: 0.17))
        polygon(b, [(0,0),(0.27,0),(0.25,0.18),(0.22,0.20),(0.205,0.37),(0.18,0.41),(0.17,0.61),(0.15,0.69),(0.135,0.65),(0.12,0.66),(0.105,0.54),(0.075,0.51),(0.065,0.34),(0.03,0.30),(0,0.18)], color: NSColor(hex: style.mountainHex, alpha: 0.32))
        polygon(b, [(0.15,0.69),(0.17,0.61),(0.18,0.41),(0.205,0.37),(0.22,0.20),(0.19,0.12),(0.16,0.33),(0.14,0.45)], color: NSColor(hex: style.foregroundHex, alpha: 0.09))
        for i in 0..<11 {
            let x = 0.08 + random(i + 3100, seed) * 0.09
            let top = 0.34 + random(i + 3140, seed) * 0.22
            let path = NSBezierPath(); path.lineWidth = max(0.5, b.width * 0.0005)
            path.move(to: point(b, x,top))
            path.line(to: point(b, x - 0.008,top - 0.065))
            path.line(to: point(b, x + 0.006,top - 0.16))
            path.line(to: point(b, x + 0.002,top - 0.22))
            NSColor(hex: style.foregroundHex, alpha: 0.09).setStroke(); path.stroke()
        }
        tree(b, root: (0.20,0.19), height: 0.18, spread: 0.08, style: style, seed: seed, foliage: false, snow: false, opacity: 0.38)
        let veil = NSGradient(colorsAndLocations: (NSColor(hex: style.backgroundHex, alpha: 0), 0),
                              (NSColor(hex: style.backgroundHex, alpha: 0.60), 0.5),
                              (NSColor(hex: style.backgroundHex, alpha: 0), 1))
        veil?.draw(in: NSRect(x: 0, y: b.height * 0.13, width: b.width, height: b.height * 0.12), angle: 90)
        birds(b, style: style, seed: seed, count: 2)
    }

    private static func paperGrain(_ bounds: NSRect, color: NSColor, alpha: CGFloat = 0.03, count: Int = 1500, salt: Int = 17) {
        color.withAlphaComponent(alpha).setFill()
        let dot = max(0.4, bounds.width / 4200)
        for i in 0..<count {
            let x = CGFloat((i * 7919 + salt) % 16001) / 16001 * bounds.width
            let y = CGFloat((i * 3571 + salt * 3) % 10007) / 10007 * bounds.height
            let w = (i % 7 == 0) ? dot * 2.2 : dot
            NSRect(x: x, y: y, width: w, height: dot).fill()
        }
    }

    private static func moonX(_ seed: UInt64) -> CGFloat { 0.16 + random(3, seed) * 0.08 }

    private static func moon(_ b: NSRect, style: AtmosphereStyle, seed: UInt64) {
        let d = b.width * 0.052
        let center = NSPoint(x: b.width * moonX(seed), y: b.height * 0.78)
        let haloRadius = d * 1.45
        if let halo = NSGradient(colorsAndLocations:
            (NSColor(hex: style.accentHex, alpha: 0.16), 0.0),
            (NSColor(hex: style.accentHex, alpha: 0.07), 0.45),
            (NSColor(hex: style.accentHex, alpha: 0.0), 1.0)) {
            halo.draw(fromCenter: center, radius: d * 0.45, toCenter: center, radius: haloRadius, options: [])
        }
        NSColor(hex: "E8E1C8", alpha: 0.85).setFill()
        NSBezierPath(ovalIn: NSRect(x: center.x - d / 2, y: center.y - d / 2, width: d, height: d)).fill()
        for i in 0..<22 {
            let x = random(i + 30, seed) * b.width
            let y = (0.62 + random(i + 70, seed) * 0.30) * b.height
            if x > b.width * 0.28 && x < b.width * 0.81 { continue }
            let size = (0.5 + random(i + 90, seed)) * b.width / 1600
            NSColor(hex: style.foregroundHex, alpha: 0.22 + random(i + 100, seed) * 0.17).setFill()
            NSBezierPath(ovalIn: NSRect(x: x, y: y, width: size, height: size)).fill()
        }
    }

    private static func sunset(_ b: NSRect, style: AtmosphereStyle) {
        let diameter = b.width * 0.075
        let center = NSPoint(x: b.width * 0.22, y: b.height * 0.51)
        if let glow = NSGradient(colorsAndLocations:
            (NSColor(hex: style.accentHex, alpha: 0.22), 0.0),
            (NSColor(hex: style.accentHex, alpha: 0.08), 0.48),
            (NSColor(hex: style.accentHex, alpha: 0.0), 1.0)) {
            glow.draw(fromCenter: center, radius: diameter * 0.4, toCenter: center, radius: diameter * 1.8, options: [])
        }
        NSColor(hex: style.accentHex, alpha: 0.34).setFill()
        NSBezierPath(ovalIn: NSRect(x: center.x - diameter / 2, y: center.y - diameter / 2, width: diameter, height: diameter)).fill()
    }

    private static func water(_ b: NSRect, style: AtmosphereStyle, horizon: CGFloat, seed: UInt64) {
        let height = b.height * horizon
        let color = NSColor(hex: style.waterHex)
        NSGradient(starting: color.withAlphaComponent(0.15), ending: color.withAlphaComponent(0.94))?
            .draw(in: NSRect(x: 0, y: 0, width: b.width, height: height), angle: -90)
        NSColor(hex: style.foregroundHex, alpha: style.isNight ? 0.07 : 0.09).setStroke()
        for i in 0..<34 {
            let x = random(i + 210, seed) * b.width
            let y = (0.03 + random(i + 260, seed) * (horizon - 0.045)) * b.height
            let length = (0.015 + random(i + 310, seed) * 0.05) * b.width
            let line = NSBezierPath()
            line.lineWidth = max(0.45, b.width / 2400)
            line.move(to: NSPoint(x: x, y: y))
            line.curve(to: NSPoint(x: x + length, y: y), controlPoint1: NSPoint(x: x + length * 0.3, y: y + 1), controlPoint2: NSPoint(x: x + length * 0.7, y: y - 1))
            line.stroke()
        }
    }

    private static func reflection(_ b: NSRect, style: AtmosphereStyle, x: CGFloat, seed: UInt64) {
        for i in 0..<18 {
            let fraction = CGFloat(i) / 18
            let y = b.height * (0.04 + fraction * 0.16)
            let width = b.width * (0.012 + (1 - fraction) * 0.045) * (0.5 + random(i + 110, seed) * 0.8)
            NSColor(hex: style.accentHex, alpha: 0.07 + fraction * 0.13).setStroke()
            let path = NSBezierPath()
            path.lineWidth = max(0.7, b.width * 0.0007)
            path.move(to: NSPoint(x: b.width * x - width / 2, y: y))
            path.line(to: NSPoint(x: b.width * x + width / 2, y: y))
            path.stroke()
        }
    }

    private static func rain(_ b: NSRect, style: AtmosphereStyle, seed: UInt64) {
        NSColor(hex: style.foregroundHex, alpha: style.isNight ? 0.15 : 0.13).setStroke()
        let rain = NSBezierPath()
        rain.lineWidth = max(0.55, b.width / 2100)
        rain.lineCapStyle = .round
        for i in 0..<100 {
            let x = random(i + 400, seed) * b.width
            let y = (0.18 + random(i + 510, seed) * 0.78) * b.height
            if x > b.width * 0.23 && x < b.width * 0.81 && y > b.height * 0.43 { continue }
            let length = (0.010 + random(i + 610, seed) * 0.014) * b.height
            rain.move(to: NSPoint(x: x, y: y))
            rain.line(to: NSPoint(x: x - length * 0.32, y: y - length))
        }
        rain.stroke()
        for i in 0..<12 {
            let x = random(i + 710, seed) * b.width
            let y = (0.035 + random(i + 750, seed) * 0.14) * b.height
            let width = (0.01 + random(i + 780, seed) * 0.014) * b.width
            let ring = NSBezierPath(ovalIn: NSRect(x: x, y: y, width: width, height: width * 0.13))
            ring.lineWidth = max(0.5, b.width / 2300)
            ring.stroke()
        }
    }

    private static func reeds(_ b: NSRect, style: AtmosphereStyle, seed: UInt64, side: CGFloat) {
        let baseX = b.width * (side < 0 ? 0.065 : 0.94)
        let color = NSColor(hex: style.mountainHex, alpha: 0.55)
        color.setStroke()
        for i in 0..<14 {
            let x = baseX + (random(i + 820, seed) - 0.5) * b.width * 0.055
            let y = b.height * (0.01 + random(i + 840, seed) * 0.04)
            let height = (0.045 + random(i + 860, seed) * 0.10) * b.height
            let bend = side * height * 0.18
            let path = NSBezierPath()
            path.lineWidth = max(0.6, b.width * 0.0006)
            path.move(to: NSPoint(x: x, y: y))
            path.curve(to: NSPoint(x: x + bend, y: y + height), controlPoint1: NSPoint(x: x, y: y + height * 0.4), controlPoint2: NSPoint(x: x + bend * 0.65, y: y + height * 0.8))
            path.stroke()
            NSColor(hex: style.accentHex, alpha: 0.5).setFill()
            NSBezierPath(ovalIn: NSRect(x: x + bend - b.width * 0.0015, y: y + height * 0.91, width: b.width * 0.003, height: height * 0.24)).fill()
        }
    }

    private static func boat(_ b: NSRect, x: CGFloat, y: CGFloat, color: NSColor) {
        let width = b.width * 0.037
        let origin = NSPoint(x: b.width * x, y: b.height * y)
        color.setFill(); color.setStroke()
        let hull = NSBezierPath()
        hull.move(to: origin)
        hull.curve(to: NSPoint(x: origin.x + width, y: origin.y + 1), controlPoint1: NSPoint(x: origin.x + width * 0.25, y: origin.y - width * 0.16), controlPoint2: NSPoint(x: origin.x + width * 0.7, y: origin.y - width * 0.15))
        hull.line(to: NSPoint(x: origin.x + width * 0.89, y: origin.y - width * 0.015))
        hull.close(); hull.fill()
        let mast = NSBezierPath()
        mast.lineWidth = max(0.6, b.width * 0.00065)
        let mx = origin.x + width * 0.56
        mast.move(to: NSPoint(x: mx, y: origin.y))
        mast.line(to: NSPoint(x: mx, y: origin.y + width * 0.53))
        mast.stroke()
        let sail = NSBezierPath()
        sail.move(to: NSPoint(x: mx + width * 0.03, y: origin.y + width * 0.10))
        sail.line(to: NSPoint(x: mx + width * 0.025, y: origin.y + width * 0.49))
        sail.curve(to: NSPoint(x: mx + width * 0.28, y: origin.y + width * 0.13), controlPoint1: NSPoint(x: mx + width * 0.24, y: origin.y + width * 0.35), controlPoint2: NSPoint(x: mx + width * 0.31, y: origin.y + width * 0.21))
        sail.close(); color.withAlphaComponent(0.35).setFill(); sail.fill()
    }

    private static func birds(_ b: NSRect, style: AtmosphereStyle, seed: UInt64, count: Int) {
        NSColor(hex: style.foregroundHex, alpha: 0.39).setStroke()
        for i in 0..<count {
            let x = (0.64 + CGFloat(i) * 0.035) * b.width
            let y = (0.43 + random(i + 910, seed) * 0.042) * b.height
            let size = (0.004 + random(i + 930, seed) * 0.003) * b.width
            let path = NSBezierPath()
            path.lineWidth = max(0.6, b.width / 2000)
            path.lineCapStyle = .round
            path.move(to: NSPoint(x: x - size, y: y + size * 0.22))
            path.curve(to: NSPoint(x: x, y: y), controlPoint1: NSPoint(x: x - size * 0.45, y: y + size * 0.5), controlPoint2: NSPoint(x: x - size * 0.12, y: y + size * 0.1))
            path.curve(to: NSPoint(x: x + size, y: y + size * 0.22), controlPoint1: NSPoint(x: x + size * 0.12, y: y + size * 0.1), controlPoint2: NSPoint(x: x + size * 0.45, y: y + size * 0.5))
            path.stroke()
        }
    }

    private static func branch(_ b: NSRect, style: AtmosphereStyle, seed: UInt64, blossoms: Bool) {
        let origin = NSPoint(x: b.width * 1.015, y: b.height * 0.11)
        let tip = NSPoint(x: b.width * 0.88, y: b.height * 0.45)
        let control1 = NSPoint(x: b.width * 0.94, y: b.height * 0.21)
        let control2 = NSPoint(x: b.width * 0.97, y: b.height * 0.38)
        NSColor(hex: style.foregroundHex, alpha: 0.31).setStroke()
        let stem = NSBezierPath()
        stem.lineWidth = b.width * 0.0015
        stem.lineCapStyle = .round
        stem.move(to: origin)
        stem.curve(to: tip, controlPoint1: control1, controlPoint2: control2)
        stem.stroke()
        for i in 0..<11 {
            let t = 0.13 + CGFloat(i) / 11 * 0.82
            let u = 1 - t
            let x = u * u * u * origin.x + 3 * u * u * t * control1.x + 3 * u * t * t * control2.x + t * t * t * tip.x
            let y = u * u * u * origin.y + 3 * u * u * t * control1.y + 3 * u * t * t * control2.y + t * t * t * tip.y
            let direction: CGFloat = i % 2 == 0 ? -1 : 1
            let end = NSPoint(x: x + direction * b.width * (0.025 + random(i + 1000, seed) * 0.025), y: y + b.height * 0.035)
            let twig = NSBezierPath()
            twig.lineWidth = max(0.6, b.width * 0.00065)
            twig.move(to: NSPoint(x: x, y: y)); twig.line(to: end); twig.stroke()
            if blossoms {
                flower(at: end, radius: b.width * (0.005 + random(i + 1040, seed) * 0.0025), color: NSColor(hex: style.accentHex, alpha: 0.74))
            } else {
                leaf(at: end, length: b.width * (0.012 + random(i + 1040, seed) * 0.006), angle: direction * 0.8, color: NSColor(hex: style.accentHex, alpha: 0.75))
            }
        }
    }

    private static func flower(at center: NSPoint, radius: CGFloat, color: NSColor) {
        color.setFill()
        for i in 0..<5 {
            let angle = CGFloat(i) * .pi * 2 / 5
            let x = center.x + cos(angle) * radius * 0.64
            let y = center.y + sin(angle) * radius * 0.64
            NSBezierPath(ovalIn: NSRect(x: x - radius * 0.48, y: y - radius * 0.48, width: radius * 0.96, height: radius * 0.96)).fill()
        }
        NSColor(hex: "D4BA83", alpha: 0.9).setFill()
        NSBezierPath(ovalIn: NSRect(x: center.x - radius * 0.18, y: center.y - radius * 0.18, width: radius * 0.36, height: radius * 0.36)).fill()
    }

    private static func leaf(at point: NSPoint, length: CGFloat, angle: CGFloat, color: NSColor) {
        let end = NSPoint(x: point.x + cos(angle) * length, y: point.y + sin(angle) * length)
        let nx = -sin(angle) * length * 0.30, ny = cos(angle) * length * 0.30
        let mid = NSPoint(x: (point.x + end.x) / 2, y: (point.y + end.y) / 2)
        let path = NSBezierPath()
        path.move(to: point)
        path.curve(to: end, controlPoint1: NSPoint(x: mid.x + nx, y: mid.y + ny), controlPoint2: NSPoint(x: end.x + nx * 0.2, y: end.y + ny * 0.2))
        path.curve(to: point, controlPoint1: NSPoint(x: mid.x - nx, y: mid.y - ny), controlPoint2: NSPoint(x: point.x - nx * 0.2, y: point.y - ny * 0.2))
        color.setFill(); path.fill()
    }

    private static func fallingLeaves(_ b: NSRect, style: AtmosphereStyle, seed: UInt64) {
        for i in 0..<8 {
            let x = (i % 2 == 0 ? 0.07 + random(i + 1100, seed) * 0.12 : 0.88 + random(i + 1100, seed) * 0.10) * b.width
            let y = (0.35 + random(i + 1120, seed) * 0.37) * b.height
            leaf(at: NSPoint(x: x, y: y), length: b.width * 0.009, angle: random(i + 1140, seed) * .pi * 2, color: NSColor(hex: style.accentHex, alpha: 0.32))
        }
    }

    private static func snowflakes(_ b: NSRect, seed: UInt64) {
        for i in 0..<100 {
            let x = random(i + 1200, seed) * b.width
            let y = (0.18 + random(i + 1320, seed) * 0.77) * b.height
            if x > b.width * 0.24 && x < b.width * 0.81 && y > b.height * 0.45 { continue }
            let radius = (0.6 + random(i + 1450, seed) * 1.5) * b.width / 1600
            NSColor.white.withAlphaComponent(0.45 + random(i + 1580, seed) * 0.35).setFill()
            NSBezierPath(ovalIn: NSRect(x: x, y: y, width: radius * 2, height: radius * 2)).fill()
        }
    }

    private static func drawWatermark(_ text: String, bounds: NSRect, style: AtmosphereStyle, verticalText: Bool = false) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = -bounds.width * 0.012
        let attrs: [NSAttributedString.Key: Any] = [
            .font: Typography.font(.brush, size: bounds.width * 0.105),
            .foregroundColor: NSColor(hex: style.foregroundHex, alpha: style.isNight ? 0.048 : 0.036),
            .paragraphStyle: paragraph
        ]
        let xFraction: CGFloat
        let yFraction: CGFloat
        if verticalText {
            xFraction = 0.035
            yFraction = style.mood == .rain ? 0.22 : 0.32
        } else {
            switch style.mood {
            case .rain:
                // Keep clear of the right-edge window lattice (x >= 0.92).
                xFraction = 0.785; yFraction = 0.34
            case .autumn:
                // Sit in open sky above the right autumn canopy.
                xFraction = 0.80; yFraction = 0.44
            case .river:
                // Sit above the distant right riverbank hill (y <= 0.52).
                xFraction = 0.87; yFraction = 0.48
            default:
                xFraction = 0.875; yFraction = 0.33
            }
        }
        (text.map(String.init).joined(separator: "\n") as NSString)
            .draw(in: NSRect(x: bounds.width * xFraction, y: bounds.height * yFraction,
                             width: bounds.width * 0.12, height: bounds.height * 0.62), withAttributes: attrs)
    }
}
