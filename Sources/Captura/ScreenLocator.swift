import AppKit
import ImageIO

/// Descobre onde, na tela, fica a imagem capturada pelo screencapture interativo.
///
/// Durante a seleção de área o macOS não repassa os eventos do mouse para outros apps, então o
/// Captura não sabe que retângulo foi escolhido. Para contornar: no momento do atalho, tira uma
/// foto de cada tela (sem o cursor) e, depois da captura, procura as linhas da imagem capturada
/// dentro dessas fotos.
final class ScreenLocator {
    struct Display {
        let bounds: CGRect          // coordenadas globais em pontos (origem no canto superior esquerdo)
        let pixels: PixelBuffer
        var scale: CGFloat { CGFloat(pixels.width) / bounds.width }
    }

    /// Onde a captura está: a tela, e o deslocamento (em pixels) entre a imagem e essa tela.
    struct Match {
        let display: Display
        let offset: CGPoint         // pixel (0,0) da imagem = pixel `offset` da tela
        let opaque: CGRect          // parte opaca da imagem (a janela, sem sombra), em pixels
        /// Retângulo da área capturada em coordenadas globais.
        var globalRect: CGRect {
            let s = display.scale
            return CGRect(x: display.bounds.minX + (offset.x + opaque.minX) / s,
                          y: display.bounds.minY + (offset.y + opaque.minY) / s,
                          width: opaque.width / s, height: opaque.height / s)
        }
    }

    private(set) var displays: [Display] = []

    /// Fotografa todas as telas (leva uma fração de segundo).
    init() {
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &ids, &count)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("captura-telas-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        for (i, id) in ids.enumerated() {
            let file = dir.appendingPathComponent("\(i + 1).png")
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            p.arguments = ["-x", "-D", "\(i + 1)", file.path]   // -D 1 = tela principal, na ordem do sistema
            do { try p.run(); p.waitUntilExit() } catch { continue }
            guard let buf = PixelBuffer(url: file) else { continue }
            let b = CGDisplayBounds(id)
            // Confere se a foto é mesmo desta tela (mesma proporção).
            guard abs(CGFloat(buf.width) / CGFloat(buf.height) - b.width / b.height) < 0.01 else { continue }
            displays.append(Display(bounds: b, pixels: buf))
        }
    }

    /// - Parameter windowFrames: janelas abertas no momento do atalho (coordenadas globais). Para capturas
    ///   de janela, o macOS desenha a imagem com pequenas diferenças de cor em relação à tela; por isso a
    ///   janela é achada pelo tamanho e confirmada por uma comparação com tolerância.
    func locate(_ image: PixelBuffer, isWindow: Bool, windowFrames: [CGRect] = []) -> Match? {
        let opaque = isWindow ? (image.opaqueBounds() ?? image.fullRect) : image.fullRect
        if isWindow, let m = locateWindow(image, opaque: opaque, windowFrames: windowFrames) { return m }
        // Faixa horizontal usada na comparação: evita cantos arredondados e bordas da janela.
        let inset = isWindow ? min(24, Int(opaque.width) / 4) : 0
        let c0 = Int(opaque.minX) + inset, c1 = Int(opaque.maxX) - inset
        guard c1 - c0 >= 8 else { return nil }
        let top = Int(opaque.minY) + (isWindow ? min(40, Int(opaque.height) / 4) : 0)   // pula a barra de título
        let rows = image.distinctiveRows(from: top, to: Int(opaque.maxY), columns: c0..<c1, count: 4)
        guard let first = rows.first else { return nil }

        for d in displays where image.width <= d.pixels.width && image.height <= d.pixels.height {
            for (x, y) in d.pixels.find(row: first, of: image, columns: c0..<c1) {
                let dx = x - c0, dy = y - first
                // Confirma nas outras linhas escolhidas.
                let ok = rows.dropFirst().allSatisfy { r in
                    let sy = r + dy
                    guard sy >= 0, sy < d.pixels.height, dx + c0 >= 0, dx + c1 <= d.pixels.width else { return false }
                    return d.pixels.equal(row: sy, at: dx + c0, to: image, row: r, columns: c0..<c1)
                }
                if ok { return Match(display: d, offset: CGPoint(x: dx, y: dy), opaque: opaque) }
            }
        }
        return nil
    }
}

extension ScreenLocator {
    private func locateWindow(_ image: PixelBuffer, opaque: CGRect, windowFrames: [CGRect]) -> Match? {
        var best: (match: Match, score: Double)?
        for frame in windowFrames {
            guard let d = displays.first(where: { $0.bounds.contains(CGPoint(x: frame.midX, y: frame.midY)) }) else { continue }
            let s = d.scale
            guard abs(frame.width * s - opaque.width) <= 3, abs(frame.height * s - opaque.height) <= 3 else { continue }
            let offset = CGPoint(x: ((frame.minX - d.bounds.minX) * s).rounded() - opaque.minX,
                                 y: ((frame.minY - d.bounds.minY) * s).rounded() - opaque.minY)
            let score = d.pixels.similarity(to: image, offset: offset, in: opaque.insetBy(dx: 20, dy: 20))
            if score > (best?.score ?? 0.6) { best = (Match(display: d, offset: offset, opaque: opaque), score) }
        }
        return best?.match
    }
}

/// Imagem em memória, 32 bits por pixel, linhas de cima para baixo.
final class PixelBuffer {
    let width: Int, height: Int
    private(set) var data: [UInt32]

    convenience init?(url: URL) {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        self.init(image: img)
    }

    init?(image: CGImage) {
        width = image.width; height = image.height
        data = [UInt32](repeating: 0, count: width * height)
        // Mesmo espaço de cor da própria imagem: as duas capturas passam pela mesma conversão.
        let space = image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        let ok = data.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        if !ok { return nil }
    }

    var fullRect: CGRect { CGRect(x: 0, y: 0, width: width, height: height) }

    private func alpha(_ p: UInt32) -> UInt32 { p >> 24 }   // RGBA em little-endian: A no byte mais alto

    /// Pixels totalmente opacos (janela sem a sombra).
    func opaqueBounds() -> CGRect? {
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            let base = y * width
            for x in 0..<width where alpha(data[base + x]) == 255 {
                if x < minX { minX = x }; if x > maxX { maxX = x }
                if y < minY { minY = y }; if y > maxY { maxY = y }
            }
        }
        guard maxX >= minX else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    /// Linhas com mais variação de cor (as mais fáceis de achar sem ambiguidade).
    func distinctiveRows(from top: Int, to bottom: Int, columns: Range<Int>, count: Int) -> [Int] {
        let lo = max(0, top), hi = min(height, bottom)
        guard hi > lo else { return [] }
        let step = max(1, (hi - lo) / 48)
        var scored: [(row: Int, score: Int)] = []
        for y in stride(from: lo, to: hi, by: step) {
            var changes = 0, last = data[y * width + columns.lowerBound]
            for x in columns { let p = data[y * width + x]; if p != last { changes += 1; last = p } }
            scored.append((y, changes))
        }
        let best = scored.sorted { $0.score > $1.score }.prefix(count).map(\.row)
        // Se tudo for liso, usa linhas espalhadas mesmo assim.
        return best.isEmpty ? [lo] : best
    }

    /// Posições (x, y) nesta imagem onde a linha `row` de `other` (colunas `columns`) aparece igual.
    func find(row: Int, of other: PixelBuffer, columns: Range<Int>) -> [(Int, Int)] {
        let len = columns.count
        guard len <= width else { return [] }
        var hits: [(Int, Int)] = []
        other.data.withUnsafeBufferPointer { o in
            data.withUnsafeBufferPointer { d in
                let needle = o.baseAddress! + row * other.width + columns.lowerBound
                let firstPixel = needle[0]
                for y in 0..<height {
                    let rowPtr = d.baseAddress! + y * width
                    var x = 0
                    while x + len <= width {
                        if rowPtr[x] == firstPixel && memcmp(rowPtr + x, needle, len * 4) == 0 {
                            hits.append((x, y))
                            if hits.count > 64 { return }
                        }
                        x += 1
                    }
                }
            }
        }
        return hits
    }

    /// Fração de pixels parecidos (diferença de até 12 por canal) entre `other` e esta imagem deslocada
    /// por `offset`, numa amostra espalhada pela área `rect` de `other`. Pixels fora desta imagem contam como diferentes.
    func similarity(to other: PixelBuffer, offset: CGPoint, in rect: CGRect) -> Double {
        guard rect.width > 0, rect.height > 0 else { return 0 }
        let ox = Int(offset.x), oy = Int(offset.y)
        var same = 0, total = 0
        let stepX = max(1, Int(rect.width) / 40), stepY = max(1, Int(rect.height) / 30)
        for y in stride(from: Int(rect.minY), to: Int(rect.maxY), by: stepY) {
            for x in stride(from: Int(rect.minX), to: Int(rect.maxX), by: stepX) {
                total += 1
                let sx = x + ox, sy = y + oy
                guard sx >= 0, sy >= 0, sx < width, sy < height else { continue }
                let a = other.data[y * other.width + x], b = data[sy * width + sx]
                var close = true
                for shift in [0, 8, 16] as [UInt32] {
                    let ca = Int((a >> shift) & 0xff), cb = Int((b >> shift) & 0xff)
                    if abs(ca - cb) > 12 { close = false; break }
                }
                if close { same += 1 }
            }
        }
        return total == 0 ? 0 : Double(same) / Double(total)
    }

    func equal(row y: Int, at x: Int, to other: PixelBuffer, row r: Int, columns: Range<Int>) -> Bool {
        data.withUnsafeBufferPointer { d in
            other.data.withUnsafeBufferPointer { o in
                memcmp(d.baseAddress! + y * width + x, o.baseAddress! + r * other.width + columns.lowerBound,
                       columns.count * 4) == 0
            }
        }
    }
}
