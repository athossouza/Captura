import AppKit

/// Área de edição: mostra a captura e cria, seleciona e move anotações.
/// As coordenadas da view (bounds) são sempre as da imagem; com recorte ativo, a origem dos bounds
/// fica no canto do recorte, então tudo continua no mesmo sistema de coordenadas.
final class CanvasView: NSView, NSTextFieldDelegate {
    let renderer: Renderer
    private(set) var annotations: [Annotation]
    private(set) var crop: CGRect?

    var tool: Tool = .arrow {
        didSet {
            guard tool != oldValue else { return }
            commitText()
            if oldValue != .crop { toolBeforeCrop = oldValue }
            if tool == .crop { selectedID = nil }
            draftCrop = nil
            updateGeometry()
            updateCursor()
            onToolChange?(tool)
        }
    }
    var color: NSColor = .systemRed { didSet { applyStyleToSelection() } }
    var lineWidth: CGFloat = 4 { didSet { applyStyleToSelection() } }
    var selectedID: UUID? { didSet { needsDisplay = true } }

    var onChange: (() -> Void)?
    var onToolChange: ((Tool) -> Void)?
    var onGeometryChange: (() -> Void)?

    private var draft: Annotation?
    private var draftCrop: CGRect?
    private var dragOrigin: CGPoint = .zero
    private var lastPoint: CGPoint = .zero
    private var movedDuringDrag = false
    private var dragMode: DragMode = .none
    private var toolBeforeCrop: Tool = .arrow
    private var undoStack: [EditState] = []
    private var redoStack: [EditState] = []
    private var textField: NSTextField?
    private var textTarget: Annotation?

    init(renderer: Renderer, annotations: [Annotation], crop: CGRect?) {
        self.renderer = renderer
        self.annotations = annotations
        self.crop = crop
        super.init(frame: CGRect(origin: .zero, size: renderer.size))
        updateGeometry()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) não suportado") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private enum DragMode { case none, draw, move, resize(Int), crop }

    /// Zoom atual, para alças e tolerâncias terem o mesmo tamanho na tela.
    private var magnification: CGFloat { max(0.05, enclosingScrollView?.magnification ?? 1) }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero,
                                       options: [.mouseMoved, .mouseEnteredAndExited, .cursorUpdate,
                                                 .activeInKeyWindow, .inVisibleRect],
                                       owner: self))
    }

    override func mouseMoved(with e: NSEvent) { updateCursor(convert(e.locationInWindow, from: nil)) }
    override func cursorUpdate(with e: NSEvent) { updateCursor(convert(e.locationInWindow, from: nil)) }
    override func mouseExited(with e: NSEvent) { NSCursor.arrow.set() }

    /// Mãozinha sobre objetos (dá para arrastar), dedo sobre as alças, mira para desenhar.
    private func updateCursor(_ point: CGPoint? = nil) {
        guard let window else { return }
        let p = point ?? convert(window.mouseLocationOutsideOfEventStream, from: nil)
        guard bounds.contains(p), textField == nil else { return }
        let cursor: NSCursor
        if tool == .crop {
            cursor = .crosshair
        } else if let a = selectedAnnotation, handleIndex(at: p, for: a) != nil {
            cursor = .pointingHand
        } else if hit(p) != nil {
            cursor = .openHand
        } else {
            cursor = tool == .select ? .arrow : .crosshair
        }
        cursor.set()
    }

    // MARK: Geometria

    var fullRect: CGRect { CGRect(origin: .zero, size: renderer.size) }

    /// Enquanto recorta, mostra a imagem inteira; fora disso, só a área recortada.
    var displayRect: CGRect { (tool == .crop ? nil : crop) ?? fullRect }

    private func updateGeometry() {
        let r = displayRect
        setFrameSize(r.size)
        setBoundsSize(r.size)
        setBoundsOrigin(r.origin)
        needsDisplay = true
        onGeometryChange?()
    }

    private var state: EditState {
        get { EditState(annotations: annotations, crop: crop) }
        set {
            annotations = newValue.annotations
            crop = newValue.crop
            updateGeometry()
        }
    }

    // MARK: Desenho

    override func draw(_ dirtyRect: NSRect) {
        renderer.drawBase()
        for a in annotations where a.id != textTarget?.id {
            renderer.draw(a)
        }
        if let d = draft { renderer.draw(d) }

        if tool == .crop { drawCropOverlay() }

        if let a = selectedAnnotation, a.id != textTarget?.id, tool != .crop { drawSelection(a) }
    }

    private func drawSelection(_ a: Annotation) {
        let m = magnification
        if a.tool != .arrow {
            let r = renderer.bounds(a).insetBy(dx: -5 / m, dy: -5 / m)
            let p = NSBezierPath(rect: r)
            p.lineWidth = 1 / m
            p.setLineDash([4 / m, 3 / m], count: 2, phase: 0)
            NSColor.white.setStroke(); p.stroke()
            p.setLineDash([4 / m, 3 / m], count: 2, phase: 4 / m)
            NSColor.controlAccentColor.setStroke(); p.stroke()
        }
        let radius = 5 / m
        for h in handles(for: a) {
            let c = NSBezierPath(ovalIn: CGRect(x: h.x - radius, y: h.y - radius, width: radius * 2, height: radius * 2))
            c.lineWidth = 1.5 / m
            NSColor.white.setFill(); c.fill()
            NSColor.controlAccentColor.setStroke(); c.stroke()
        }
    }

    // MARK: Alças (esticar, encurtar, redimensionar)

    /// Seta: as duas pontas. Formas: os quatro cantos. Balão: a ponta que aponta para o alvo.
    private func handles(for a: Annotation) -> [CGPoint] {
        switch a.tool {
        case .arrow: return [a.start, a.end]
        case .callout: return [a.start]
        case .rect, .ellipse, .highlight, .blur:
            let r = a.rect
            return [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY),
                    CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
        default: return []
        }
    }

    private func handleIndex(at p: CGPoint, for a: Annotation) -> Int? {
        let tol = 9 / magnification
        return handles(for: a).firstIndex { hypot($0.x - p.x, $0.y - p.y) <= tol }
    }

    /// Antes de redimensionar uma forma, deixa start no canto superior esquerdo e end no inferior direito,
    /// para que cada alça corresponda sempre ao mesmo canto.
    private func prepareResize(_ i: Int) {
        let a = annotations[i]
        guard [.rect, .ellipse, .highlight, .blur].contains(a.tool) else { return }
        let r = a.rect
        annotations[i].start = CGPoint(x: r.minX, y: r.minY)
        annotations[i].end = CGPoint(x: r.maxX, y: r.maxY)
    }

    private func resize(_ a: inout Annotation, handle: Int, to p: CGPoint, shift: Bool) {
        switch a.tool {
        case .arrow:
            if handle == 0 {
                a.start = shift ? constrained(from: a.end, to: p, tool: .arrow) : p
            } else {
                a.end = shift ? constrained(from: a.start, to: p, tool: .arrow) : p
            }
        case .callout:
            a.start = p
        default:
            switch handle {
            case 0: a.start = p
            case 1: a.end.x = p.x; a.start.y = p.y
            case 2: a.end = p
            default: a.start.x = p.x; a.end.y = p.y
            }
        }
    }

    private func drawCropOverlay() {
        let c = draftCrop ?? crop ?? fullRect
        let dim = NSBezierPath(rect: fullRect)
        dim.append(NSBezierPath(rect: c))
        dim.windingRule = .evenOdd
        NSColor.black.withAlphaComponent(0.55).setFill()
        dim.fill()

        // Linhas de terços e borda.
        NSColor.white.withAlphaComponent(0.35).setStroke()
        let thirds = NSBezierPath()
        thirds.lineWidth = 1
        for i in 1...2 {
            let x = c.minX + c.width * CGFloat(i) / 3
            let y = c.minY + c.height * CGFloat(i) / 3
            thirds.move(to: CGPoint(x: x, y: c.minY)); thirds.line(to: CGPoint(x: x, y: c.maxY))
            thirds.move(to: CGPoint(x: c.minX, y: y)); thirds.line(to: CGPoint(x: c.maxX, y: y))
        }
        thirds.stroke()
        let border = NSBezierPath(rect: c)
        border.lineWidth = 2
        NSColor.white.setStroke()
        border.stroke()

        // Tamanho em pixels.
        let s = renderer.pixelScale
        let label = "\(Int(c.width * s)) × \(Int(c.height * s))" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: NSColor.white,
        ]
        let sz = label.size(withAttributes: attrs)
        let box = CGRect(x: c.minX, y: max(fullRect.minY, c.minY - sz.height - 8),
                         width: sz.width + 12, height: sz.height + 6)
        NSColor.black.withAlphaComponent(0.7).setFill()
        NSBezierPath(roundedRect: box, xRadius: 4, yRadius: 4).fill()
        label.draw(at: CGPoint(x: box.minX + 6, y: box.minY + 3), withAttributes: attrs)
    }

    // MARK: Mouse

    private func point(_ e: NSEvent) -> CGPoint {
        let p = convert(e.locationInWindow, from: nil)
        let b = bounds
        return CGPoint(x: min(max(p.x, b.minX), b.maxX), y: min(max(p.y, b.minY), b.maxY))
    }

    override func mouseDown(with e: NSEvent) {
        commitText()
        window?.makeFirstResponder(self)
        let p = point(e)
        lastPoint = p
        dragOrigin = p
        movedDuringDrag = false
        dragMode = .none

        if tool == .crop {
            draftCrop = CGRect(origin: p, size: .zero)
            dragMode = .crop
            return
        }

        // Com qualquer ferramenta: alça do objeto selecionado → redimensiona; objeto → seleciona e move.
        if let a = selectedAnnotation, let h = handleIndex(at: p, for: a),
           let i = annotations.firstIndex(where: { $0.id == a.id }) {
            prepareResize(i)
            dragMode = .resize(h)
            return
        }
        if let a = hit(p) {
            selectedID = a.id
            if e.clickCount == 2, a.tool == .text || a.tool == .callout {
                beginText(for: a)
                return
            }
            dragMode = .move
            NSCursor.closedHand.set()
            return
        }

        selectedID = nil
        switch tool {
        case .select, .crop:
            break
        case .step:
            pushUndo()
            var a = newAnnotation(at: p)
            a.number = (annotations.filter { $0.tool == .step }.map(\.number).max() ?? 0) + 1
            annotations.append(a)
            selectedID = a.id
            changed()
        case .text:
            beginText(for: newAnnotation(at: p))
        default:
            draft = newAnnotation(at: p)
            dragMode = .draw
        }
    }

    override func mouseDragged(with e: NSEvent) {
        let p = point(e)
        let shift = e.modifierFlags.contains(.shift)
        switch dragMode {
        case .move:
            guard let id = selectedID, let i = annotations.firstIndex(where: { $0.id == id }) else { return }
            if !movedDuringDrag { pushUndo(); movedDuringDrag = true }
            annotations[i].move(by: CGSize(width: p.x - lastPoint.x, height: p.y - lastPoint.y))
            lastPoint = p
            needsDisplay = true
        case .resize(let h):
            guard let id = selectedID, let i = annotations.firstIndex(where: { $0.id == id }) else { return }
            if !movedDuringDrag { pushUndo(); movedDuringDrag = true }
            resize(&annotations[i], handle: h, to: p, shift: shift)
            needsDisplay = true
        case .crop:
            draftCrop = CGRect(x: min(dragOrigin.x, p.x), y: min(dragOrigin.y, p.y),
                               width: abs(p.x - dragOrigin.x), height: abs(p.y - dragOrigin.y))
            needsDisplay = true
        case .draw:
            guard var d = draft else { return }
            d.end = shift ? constrained(from: d.start, to: p, tool: d.tool) : p
            draft = d
            needsDisplay = true
        case .none:
            break
        }
    }

    override func mouseUp(with e: NSEvent) {
        let mode = dragMode
        dragMode = .none
        defer { updateCursor(point(e)) }
        switch mode {
        case .move, .resize:
            if movedDuringDrag { changed() }
        case .crop:
            guard let d = draftCrop else { return }
            draftCrop = nil
            if d.width >= 8 && d.height >= 8 {
                pushUndo()
                crop = d.integral.intersection(fullRect)
                changed()
            } else if crop != nil {
                // Clique simples: volta à imagem inteira.
                pushUndo()
                crop = nil
                changed()
            } else {
                needsDisplay = true
            }
        case .draw:
            guard let d = draft else { return }
            draft = nil
            let tiny = hypot(d.end.x - d.start.x, d.end.y - d.start.y) < 4
            if d.tool == .callout {
                var a = d
                if tiny { a.end = CGPoint(x: d.start.x + 90, y: max(bounds.minY + 30, d.start.y - 60)) }
                beginText(for: a)
                return
            }
            guard !tiny else { needsDisplay = true; return }
            pushUndo()
            annotations.append(d)
            selectedID = d.id
            changed()
        case .none:
            break
        }
    }

    private func newAnnotation(at p: CGPoint) -> Annotation {
        Annotation(tool: tool, start: p, end: p, color: RGBA(color), lineWidth: lineWidth)
    }

    /// Com Shift: setas em múltiplos de 45°, formas quadradas/circulares.
    private func constrained(from s: CGPoint, to p: CGPoint, tool: Tool) -> CGPoint {
        let dx = p.x - s.x, dy = p.y - s.y
        if tool == .arrow {
            let step = CGFloat.pi / 4
            let ang = (atan2(dy, dx) / step).rounded() * step
            let len = hypot(dx, dy)
            return CGPoint(x: s.x + cos(ang) * len, y: s.y + sin(ang) * len)
        }
        let side = max(abs(dx), abs(dy))
        return CGPoint(x: s.x + (dx < 0 ? -side : side), y: s.y + (dy < 0 ? -side : side))
    }

    private var selectedAnnotation: Annotation? {
        guard let id = selectedID else { return nil }
        return annotations.first { $0.id == id }
    }

    /// Objeto sob o ponteiro. Com uma ferramenta de desenho, retângulos, elipses, marca-texto e desfoque
    /// só são "pegos" pela borda (para dar para desenhar por cima deles), a não ser que já estejam selecionados.
    private func hit(_ p: CGPoint) -> Annotation? {
        let tol = 8 / magnification
        return annotations.reversed().first { a in
            let lineTol = max(tol, a.lineWidth / 2 + tol / 2)
            let inside = tool == .select || a.id == selectedID
            switch a.tool {
            case .arrow:
                return distance(p, segment: a.start, a.end) <= lineTol
            case .callout:
                return renderer.calloutBox(a).insetBy(dx: -tol / 2, dy: -tol / 2).contains(p)
                    || distance(p, segment: a.start, a.end) <= lineTol
            case .text, .step:
                return renderer.bounds(a).insetBy(dx: -tol / 2, dy: -tol / 2).contains(p)
            case .ellipse:
                let r = a.rect
                if inside, r.insetBy(dx: -lineTol, dy: -lineTol).contains(p) { return true }
                let rx = r.width / 2, ry = r.height / 2
                guard rx > 0, ry > 0 else { return distance(p, segment: a.start, a.end) <= lineTol }
                let nx = (p.x - r.midX) / rx, ny = (p.y - r.midY) / ry
                return abs(sqrt(nx * nx + ny * ny) - 1) * min(rx, ry) <= lineTol
            default:   // rect, highlight, blur
                let r = a.rect
                if inside { return r.insetBy(dx: -lineTol, dy: -lineTol).contains(p) }
                return distanceToBorder(p, of: r) <= lineTol
            }
        }
    }

    private func distanceToBorder(_ p: CGPoint, of r: CGRect) -> CGFloat {
        let dx = max(r.minX - p.x, 0, p.x - r.maxX)
        let dy = max(r.minY - p.y, 0, p.y - r.maxY)
        if dx > 0 || dy > 0 { return hypot(dx, dy) }
        return min(p.x - r.minX, r.maxX - p.x, p.y - r.minY, r.maxY - p.y)
    }

    private func distance(_ p: CGPoint, segment a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x, dy = b.y - a.y
        let len2 = dx * dx + dy * dy
        guard len2 > 0 else { return hypot(p.x - a.x, p.y - a.y) }
        let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2))
        return hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy))
    }

    // MARK: Texto (Enter confirma, ⌥Enter quebra linha, Esc cancela)

    private func beginText(for a: Annotation) {
        commitText()
        textTarget = a
        let font = Renderer.font(for: a.lineWidth)
        let tf = NSTextField(string: a.text)
        tf.font = font
        tf.placeholderString = L("Enter confirma · ⌥Enter quebra linha")
        tf.isBordered = true
        tf.isBezeled = true
        tf.bezelStyle = .roundedBezel
        tf.focusRingType = .none
        tf.delegate = self
        tf.usesSingleLineMode = false
        tf.cell?.wraps = true
        tf.cell?.isScrollable = false
        let width = max(300, renderer.measure(a).width + 40)
        tf.frame.size = CGSize(width: width, height: 10)
        let height = fittingHeight(tf)
        let origin: CGPoint = a.tool == .callout
            ? CGPoint(x: a.end.x - width / 2, y: a.end.y - height / 2)
            : CGPoint(x: a.start.x - 4, y: a.start.y - 4)
        let b = bounds
        tf.frame = CGRect(x: min(max(b.minX, origin.x), max(b.minX, b.maxX - width)),
                          y: min(max(b.minY, origin.y), max(b.minY, b.maxY - height)),
                          width: width, height: height)
        addSubview(tf)
        textField = tf
        window?.makeFirstResponder(tf)
        needsDisplay = true
    }

    private func fittingHeight(_ tf: NSTextField) -> CGFloat {
        let text = tf.stringValue.isEmpty ? " " : tf.stringValue
        let lines = max(1, text.components(separatedBy: "\n").count)
        let lineHeight = ceil((tf.font?.boundingRectForFont.height ?? 20) * 1.05)
        return CGFloat(lines) * lineHeight + 10
    }

    func controlTextDidChange(_ obj: Notification) {
        guard let tf = textField else { return }
        tf.frame.size.height = fittingHeight(tf)
    }

    func controlTextDidEndEditing(_ obj: Notification) { commitText() }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
        if sel == #selector(NSResponder.cancelOperation(_:)) {
            cancelText()
            return true
        }
        if sel == #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)) {
            textView.insertNewlineIgnoringFieldEditor(nil)
            controlTextDidChange(Notification(name: NSControl.textDidChangeNotification))
            return true
        }
        return false
    }

    private func commitText() {
        guard let tf = textField, var a = textTarget else { return }
        textField = nil
        textTarget = nil
        let s = tf.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        tf.removeFromSuperview()

        if let i = annotations.firstIndex(where: { $0.id == a.id }) {
            if annotations[i].text != s {
                pushUndo()
                if s.isEmpty { annotations.remove(at: i) } else { annotations[i].text = s }
            }
        } else if !s.isEmpty {
            pushUndo()
            a.text = s
            annotations.append(a)
            selectedID = a.id
        }
        window?.makeFirstResponder(self)
        changed()
    }

    private func cancelText() {
        guard let tf = textField else { return }
        textField = nil
        textTarget = nil
        tf.removeFromSuperview()
        window?.makeFirstResponder(self)
        needsDisplay = true
    }

    // MARK: Teclado

    override func keyDown(with e: NSEvent) {
        let mods = e.modifierFlags.intersection([.command, .control, .option])
        if mods.isEmpty {
            switch e.keyCode {
            case 51, 117: deleteSelected(); return                  // Delete / Forward delete
            case 36, 76: if tool == .crop { tool = toolBeforeCrop }; return  // Enter aplica o recorte
            case 123, 124, 125, 126:                                  // setas: empurra o selecionado
                nudge(keyCode: e.keyCode, step: e.modifierFlags.contains(.shift) ? 10 : 1); return
            case 53:                                                  // Esc
                if tool == .crop { tool = toolBeforeCrop } else { selectedID = nil }
                return
            default: break
            }
            if let ch = e.charactersIgnoringModifiers?.lowercased().first,
               let t = Tool.allCases.first(where: { $0.shortcut == ch }) {
                tool = t
                return
            }
        }
        super.keyDown(with: e)
    }

    // MARK: Edição

    func deleteSelected() {
        guard let id = selectedID, let i = annotations.firstIndex(where: { $0.id == id }) else {
            NSSound.beep(); return
        }
        pushUndo()
        annotations.remove(at: i)
        selectedID = nil
        changed()
    }

    private func nudge(keyCode: UInt16, step: CGFloat) {
        guard let id = selectedID, let i = annotations.firstIndex(where: { $0.id == id }) else {
            NSSound.beep(); return
        }
        let d: CGSize
        switch keyCode {
        case 123: d = CGSize(width: -step, height: 0)
        case 124: d = CGSize(width: step, height: 0)
        case 125: d = CGSize(width: 0, height: step)
        default: d = CGSize(width: 0, height: -step)
        }
        pushUndo()
        annotations[i].move(by: d)
        changed()
    }

    private func applyStyleToSelection() {
        guard let id = selectedID, let i = annotations.firstIndex(where: { $0.id == id }) else { return }
        let newColor = RGBA(color)
        guard annotations[i].color != newColor || annotations[i].lineWidth != lineWidth else { return }
        pushUndo()
        annotations[i].color = newColor
        annotations[i].lineWidth = lineWidth
        changed()
    }

    private func pushUndo() {
        undoStack.append(state)
        if undoStack.count > 200 { undoStack.removeFirst() }
        redoStack.removeAll()
    }

    func undo() {
        commitText()
        guard let last = undoStack.popLast() else { NSSound.beep(); return }
        redoStack.append(state)
        state = last
        selectedID = nil
        changed()
    }

    func redo() {
        guard let next = redoStack.popLast() else { NSSound.beep(); return }
        undoStack.append(state)
        state = next
        selectedID = nil
        changed()
    }

    func finishEditing() { commitText() }

    private func changed() {
        needsDisplay = true
        onChange?()
    }
}
