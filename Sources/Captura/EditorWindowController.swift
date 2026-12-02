import AppKit
import UniformTypeIdentifiers

/// Mantém o documento centralizado quando ele é menor que a janela.
final class CenteringClipView: NSClipView {
    override func constrainBoundsRect(_ proposedBounds: NSRect) -> NSRect {
        var r = super.constrainBoundsRect(proposedBounds)
        guard let doc = documentView else { return r }
        if r.width > doc.frame.width { r.origin.x = (doc.frame.width - r.width) / 2 }
        if r.height > doc.frame.height { r.origin.y = (doc.frame.height - r.height) / 2 }
        return r
    }
}

final class EditorWindowController: NSWindowController, NSWindowDelegate {
    let item: CaptureItem
    let canvas: CanvasView
    var onClose: ((EditorWindowController) -> Void)?

    private var toolControl: NSSegmentedControl!
    private var colorWell: NSColorWell!
    private var copyButton: NSButton!
    private var scrollView: NSScrollView!
    private var dirty = false

    private static let palette: [NSColor] = [
        .systemRed, .systemOrange, .systemYellow, .systemGreen, .systemBlue, .systemPurple, .black, .white,
    ]
    private static let widths: [(String, CGFloat)] = [(L("Fino"), 2), (L("Médio"), 4), (L("Grosso"), 7), (L("Extra"), 11)]

    init?(item: CaptureItem) {
        guard let image = NSImage(contentsOf: item.originalURL), let renderer = Renderer(image: image) else {
            return nil
        }
        self.item = item
        canvas = CanvasView(renderer: renderer, annotations: LibraryStore.shared.loadAnnotations(item),
                            crop: LibraryStore.shared.loadMeta(item).crop)
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 900, height: 600),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = "Captura — \(item.title)"
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 760, height: 360)
        super.init(window: window)
        window.delegate = self

        canvas.lineWidth = Settings.lineWidth
        canvas.color = Settings.color
        buildUI()
        sizeWindowToFit()

        canvas.onChange = { [weak self] in self?.dirty = true }
        canvas.onToolChange = { [weak self] t in
            self?.toolControl.selectedSegment = Tool.allCases.firstIndex(of: t) ?? 0
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) não suportado") }

    // MARK: Interface

    private func buildUI() {
        guard let window else { return }

        let images = Tool.allCases.map {
            NSImage(systemSymbolName: $0.symbol, accessibilityDescription: $0.label) ?? NSImage()
        }
        toolControl = NSSegmentedControl(images: images, trackingMode: .selectOne,
                                         target: self, action: #selector(toolChanged(_:)))
        for (i, t) in Tool.allCases.enumerated() { toolControl.setToolTip(t.label, forSegment: i) }
        toolControl.selectedSegment = Tool.allCases.firstIndex(of: canvas.tool) ?? 0

        var swatches: [NSView] = []
        for (i, c) in Self.palette.enumerated() {
            let b = NSButton(image: Self.swatch(c), target: self, action: #selector(presetColor(_:)))
            b.isBordered = false
            b.tag = i
            b.toolTip = L("Cor")
            swatches.append(b)
        }

        colorWell = NSColorWell(style: .minimal)
        colorWell.color = canvas.color
        colorWell.target = self
        colorWell.action = #selector(colorChanged(_:))
        colorWell.toolTip = L("Outra cor")

        let widthPopup = NSPopUpButton(frame: .zero, pullsDown: false)
        widthPopup.addItems(withTitles: Self.widths.map(\.0))
        let current = canvas.lineWidth
        let nearest = Self.widths.indices.min { abs(Self.widths[$0].1 - current) < abs(Self.widths[$1].1 - current) } ?? 2
        widthPopup.selectItem(at: nearest)
        widthPopup.target = self
        widthPopup.action = #selector(widthChanged(_:))
        widthPopup.toolTip = L("Espessura / tamanho do texto")

        copyButton = NSButton(title: L("Copiar"), target: self, action: #selector(copy(_:)))
        copyButton.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: nil)
        copyButton.imagePosition = .imageLeading
        copyButton.toolTip = L("Copiar imagem (⌘C)")
        let exportButton = NSButton(title: L("Exportar…"), target: self, action: #selector(exportDocument(_:)))
        exportButton.toolTip = L("Salvar PNG em outro lugar (⇧⌘S)")

        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)

        let bar = NSStackView(views: [toolControl, Self.separator()] + swatches + [colorWell, widthPopup,
                                                                                   spacer, copyButton, exportButton])
        bar.orientation = .horizontal
        bar.spacing = 6
        bar.edgeInsets = NSEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        bar.setCustomSpacing(12, after: toolControl)
        bar.setCustomSpacing(12, after: colorWell)

        scrollView = NSScrollView()
        scrollView.contentView = CenteringClipView()
        scrollView.documentView = canvas
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = true
        scrollView.backgroundColor = .underPageBackgroundColor
        scrollView.allowsMagnification = true
        scrollView.minMagnification = 0.1
        scrollView.maxMagnification = 4

        let line = NSBox()
        line.boxType = .separator

        let container = NSView()
        for v in [bar, line, scrollView!] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(v)
        }
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: container.topAnchor),
            bar.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            line.topAnchor.constraint(equalTo: bar.bottomAnchor),
            line.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            line.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: line.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        window.contentView = container
        window.initialFirstResponder = canvas
    }

    private func sizeWindowToFit() {
        guard let window, let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let vf = screen.visibleFrame
        let img = canvas.renderer.size
        let barHeight: CGFloat = 52
        let maxW = vf.width * 0.85, maxH = vf.height * 0.85
        let w = min(max(img.width + 40, 820), maxW)
        let h = min(max(img.height + barHeight + 40, 420), maxH)
        window.setContentSize(NSSize(width: w, height: h))
        window.center()
        let fit = min(1, (w - 40) / img.width, (h - barHeight - 40) / img.height)
        scrollView.magnification = max(0.1, fit)
    }

    private static func swatch(_ c: NSColor) -> NSImage {
        NSImage(size: NSSize(width: 18, height: 18), flipped: false) { r in
            let circle = NSBezierPath(ovalIn: r.insetBy(dx: 1.5, dy: 1.5))
            c.setFill(); circle.fill()
            NSColor.black.withAlphaComponent(0.25).setStroke(); circle.stroke()
            return true
        }
    }

    private static func separator() -> NSView {
        let b = NSBox()
        b.boxType = .separator
        b.widthAnchor.constraint(equalToConstant: 1).isActive = true
        b.heightAnchor.constraint(equalToConstant: 20).isActive = true
        return b
    }

    // MARK: Ações da barra

    @objc private func toolChanged(_ s: NSSegmentedControl) {
        canvas.tool = Tool.allCases[s.selectedSegment]
        window?.makeFirstResponder(canvas)
    }

    @objc private func presetColor(_ b: NSButton) {
        let c = Self.palette[b.tag]
        colorWell.color = c
        canvas.color = c
        Settings.color = c
        window?.makeFirstResponder(canvas)
    }

    @objc private func colorChanged(_ w: NSColorWell) {
        canvas.color = w.color
        Settings.color = w.color
    }

    @objc private func widthChanged(_ p: NSPopUpButton) {
        canvas.lineWidth = Self.widths[max(0, p.indexOfSelectedItem)].1
        Settings.lineWidth = canvas.lineWidth
        window?.makeFirstResponder(canvas)
    }

    // MARK: Ações de menu (cadeia de resposta)

    @objc func copy(_ sender: Any?) {
        canvas.finishEditing()
        guard let png = save() else { NSSound.beep(); return }
        LibraryStore.copyPNG(png)
        copyButton.title = L("Copiado!")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.copyButton.title = L("Copiar") }
    }

    @objc func saveDocument(_ sender: Any?) {
        canvas.finishEditing()
        save()
    }

    @objc func exportDocument(_ sender: Any?) {
        canvas.finishEditing()
        guard let window, let png = save() else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = LibraryStore.shared.fileName(for: item)
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let url = panel.url else { return }
            do { try png.write(to: url, options: .atomic) } catch { NSAlert(error: error).runModal() }
        }
    }

    @objc func undoAnnotation(_ sender: Any?) { canvas.undo() }
    @objc func redoAnnotation(_ sender: Any?) { canvas.redo() }
    @objc func delete(_ sender: Any?) { canvas.deleteSelected() }

    // MARK: Zoom

    @objc func zoomToFit(_ sender: Any?) {
        let avail = scrollView.contentSize
        let img = canvas.frame.size
        guard img.width > 0, img.height > 0 else { return }
        scrollView.magnification = max(0.1, min(1, (avail.width - 40) / img.width, (avail.height - 40) / img.height))
    }

    @objc func zoomActualSize(_ sender: Any?) { scrollView.magnification = 1 }
    @objc func zoomInCanvas(_ sender: Any?) { scrollView.magnification = min(4, scrollView.magnification * 1.25) }
    @objc func zoomOutCanvas(_ sender: Any?) { scrollView.magnification = max(0.1, scrollView.magnification / 1.25) }

    @discardableResult
    private func save() -> Data? {
        let png = canvas.renderer.renderPNG(canvas.annotations, crop: canvas.crop)
        LibraryStore.shared.save(item, annotations: canvas.annotations, crop: canvas.crop, rendered: png)
        dirty = false
        return png
    }

    func windowWillClose(_ notification: Notification) {
        canvas.finishEditing()
        if dirty { save() }
        onClose?(self)
    }
}
