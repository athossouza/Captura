import AppKit
import CoreImage

/// Desenha a imagem base e as anotações. Usado pelo editor (na tela) e na exportação (PNG).
/// Sempre desenha num contexto "flipped" (y cresce para baixo).
final class Renderer {
    let baseImage: NSImage
    let baseCG: CGImage
    let size: CGSize
    private let ciContext = CIContext()
    private var pixelCache: [String: NSImage] = [:]

    init?(image: NSImage) {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        baseImage = image
        baseCG = cg
        size = image.size
    }

    var pixelScale: CGFloat { CGFloat(baseCG.width) / max(size.width, 1) }

    // MARK: Desenho

    func drawBase() {
        baseImage.draw(in: CGRect(origin: .zero, size: size), from: .zero,
                       operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
    }

    func draw(_ a: Annotation) {
        let color = a.color.color
        let lw = a.lineWidth
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }

        switch a.tool {
        case .select, .crop:
            break
        case .arrow:
            applyShadow()
            drawArrow(from: a.start, to: a.end, color: color, lineWidth: lw)
        case .rect:
            applyShadow()
            color.setStroke()
            let p = NSBezierPath(roundedRect: a.rect, xRadius: 3, yRadius: 3)
            p.lineWidth = lw
            p.stroke()
        case .ellipse:
            applyShadow()
            color.setStroke()
            let p = NSBezierPath(ovalIn: a.rect)
            p.lineWidth = lw
            p.stroke()
        case .highlight:
            color.withAlphaComponent(0.35).setFill()
            NSBezierPath(rect: a.rect).fill()
        case .blur:
            if let img = pixelated(a.rect) {
                img.draw(in: a.rect.integral, from: .zero, operation: .sourceOver,
                         fraction: 1, respectFlipped: true, hints: nil)
            }
        case .text:
            applyShadow(alpha: 0.45, blur: 2)
            (a.text as NSString).draw(with: textRect(a), options: [.usesLineFragmentOrigin],
                                      attributes: textAttributes(a, color: color))
        case .callout:
            drawCallout(a, color: color)
        case .step:
            drawStep(a, color: color)
        }
    }

    private func applyShadow(alpha: CGFloat = 0.35, blur: CGFloat = 3) {
        let s = NSShadow()
        s.shadowColor = NSColor.black.withAlphaComponent(alpha)
        s.shadowOffset = NSSize(width: 0, height: -1)
        s.shadowBlurRadius = blur
        s.set()
    }

    private func drawArrow(from s: CGPoint, to e: CGPoint, color: NSColor, lineWidth lw: CGFloat) {
        let dx = e.x - s.x, dy = e.y - s.y
        guard hypot(dx, dy) > 2 else { return }
        let ang = atan2(dy, dx)
        let head = max(14, lw * 4.5)
        let back = CGPoint(x: e.x - cos(ang) * head * 0.7, y: e.y - sin(ang) * head * 0.7)
        color.set()
        let shaft = NSBezierPath()
        shaft.lineWidth = lw
        shaft.lineCapStyle = .round
        shaft.move(to: s)
        shaft.line(to: back)
        shaft.stroke()
        let spread: CGFloat = 0.42
        let p1 = CGPoint(x: e.x - cos(ang - spread) * head, y: e.y - sin(ang - spread) * head)
        let p2 = CGPoint(x: e.x - cos(ang + spread) * head, y: e.y - sin(ang + spread) * head)
        let h = NSBezierPath()
        h.move(to: e); h.line(to: p1); h.line(to: p2); h.close()
        h.fill()
    }

    private func drawCallout(_ a: Annotation, color: NSColor) {
        let box = calloutBox(a)
        let c = CGPoint(x: box.midX, y: box.midY)
        let ang = atan2(a.start.y - c.y, a.start.x - c.x)
        let perp = ang + .pi / 2
        let base = min(box.width, box.height) * 0.28
        let b1 = CGPoint(x: c.x + cos(perp) * base, y: c.y + sin(perp) * base)
        let b2 = CGPoint(x: c.x - cos(perp) * base, y: c.y - sin(perp) * base)

        let shape = NSBezierPath(roundedRect: box, xRadius: 10, yRadius: 10)
        let tail = NSBezierPath()
        tail.move(to: a.start); tail.line(to: b1); tail.line(to: b2); tail.close()

        NSGraphicsContext.saveGraphicsState()
        applyShadow()
        color.setFill()
        tail.fill()
        shape.fill()
        NSGraphicsContext.restoreGraphicsState()

        let textColor: NSColor = a.color.luminance > 0.6 ? .black : .white
        (a.text as NSString).draw(with: box.insetBy(dx: Self.calloutPadding, dy: Self.calloutPadding),
                                  options: [.usesLineFragmentOrigin],
                                  attributes: textAttributes(a, color: textColor))
    }

    private func drawStep(_ a: Annotation, color: NSColor) {
        let r = stepRect(a)
        NSGraphicsContext.saveGraphicsState()
        applyShadow()
        color.setFill()
        NSBezierPath(ovalIn: r).fill()
        NSGraphicsContext.restoreGraphicsState()
        NSColor.white.setStroke()
        let ring = NSBezierPath(ovalIn: r.insetBy(dx: 1, dy: 1))
        ring.lineWidth = 2
        ring.stroke()

        let textColor: NSColor = a.color.luminance > 0.6 ? .black : .white
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: r.height * 0.5, weight: .heavy),
            .foregroundColor: textColor,
        ]
        let s = "\(a.number)" as NSString
        let sz = s.size(withAttributes: attrs)
        s.draw(at: CGPoint(x: r.midX - sz.width / 2, y: r.midY - sz.height / 2), withAttributes: attrs)
    }

    // MARK: Geometria

    static let calloutPadding: CGFloat = 10

    static func font(for lineWidth: CGFloat) -> NSFont {
        .systemFont(ofSize: 12 + lineWidth * 3, weight: .bold)
    }

    func textAttributes(_ a: Annotation, color: NSColor) -> [NSAttributedString.Key: Any] {
        [.font: Self.font(for: a.lineWidth), .foregroundColor: color]
    }

    func measure(_ a: Annotation) -> CGSize {
        let text = a.text.isEmpty ? " " : a.text
        let r = (text as NSString).boundingRect(with: CGSize(width: 2000, height: 2000),
                                                options: [.usesLineFragmentOrigin],
                                                attributes: textAttributes(a, color: .black))
        return CGSize(width: ceil(r.width) + 2, height: ceil(r.height))
    }

    func textRect(_ a: Annotation) -> CGRect { CGRect(origin: a.start, size: measure(a)) }

    func calloutBox(_ a: Annotation) -> CGRect {
        let t = measure(a)
        let w = t.width + Self.calloutPadding * 2
        let h = t.height + Self.calloutPadding * 2
        return CGRect(x: a.end.x - w / 2, y: a.end.y - h / 2, width: w, height: h)
    }

    func stepRect(_ a: Annotation) -> CGRect {
        let d = 24 + a.lineWidth * 3
        return CGRect(x: a.start.x - d / 2, y: a.start.y - d / 2, width: d, height: d)
    }

    /// Área ocupada pela anotação (para seleção e contorno).
    func bounds(_ a: Annotation) -> CGRect {
        switch a.tool {
        case .text: return textRect(a)
        case .callout: return calloutBox(a).union(CGRect(origin: a.start, size: .zero))
        case .step: return stepRect(a)
        default: return a.rect.insetBy(dx: -a.lineWidth / 2, dy: -a.lineWidth / 2)
        }
    }

    // MARK: Desfoque (pixelização)

    func pixelated(_ rect: CGRect) -> NSImage? {
        let r = rect.integral.intersection(CGRect(origin: .zero, size: size))
        guard r.width > 1, r.height > 1 else { return nil }
        let key = NSStringFromRect(r)
        if let cached = pixelCache[key] { return cached }

        let s = pixelScale
        // CoreImage usa origem no canto inferior esquerdo.
        let px = CGRect(x: r.minX * s, y: (size.height - r.maxY) * s, width: r.width * s, height: r.height * s)
        let ci = CIImage(cgImage: baseCG)
            .clampedToExtent()
            .applyingFilter("CIPixellate", parameters: [
                kCIInputScaleKey: max(8, 10 * s),
                kCIInputCenterKey: CIVector(x: px.minX, y: px.minY),
            ])
            .cropped(to: px)
        guard let out = ciContext.createCGImage(ci, from: px) else { return nil }
        let img = NSImage(cgImage: out, size: r.size)
        if pixelCache.count > 200 { pixelCache.removeAll() }
        pixelCache[key] = img
        return img
    }

    // MARK: Exportação

    /// Gera o PNG final (imagem + anotações) na resolução original em pixels, só da área recortada.
    func renderPNG(_ annotations: [Annotation], crop: CGRect? = nil) -> Data? {
        let full = CGRect(origin: .zero, size: size)
        let out = (crop ?? full).intersection(full)
        guard out.width >= 1, out.height >= 1 else { return nil }
        let s = pixelScale
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                                         pixelsWide: Int((out.width * s).rounded()),
                                         pixelsHigh: Int((out.height * s).rounded()),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                         isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        rep.size = out.size
        guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }

        NSGraphicsContext.saveGraphicsState()
        // O contexto do bitmap já converte pontos → pixels (rep.size); aqui invertemos o eixo y
        // e deslocamos para a origem do recorte.
        let cg = ctx.cgContext
        cg.translateBy(x: 0, y: out.height)
        cg.scaleBy(x: 1, y: -1)
        cg.translateBy(x: -out.minX, y: -out.minY)
        NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
        drawBase()
        annotations.forEach(draw)
        NSGraphicsContext.current?.flushGraphics()
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }
}
