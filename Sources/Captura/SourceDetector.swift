import AppKit

/// De onde veio a captura: app e título da janela (em navegadores, o título da página).
struct CaptureSource {
    var app: String
    var title: String

    /// Nome sugerido para a captura: o título da janela, ou o nome do app se a janela não tiver título.
    var suggestedName: String { title.isEmpty ? app : title }
}

/// Descobre qual janela foi capturada. Antes da captura tira uma "foto" da lista de janelas
/// (da frente para trás) e acompanha os cliques do mouse enquanto o usuário seleciona a área.
final class SourceDetector {
    private struct WindowInfo {
        let pid: pid_t
        let app: String
        let title: String
        let bounds: CGRect   // coordenadas globais, origem no canto superior esquerdo da tela principal
    }

    private let windows: [WindowInfo]
    /// Posição e tamanho das janelas abertas no momento do atalho (coordenadas globais).
    var windowFrames: [CGRect] { windows.map(\.bounds) }
    private let frontmostPID: pid_t?
    /// O Captura estava na frente quando a captura começou (botão Capturar da biblioteca, por exemplo).
    let startedFromCaptura: Bool

    /// Ponteiro do mouse no momento do atalho: posição (coordenadas globais do CoreGraphics),
    /// imagem e ponto de clique ("hot spot") do cursor que o sistema mostrava.
    let cursorPoint: CGPoint
    let cursorImage: NSImage
    let cursorHotSpot: CGPoint
    private var mouseDown: CGPoint?
    private var mouseUp: CGPoint?
    private var monitor: Any?

    init() {
        let myPID = ProcessInfo.processInfo.processIdentifier
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        frontmostPID = front == myPID ? nil : front
        startedFromCaptura = front == myPID
        cursorPoint = Self.globalPoint(NSEvent.mouseLocation)
        let cursor = NSCursor.currentSystem ?? .arrow
        cursorImage = cursor.image
        cursorHotSpot = cursor.hotSpot

        let list = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]]) ?? []
        windows = list.compactMap { w in
            guard (w[kCGWindowLayer as String] as? Int) == 0,
                  let pid = w[kCGWindowOwnerPID as String] as? pid_t, pid != myPID,
                  let b = w[kCGWindowBounds as String] as? [String: CGFloat],
                  let rect = CGRect(dictionaryRepresentation: b as CFDictionary),
                  rect.width > 60, rect.height > 60
            else { return nil }
            let app = (w[kCGWindowOwnerName as String] as? String)
                ?? NSRunningApplication(processIdentifier: pid)?.localizedName ?? ""
            // Miniaturas do Stage Manager e outros elementos do sistema não são "janelas de origem".
            guard !["WindowManager", "Dock", "Window Server", "Control Center"].contains(app) else { return nil }
            let title = (w[kCGWindowName as String] as? String) ?? ""
            return WindowInfo(pid: pid, app: app, title: title, bounds: rect)
        }
    }

    /// Começa a observar os cliques (a seleção de área do screencapture).
    func startTracking() {
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { [weak self] e in
            let p = Self.globalPoint(NSEvent.mouseLocation)
            if e.type == .leftMouseDown { self?.mouseDown = p } else { self?.mouseUp = p }
        }
    }

    func stopTracking() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    /// Converte do sistema do AppKit (origem embaixo) para o do CoreGraphics (origem em cima).
    private static func globalPoint(_ p: CGPoint) -> CGPoint {
        let mainHeight = NSScreen.screens.first?.frame.height ?? 0
        return CGPoint(x: p.x, y: mainHeight - p.y)
    }

    /// `area`: retângulo capturado, quando o Captura conseguiu localizá-lo na tela.
    func detect(mode: CaptureMode, area: CGRect? = nil) -> CaptureSource? {
        var point: CGPoint?
        if let area { point = CGPoint(x: area.midX, y: area.midY) } else {
        switch mode {
        case .region:
            if let d = mouseDown, let u = mouseUp, hypot(u.x - d.x, u.y - d.y) > 4 {
                point = CGPoint(x: (d.x + u.x) / 2, y: (d.y + u.y) / 2)   // centro da área
            } else {
                point = mouseUp ?? mouseDown                               // clique em janela (Espaço)
            }
        case .window:
            point = mouseUp ?? mouseDown
        case .fullScreen:
            point = nil
        }
        }

        let window: WindowInfo?
        if let point, let hit = windows.first(where: { $0.bounds.contains(point) }) {
            window = hit
        } else if let pid = frontmostPID, let w = windows.first(where: { $0.pid == pid }) {
            window = w
        } else {
            window = windows.first
        }
        guard let window else { return nil }
        return CaptureSource(app: window.app, title: Self.clean(window.title, app: window.app))
    }

    /// Tira o nome do app do fim do título ("Página - Google Chrome - Perfil" → "Página").
    static func clean(_ title: String, app: String) -> String {
        var t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !app.isEmpty else { return t }
        for sep in [" - ", " — ", " – ", " | "] {
            if let r = t.range(of: sep + app, options: .caseInsensitive) {
                t = String(t[..<r.lowerBound])
            }
        }
        if t.caseInsensitiveCompare(app) == .orderedSame { return "" }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
