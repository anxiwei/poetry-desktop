import AppKit

_ = NSApplication.shared
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
let names = ["空山", "烟雨", "月色", "秋声", "霁雪", "春和", "江远", "暮色"]
func drawSheet(_ rect: NSRect) -> Bool {
    NSColor(srgbRed: 0.97, green: 0.965, blue: 0.95, alpha: 1).setFill()
    NSRect(x: 0, y: 0, width: 1600, height: 570).fill()
    for (index, name) in names.enumerated() {
        let column: Int = index % 4
        let row: Int = index / 4
        let x: CGFloat = 5 + CGFloat(column) * 400
        let y: CGFloat = 288 - CGFloat(row) * 278
        if let image = NSImage(contentsOf: folder.appendingPathComponent(name + ".png")) {
            image.draw(in: NSRect(x: x, y: y, width: 390, height: 244))
        }
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 18), .foregroundColor: NSColor.darkGray]
        (name as NSString).draw(at: NSPoint(x: x + 6, y: y + 248), withAttributes: attrs)
    }
    return true
}
let sheet = NSImage(size: NSSize(width: 1600, height: 570), flipped: false, drawingHandler: drawSheet)
guard let tiff = sheet.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: NSBitmapImageRep.FileType.png, properties: [:]) else { exit(1) }
try png.write(to: folder.appendingPathComponent("八种氛围总览.png"))
