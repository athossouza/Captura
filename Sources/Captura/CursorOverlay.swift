import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Desenha o ponteiro do mouse dentro de uma captura já salva em PNG.
/// O screencapture só inclui o cursor (-C) em capturas não interativas; para região e janela,
/// o Captura guarda onde o ponteiro estava no atalho e o desenha depois, na posição certa.
enum CursorOverlay {
    /// - Parameters:
    ///   - point: posição do ponteiro (o "hot spot") dentro da imagem, em pixels, origem no canto superior esquerdo.
    ///   - scale: pixels por ponto da tela onde a captura foi feita (2 em telas Retina).
    @discardableResult
    static func apply(to url: URL, at point: CGPoint, scale: CGFloat, cursor: NSImage, hotSpot: CGPoint) -> Bool {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return false }
        let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil)
        let w = image.width, h = image.height
        let space = image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return false }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

        let size = CGSize(width: cursor.size.width * scale, height: cursor.size.height * scale)
        let x = point.x - hotSpot.x * scale
        let yTop = point.y - hotSpot.y * scale
        var proposed = CGRect(origin: .zero, size: size)
        guard let cg = cursor.cgImage(forProposedRect: &proposed, context: nil, hints: nil) else { return false }
        ctx.interpolationQuality = .high
        ctx.draw(cg, in: CGRect(x: x, y: CGFloat(h) - yTop - size.height, width: size.width, height: size.height))

        guard let out = ctx.makeImage(),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { return false }
        CGImageDestinationAddImage(dest, out, props)   // mantém a resolução (DPI) original
        return CGImageDestinationFinalize(dest)
    }
}
