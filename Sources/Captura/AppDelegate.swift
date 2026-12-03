import AppKit
import Carbon
import ServiceManagement
import SwiftUI

enum CaptureMode {
    case region, window, fullScreen

    var arguments: [String] {
        switch self {
        case .region: return ["-i", "-x"]          // seleção de área (Espaço alterna para janela)
        case .window: return ["-i", "-W", "-x"]    // clique na janela
        case .fullScreen: return ["-x", "-m"]      // tela principal
        }
    }
}

/// Preferências simples guardadas em UserDefaults.
enum Settings {
    private static let autoCopyKey = "autoCopy"
    static var autoCopy: Bool {
        get { UserDefaults.standard.object(forKey: autoCopyKey) as? Bool ?? true }   // ligado por padrão
        set { UserDefaults.standard.set(newValue, forKey: autoCopyKey) }
    }

    /// Mostrar o ponteiro do mouse na captura, se ele estiver dentro da área (padrão: sim).
    static var showCursor: Bool {
        get { UserDefaults.standard.object(forKey: "showCursor") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "showCursor") }
    }

    /// Última espessura usada no editor (padrão: Grosso).
    static var lineWidth: CGFloat {
        get { let v = UserDefaults.standard.double(forKey: "lineWidth"); return v > 0 ? v : 7 }
        set { UserDefaults.standard.set(Double(newValue), forKey: "lineWidth") }
    }

    /// Última cor usada no editor (padrão: vermelho).
    static var color: NSColor {
        get {
            guard let c = UserDefaults.standard.array(forKey: "color") as? [Double], c.count == 4 else {
                return .systemRed
            }
            return NSColor(srgbRed: c[0], green: c[1], blue: c[2], alpha: c[3])
        }
        set {
            let c = RGBA(newValue)
            UserDefaults.standard.set([c.r, c.g, c.b, c.a].map(Double.init), forKey: "color")
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var autoCopyItem: NSMenuItem!
    private var cursorItem: NSMenuItem!
    private var loginItem: NSMenuItem!
    private var languageItems: [NSMenuItem] = []
    private var countdownTimer: Timer?
    private var editors: [EditorWindowController] = []
    private var libraryWindow: NSWindow?
    private var capturing = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        buildMainMenu()
        buildStatusItem()

        let mods = controlKey | shiftKey
        HotKeys.shared.register(keyCode: kVK_ANSI_C, modifiers: mods) { [weak self] in self?.capture(.region) }
        HotKeys.shared.register(keyCode: kVK_ANSI_2, modifiers: mods) { [weak self] in self?.capture(.window) }
        HotKeys.shared.register(keyCode: kVK_ANSI_3, modifiers: mods) { [weak self] in self?.capture(.fullScreen) }
        HotKeys.shared.register(keyCode: kVK_ANSI_L, modifiers: mods) { [weak self] in self?.showLibrary() }

        let atLogin = launchedAtLogin

        let hasAccess = CGPreflightScreenCaptureAccess()
        Log.write("iniciado. Permissão de gravação de tela: \(hasAccess)")
        if !hasAccess {
            CGRequestScreenCaptureAccess()
        }
        if !atLogin {
            DispatchQueue.main.async { self.showLibrary() }
        }

        // Comandos externos (automação e testes): region, window, full, library, open:<caminho.png>
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("app.captura.command"), object: nil, queue: .main
        ) { [weak self] note in
            let cmd = (note.object as? String) ?? ""
            Log.write("comando externo '\(cmd)'")
            switch cmd {
            case "region": self?.capture(.region)
            case "window": self?.capture(.window)
            case "full": self?.capture(.fullScreen)
            case "library": self?.showLibrary()
            default:
                if cmd.hasPrefix("open:") {
                    let src = URL(fileURLWithPath: String(cmd.dropFirst(5)))
                    let tmp = FileManager.default.temporaryDirectory
                        .appendingPathComponent("captura-\(UUID().uuidString).png")
                    try? FileManager.default.copyItem(at: src, to: tmp)
                    self?.finishCapture(tmp)
                }
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Clicar no ícone do app (Dock, Finder, Spotlight) com ele já aberto mostra a biblioteca.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showLibrary() }
        return true
    }

    /// Aberto automaticamente no login? Nesse caso fica discreto, só na barra de menus.
    private var launchedAtLogin: Bool {
        if let event = NSAppleEventManager.shared().currentAppleEvent,
           event.eventID == kAEOpenApplication,
           event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem {
            return true
        }
        // Itens de login do SMAppService não mandam esse evento: considera login se o Mac ligou há pouco.
        return ProcessInfo.processInfo.systemUptime < 180
    }

    // MARK: Barra de menus

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "Captura")

        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(item(L("Capturar região"), #selector(captureRegion), "c", [.control, .shift]))
        menu.addItem(item(L("Capturar janela"), #selector(captureWindow), "2", [.control, .shift]))
        menu.addItem(item(L("Capturar tela inteira"), #selector(captureFullScreen), "3", [.control, .shift]))
        menu.addItem(item(L("Capturar tela inteira em 5 s"), #selector(captureDelayed), "", []))
        menu.addItem(.separator())
        menu.addItem(item(L("Biblioteca"), #selector(showLibrary), "l", [.control, .shift]))
        menu.addItem(.separator())
        autoCopyItem = item(L("Copiar automaticamente após capturar"), #selector(toggleAutoCopy), "", [])
        menu.addItem(autoCopyItem)
        cursorItem = item(L("Mostrar o ponteiro do mouse na captura"), #selector(toggleCursor), "", [])
        menu.addItem(cursorItem)
        loginItem = item(L("Abrir ao iniciar sessão"), #selector(toggleLogin), "", [])
        menu.addItem(loginItem)
        menu.addItem(languageMenuItem())
        menu.addItem(.separator())
        menu.addItem(item(L("Sobre o Captura"), #selector(showAbout), "", []))
        menu.addItem(item(L("Encerrar Captura"), #selector(NSApplication.terminate(_:)), "q", [.command], target: NSApp))
        statusItem.menu = menu
    }

    private func item(_ title: String, _ action: Selector, _ key: String,
                      _ mods: NSEvent.ModifierFlags, target: AnyObject? = nil) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.keyEquivalentModifierMask = mods
        i.target = target ?? self
        return i
    }

    /// Menu principal (aparece quando há uma janela aberta).
    private func buildMainMenu() {
        let main = NSMenu()

        let appMenu = NSMenu()
        appMenu.addItem(item(L("Sobre o Captura"), #selector(showAbout), "", []))
        appMenu.addItem(languageMenuItem())
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("Ocultar Captura"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: L("Encerrar Captura"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        addSubmenu(appMenu, title: "Captura", to: main)

        let file = NSMenu(title: L("Arquivo"))
        file.addItem(item(L("Capturar região"), #selector(captureRegion), "c", [.control, .shift]))
        file.addItem(item(L("Capturar janela"), #selector(captureWindow), "2", [.control, .shift]))
        file.addItem(item(L("Capturar tela inteira"), #selector(captureFullScreen), "3", [.control, .shift]))
        file.addItem(item(L("Biblioteca"), #selector(showLibrary), "l", [.control, .shift]))
        file.addItem(.separator())
        file.addItem(withTitle: L("Salvar"), action: #selector(EditorWindowController.saveDocument(_:)), keyEquivalent: "s")
        file.addItem(withTitle: "Exportar…", action: #selector(EditorWindowController.exportDocument(_:)), keyEquivalent: "S")
        file.addItem(withTitle: L("Fechar"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        addSubmenu(file, title: L("Arquivo"), to: main)

        let edit = NSMenu(title: L("Editar"))
        edit.addItem(withTitle: L("Desfazer"), action: #selector(EditorWindowController.undoAnnotation(_:)), keyEquivalent: "z")
        edit.addItem(withTitle: L("Refazer"), action: #selector(EditorWindowController.redoAnnotation(_:)), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: L("Recortar"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: L("Copiar"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: L("Colar"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: L("Apagar"), action: #selector(NSText.delete(_:)), keyEquivalent: "")
        edit.addItem(withTitle: L("Selecionar tudo"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        addSubmenu(edit, title: L("Editar"), to: main)

        let view = NSMenu(title: L("Visualizar"))
        view.addItem(withTitle: L("Ajustar à janela"), action: #selector(EditorWindowController.zoomToFit(_:)), keyEquivalent: "0")
        view.addItem(withTitle: L("Tamanho real"), action: #selector(EditorWindowController.zoomActualSize(_:)), keyEquivalent: "1")
        view.addItem(withTitle: L("Ampliar"), action: #selector(EditorWindowController.zoomInCanvas(_:)), keyEquivalent: "=")
        view.addItem(withTitle: L("Reduzir"), action: #selector(EditorWindowController.zoomOutCanvas(_:)), keyEquivalent: "-")
        addSubmenu(view, title: L("Visualizar"), to: main)

        let windowMenu = NSMenu(title: L("Janela"))
        windowMenu.addItem(withTitle: L("Minimizar"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        addSubmenu(windowMenu, title: L("Janela"), to: main)
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = main
    }

    private func addSubmenu(_ submenu: NSMenu, title: String, to main: NSMenu) {
        let holder = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        holder.submenu = submenu
        main.addItem(holder)
    }

    // MARK: Captura

    @objc private func captureRegion() { capture(.region) }
    @objc private func captureWindow() { capture(.window) }
    @objc private func captureFullScreen() { capture(.fullScreen) }

    /// Útil para capturar menus abertos: conta 5 s (visível na barra de menus) e captura a tela inteira.
    /// Depois é só recortar no editor.
    @objc private func captureDelayed() {
        countdownTimer?.invalidate()
        var remaining = 5
        statusItem.button?.imagePosition = .imageLeading
        statusItem.length = NSStatusItem.variableLength
        statusItem.button?.title = " \(remaining)"
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] t in
            guard let self else { t.invalidate(); return }
            remaining -= 1
            if remaining > 0 {
                self.statusItem.button?.title = " \(remaining)"
            } else {
                t.invalidate()
                self.statusItem.button?.title = ""
                self.statusItem.length = NSStatusItem.squareLength
                self.capture(.fullScreen)
            }
        }
    }

    private func captureDelayedFromLibrary() {
        libraryWindow?.orderOut(nil)
        captureDelayed()
    }

    // MARK: Preferências

    func menuNeedsUpdate(_ menu: NSMenu) {
        autoCopyItem.state = Settings.autoCopy ? .on : .off
        cursorItem.state = Settings.showCursor ? .on : .off
        let selected = AppLanguage.selected
        for i in languageItems { i.state = (i.representedObject as? String) == selected.rawValue ? .on : .off }
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func toggleAutoCopy() { Settings.autoCopy.toggle() }
    @objc private func toggleCursor() { Settings.showCursor.toggle() }

    // MARK: Idioma

    private func languageMenuItem() -> NSMenuItem {
        let sub = NSMenu(title: L("Idioma"))
        sub.delegate = self
        for lang in AppLanguage.allCases {
            let i = NSMenuItem(title: lang.menuTitle, action: #selector(chooseLanguage(_:)), keyEquivalent: "")
            i.target = self
            i.representedObject = lang.rawValue
            sub.addItem(i)
            languageItems.append(i)
            if lang == .system { sub.addItem(.separator()) }
        }
        let holder = NSMenuItem(title: L("Idioma"), action: nil, keyEquivalent: "")
        holder.image = NSImage(systemSymbolName: "globe", accessibilityDescription: nil)
        holder.submenu = sub
        return holder
    }

    @objc private func chooseLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let lang = AppLanguage(rawValue: raw),
              lang != AppLanguage.selected else { return }
        lang.apply()
        showApp()
        let alert = NSAlert()
        alert.messageText = L("Reiniciar o Captura para trocar o idioma?")
        alert.informativeText = L("O novo idioma vale depois que o app abre de novo.")
        alert.addButton(withTitle: L("Reiniciar agora"))
        alert.addButton(withTitle: L("Depois"))
        if alert.runModal() == .alertFirstButtonReturn { relaunch() } else { updateActivationPolicy() }
    }

    /// Abre uma nova cópia do app logo depois que esta encerrar.
    private func relaunch() {
        let path = Bundle.main.bundlePath
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", path]
        try? p.run()
        NSApp.terminate(nil)
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            showApp()
            let alert = NSAlert()
            alert.messageText = L("Não foi possível alterar a abertura automática")
            alert.informativeText = error.localizedDescription + "\n\n" + L("Dica: instale o Captura na pasta Aplicativos (./build.sh --install).")
            alert.runModal()
            updateActivationPolicy()
        }
    }

    @objc private func showAbout() {
        showApp()
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: NSAttributedString(
                string: L("Captura de tela, anotações e biblioteca.\n⌃⇧C região · ⌃⇧2 janela · ⌃⇧3 tela inteira · ⌃⇧L biblioteca"),
                attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]
            ),
        ])
    }

    func capture(_ mode: CaptureMode) {
        guard !capturing else { return }
        capturing = true
        countdownTimer?.invalidate()

        // Lista de janelas antes de qualquer coisa sair da frente (para saber de onde veio a captura).
        let detector = SourceDetector()

        // Como no Snagit: a biblioteca sai da frente durante a captura e volta depois.
        let hideLibrary = libraryWindow?.isVisible == true
        if hideLibrary { libraryWindow?.orderOut(nil) }
        let delay: TimeInterval = hideLibrary ? 0.3 : 0

        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard mode != .fullScreen else {
                self?.runScreencapture(mode, restoreLibrary: hideLibrary, detector: detector, locator: nil)
                return
            }
            // Foto das telas antes da seleção, para depois saber onde ficou a área escolhida.
            DispatchQueue.global(qos: .userInitiated).async {
                let locator = ScreenLocator()
                DispatchQueue.main.async {
                    self?.runScreencapture(mode, restoreLibrary: hideLibrary, detector: detector, locator: locator)
                }
            }
        }
    }

    private func runScreencapture(_ mode: CaptureMode, restoreLibrary: Bool, detector: SourceDetector,
                                  locator: ScreenLocator?) {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("captura-\(UUID().uuidString).png")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        // Tela inteira não é interativa: o próprio screencapture inclui o ponteiro (-C).
        let cursorFlag = mode == .fullScreen && Settings.showCursor ? ["-C"] : []
        process.arguments = mode.arguments + cursorFlag + [tmp.path]
        let errPipe = Pipe()
        process.standardError = errPipe
        Log.write("iniciando screencapture \(process.arguments ?? [])")
        process.terminationHandler = { [weak self] p in
            let err = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            let exists = FileManager.default.fileExists(atPath: tmp.path)
            Log.write("screencapture terminou (status \(p.terminationStatus), arquivo: \(exists)) \(err)")
            let blocked = !exists && err.contains("could not create image")
            DispatchQueue.main.async {
                detector.stopTracking()
                guard let self else { return }
                self.capturing = false
                if restoreLibrary {
                    if exists { self.libraryWindow?.orderFront(nil) } else { self.showLibrary() }
                }
                if blocked {
                    self.showPermissionAlert()
                } else {
                    let area = exists ? self.locateAndAddCursor(tmp, mode: mode, detector: detector, locator: locator) : nil
                    let source = exists ? detector.detect(mode: mode, area: area) : nil
                    if let source { Log.write("origem: \(source.app) — \(source.title)") }
                    self.finishCapture(tmp, source: source)
                }
            }
        }
        detector.startTracking()
        do {
            try process.run()
        } catch {
            detector.stopTracking()
            capturing = false
            if restoreLibrary { showLibrary() }
            NSAlert(error: error).runModal()
        }
    }

    /// Região e janela: acha a área capturada na foto da tela tirada no atalho, desenha o ponteiro
    /// onde ele estava (se estiver dentro) e devolve a área, para descobrir de que janela veio.
    /// Não desenha se a captura começou pelo próprio Captura (o ponteiro estava no botão Capturar).
    private func locateAndAddCursor(_ url: URL, mode: CaptureMode, detector: SourceDetector,
                                    locator: ScreenLocator?) -> CGRect? {
        guard mode != .fullScreen, let locator, let image = PixelBuffer(url: url) else { return nil }
        let isWindow = mode == .window || (image.opaqueBounds().map { $0 != image.fullRect } ?? false)
        guard let match = locator.locate(image, isWindow: isWindow, windowFrames: detector.windowFrames) else {
            Log.write("área capturada não localizada na tela"); return nil
        }
        let area = match.globalRect
        Log.write("área capturada: \(area)")
        guard Settings.showCursor else { return area }
        guard !detector.startedFromCaptura else { Log.write("ponteiro: captura iniciada pelo Captura"); return area }
        let d = match.display, s = d.scale
        let p = CGPoint(x: (detector.cursorPoint.x - d.bounds.minX) * s - match.offset.x,
                        y: (detector.cursorPoint.y - d.bounds.minY) * s - match.offset.y)
        guard match.opaque.contains(p) else { Log.write("ponteiro fora da área"); return area }
        let ok = CursorOverlay.apply(to: url, at: p, scale: s, cursor: detector.cursorImage, hotSpot: detector.cursorHotSpot)
        Log.write("ponteiro desenhado: \(ok)")
        return area
    }

    /// O macOS bloqueia a captura até o usuário liberar "Gravação de Tela" para o app.
    private func showPermissionAlert() {
        showApp()
        let alert = NSAlert()
        alert.messageText = L("O Captura precisa de permissão para gravar a tela")
        alert.informativeText = L("Em Ajustes do Sistema › Privacidade e Segurança › Gravação de Tela e Áudio do Sistema, ative o Captura. Se ele já estiver na lista, remova-o (botão −) e adicione de novo.\n\nDepois, reabra o Captura (o macOS oferece “Sair e Reabrir”).")
        alert.addButton(withTitle: L("Abrir Ajustes"))
        alert.addButton(withTitle: L("Agora não"))
        if alert.runModal() == .alertFirstButtonReturn {
            CGRequestScreenCaptureAccess()
            let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!
            NSWorkspace.shared.open(url)
        }
        updateActivationPolicy()
    }

    private func finishCapture(_ tmp: URL, source: CaptureSource? = nil) {
        // Sem arquivo = o usuário cancelou com Esc.
        guard FileManager.default.fileExists(atPath: tmp.path) else { return }
        do {
            let item = try LibraryStore.shared.importCapture(from: tmp, source: source)
            if Settings.autoCopy { LibraryStore.shared.copy(item) }
            openEditor(item)
        } catch {
            showApp()
            NSAlert(error: error).runModal()
        }
    }

    // MARK: Janelas

    func openEditor(_ item: CaptureItem) {
        showApp()
        if let existing = editors.first(where: { $0.item.id == item.id }) {
            existing.window?.makeKeyAndOrderFront(nil)
            return
        }
        guard let editor = EditorWindowController(item: item) else {
            let alert = NSAlert()
            alert.messageText = L("Não foi possível abrir esta captura.")
            alert.runModal()
            return
        }
        editor.onClose = { [weak self] e in
            self?.editors.removeAll { $0 === e }
            self?.updateActivationPolicy()
        }
        editors.append(editor)
        editor.showWindow(nil)
        editor.window?.makeKeyAndOrderFront(nil)
    }

    @objc func showLibrary() {
        if libraryWindow == nil {
            let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 900, height: 620),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable],
                             backing: .buffered, defer: false)
            w.title = L("Biblioteca — Captura")
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: LibraryView(
                store: LibraryStore.shared,
                onOpen: { [weak self] in self?.openEditor($0) },
                onCapture: { [weak self] in self?.capture($0) },
                onCaptureDelayed: { [weak self] in self?.captureDelayedFromLibrary() }
            ))
            w.center()
            w.setFrameAutosaveName("Biblioteca")
            w.delegate = self
            libraryWindow = w
        }
        LibraryStore.shared.reload()
        showApp()
        libraryWindow?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        if (notification.object as? NSWindow) === libraryWindow { updateActivationPolicy() }
    }

    /// Com janelas abertas o app aparece no Dock e no ⌘Tab; sem janelas, fica só na barra de menus.
    private func showApp() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func updateActivationPolicy() {
        DispatchQueue.main.async {
            let libraryOpen = self.libraryWindow?.isVisible ?? false
            if self.editors.isEmpty && !libraryOpen {
                NSApp.setActivationPolicy(.accessory)
            }
        }
    }
}
