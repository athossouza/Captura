import AppKit

/// Ferramentas do editor.
enum Tool: String, CaseIterable, Codable {
    case select, crop, arrow, rect, ellipse, text, callout, step, highlight, blur

    var symbol: String {
        switch self {
        case .select: return "cursorarrow"
        case .crop: return "crop"
        case .arrow: return "arrow.up.right"
        case .rect: return "rectangle"
        case .ellipse: return "circle"
        case .text: return "textformat"
        case .callout: return "bubble.left.fill"
        case .step: return "1.circle.fill"
        case .highlight: return "highlighter"
        case .blur: return "eye.slash"
        }
    }

    var label: String {
        switch self {
        case .select: return L("Selecionar e mover (V). Com qualquer ferramenta, clique num objeto para mover ou arraste as alças")
        case .crop: return L("Recortar: arraste a área, Enter aplica, clique simples desfaz (C)")
        case .arrow: return L("Seta (A)")
        case .rect: return L("Retângulo (R)")
        case .ellipse: return L("Elipse (E)")
        case .text: return L("Texto (T)")
        case .callout: return L("Balão: arraste do alvo até onde o balão fica (B)")
        case .step: return L("Numeração 1, 2, 3… (N)")
        case .highlight: return L("Marca-texto (H)")
        case .blur: return L("Desfocar / ocultar (X)")
        }
    }

    var shortcut: Character {
        switch self {
        case .select: return "v"
        case .crop: return "c"
        case .arrow: return "a"
        case .rect: return "r"
        case .ellipse: return "e"
        case .text: return "t"
        case .callout: return "b"
        case .step: return "n"
        case .highlight: return "h"
        case .blur: return "x"
        }
    }
}

struct RGBA: Codable, Equatable {
    var r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat

    init(_ color: NSColor) {
        let c = color.usingColorSpace(.sRGB) ?? NSColor.systemRed
        r = c.redComponent; g = c.greenComponent; b = c.blueComponent; a = c.alphaComponent
    }

    var color: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: a) }
    var luminance: CGFloat { 0.299 * r + 0.587 * g + 0.114 * b }
}

/// Uma anotação editável sobre a captura. Coordenadas em pontos da imagem, origem no canto superior esquerdo.
struct Annotation: Codable, Identifiable, Equatable {
    var id = UUID()
    var tool: Tool
    var start: CGPoint
    var end: CGPoint
    var color: RGBA
    var lineWidth: CGFloat
    var text: String = ""
    var number: Int = 0

    var rect: CGRect {
        CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
               width: abs(end.x - start.x), height: abs(end.y - start.y))
    }

    mutating func move(by d: CGSize) {
        start.x += d.width; start.y += d.height
        end.x += d.width; end.y += d.height
    }
}

/// Estado editável de uma captura (usado para desfazer/refazer).
struct EditState: Equatable {
    var annotations: [Annotation]
    var crop: CGRect?
}

/// Metadados guardados em meta.json ao lado da captura.
struct CaptureMeta: Codable {
    var name: String?
    var crop: CGRect?
    var sourceApp: String?
    var sourceTitle: String?
}
