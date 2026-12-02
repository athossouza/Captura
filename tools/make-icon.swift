// Gera Resources/AppIcon.icns. Uso: swift tools/make-icon.swift
import AppKit

func drawIcon(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: 1024, height: 1024)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    // Placa arredondada (grade de ícones do macOS: 824 pt dentro de 1024).
    let plate = NSRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: plate, xRadius: 185, yRadius: 185)
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.shadowBlurRadius = 24
    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    NSColor.black.setFill(); shape.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [NSColor(srgbRed: 0.33, green: 0.47, blue: 1.0, alpha: 1),
                        NSColor(srgbRed: 0.47, green: 0.29, blue: 0.95, alpha: 1)])!
        .draw(in: shape, angle: -90)

    // Cantos de mira (viewfinder) brancos.
    NSColor.white.setStroke()
    let m: CGFloat = 250, len: CGFloat = 150, lo = m, hi = 1024 - m
    let corners = NSBezierPath()
    corners.lineWidth = 52
    corners.lineCapStyle = .round
    corners.lineJoinStyle = .round
    for (x, y, dx, dy) in [(lo, hi, 1.0, -1.0), (hi, hi, -1.0, -1.0), (lo, lo, 1.0, 1.0), (hi, lo, -1.0, 1.0)] {
        corners.move(to: NSPoint(x: x, y: y + dy * len))
        corners.line(to: NSPoint(x: x, y: y))
        corners.line(to: NSPoint(x: x + dx * len, y: y))
    }
    corners.stroke()

    // Seta de anotação (coral) apontando para o centro.
    let coral = NSColor(srgbRed: 1.0, green: 0.36, blue: 0.33, alpha: 1)
    let tip = NSPoint(x: 470, y: 560), tail = NSPoint(x: 640, y: 390)
    let ang = atan2(tip.y - tail.y, tip.x - tail.x)
    let head: CGFloat = 120
    let back = NSPoint(x: tip.x - cos(ang) * head * 0.7, y: tip.y - sin(ang) * head * 0.7)
    NSGraphicsContext.saveGraphicsState()
    let s2 = NSShadow()
    s2.shadowColor = NSColor.black.withAlphaComponent(0.25)
    s2.shadowOffset = NSSize(width: 0, height: -6)
    s2.shadowBlurRadius = 10
    s2.set()
    coral.set()
    let shaft = NSBezierPath()
    shaft.lineWidth = 44
    shaft.lineCapStyle = .round
    shaft.move(to: tail); shaft.line(to: back); shaft.stroke()
    let h = NSBezierPath()
    h.move(to: tip)
    h.line(to: NSPoint(x: tip.x - cos(ang - 0.45) * head, y: tip.y - sin(ang - 0.45) * head))
    h.line(to: NSPoint(x: tip.x - cos(ang + 0.45) * head, y: tip.y - sin(ang + 0.45) * head))
    h.close(); h.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try! drawIcon(base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try! drawIcon(base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
let out = root.appendingPathComponent("Resources/AppIcon.icns")
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", out.path]
try! p.run(); p.waitUntilExit()
try! drawIcon(512).write(to: root.appendingPathComponent("Resources/AppIcon-preview.png"))
print(p.terminationStatus == 0 ? "Ícone gerado: \(out.path)" : "Falha no iconutil")
