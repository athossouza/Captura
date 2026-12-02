import AppKit
import Combine
import ImageIO

/// Uma captura guardada na biblioteca. Cada captura é uma pasta com:
/// original.png (a captura), annotations.json (anotações editáveis) e rendered.png (resultado final).
struct CaptureItem: Identifiable, Hashable {
    let id: String
    let folder: URL
    let date: Date
    let modified: Date
    var name: String? = nil
    var sourceApp: String? = nil

    var originalURL: URL { folder.appendingPathComponent("original.png") }
    var annotationsURL: URL { folder.appendingPathComponent("annotations.json") }
    var renderedURL: URL { folder.appendingPathComponent("rendered.png") }
    var metaURL: URL { folder.appendingPathComponent("meta.json") }
    var displayURL: URL {
        FileManager.default.fileExists(atPath: renderedURL.path) ? renderedURL : originalURL
    }

    var dateTitle: String { CaptureItem.titleFormatter.string(from: date) }
    var title: String {
        if let name, !name.isEmpty { return name }
        return dateTitle
    }

    static let titleFormatter: DateFormatter = {
        let f = DateFormatter()
        if AppLanguage.isPortuguese {
            f.locale = Locale(identifier: "pt_BR")
            f.dateFormat = "dd/MM/yyyy 'às' HH:mm:ss"
        } else {
            f.locale = Locale(identifier: "en_US")
            f.dateStyle = .medium
            f.timeStyle = .medium
        }
        return f
    }()
}

final class LibraryStore: ObservableObject {
    static let shared = LibraryStore()

    @Published private(set) var items: [CaptureItem] = []
    let root: URL

    private let fm = FileManager.default
    private let thumbs = NSCache<NSString, NSImage>()
    private let idFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        return f
    }()

    private init() {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        // Ajuste oculto para usar outra pasta (ex.: biblioteca de demonstração):
        //   open -a Captura --args -libraryPath /caminho/da/pasta
        if let custom = UserDefaults.standard.string(forKey: "libraryPath"), !custom.isEmpty {
            root = URL(fileURLWithPath: (custom as NSString).expandingTildeInPath, isDirectory: true)
        } else {
            root = base.appendingPathComponent("Captura/Biblioteca", isDirectory: true)
        }
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        reload()
    }

    func reload() {
        let urls = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil,
                                                options: [.skipsHiddenFiles])) ?? []
        items = urls.compactMap { folder in
            let original = folder.appendingPathComponent("original.png")
            guard fm.fileExists(atPath: original.path) else { return nil }
            // A data vem do nome da pasta ("2026-11-30 12.07.55"); se não der, da data do arquivo.
            let created = idFormatter.date(from: String(folder.lastPathComponent.prefix(19)))
                ?? (try? fm.attributesOfItem(atPath: original.path))?[.creationDate] as? Date
                ?? .distantPast
            var item = CaptureItem(id: folder.lastPathComponent, folder: folder, date: created, modified: created)
            let modAttrs = try? fm.attributesOfItem(atPath: item.displayURL.path)
            let modified = (modAttrs?[.modificationDate] as? Date) ?? created
            let meta = readMeta(folder.appendingPathComponent("meta.json"))
            item = CaptureItem(id: item.id, folder: folder, date: created, modified: modified,
                               name: meta.name, sourceApp: meta.sourceApp)
            return item
        }
        .sorted { $0.date > $1.date }
    }

    /// Move um PNG recém-capturado para dentro da biblioteca.
    func importCapture(from tmp: URL, source: CaptureSource? = nil) throws -> CaptureItem {
        let now = Date()
        let name = idFormatter.string(from: now)
        var folder = root.appendingPathComponent(name, isDirectory: true)
        var n = 2
        while fm.fileExists(atPath: folder.path) {
            folder = root.appendingPathComponent("\(name) \(n)", isDirectory: true)
            n += 1
        }
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try fm.moveItem(at: tmp, to: folder.appendingPathComponent("original.png"))
        if let source {
            let meta = CaptureMeta(name: source.suggestedName, crop: nil,
                                   sourceApp: source.app, sourceTitle: source.title)
            if let data = try? JSONEncoder().encode(meta) {
                try? data.write(to: folder.appendingPathComponent("meta.json"), options: .atomic)
            }
        }
        reload()
        return items.first { $0.folder.standardizedFileURL == folder.standardizedFileURL }
            ?? CaptureItem(id: folder.lastPathComponent, folder: folder, date: now, modified: now)
    }

    func loadAnnotations(_ item: CaptureItem) -> [Annotation] {
        guard let data = try? Data(contentsOf: item.annotationsURL) else { return [] }
        return (try? JSONDecoder().decode([Annotation].self, from: data)) ?? []
    }

    func loadMeta(_ item: CaptureItem) -> CaptureMeta { readMeta(item.metaURL) }

    private func readMeta(_ url: URL) -> CaptureMeta {
        guard let data = try? Data(contentsOf: url) else { return CaptureMeta() }
        return (try? JSONDecoder().decode(CaptureMeta.self, from: data)) ?? CaptureMeta()
    }

    private func writeMeta(_ meta: CaptureMeta, for item: CaptureItem) {
        if let data = try? JSONEncoder().encode(meta) {
            try? data.write(to: item.metaURL, options: .atomic)
        }
    }

    func rename(_ item: CaptureItem, to name: String) {
        var meta = loadMeta(item)
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        meta.name = trimmed.isEmpty ? nil : trimmed
        writeMeta(meta, for: item)
        reload()
    }

    func save(_ item: CaptureItem, annotations: [Annotation], crop: CGRect?, rendered: Data?) {
        if let json = try? JSONEncoder().encode(annotations) {
            try? json.write(to: item.annotationsURL, options: .atomic)
        }
        var meta = loadMeta(item)
        meta.crop = crop
        writeMeta(meta, for: item)
        if annotations.isEmpty && crop == nil {
            try? fm.removeItem(at: item.renderedURL)
        } else if let rendered {
            try? rendered.write(to: item.renderedURL, options: .atomic)
        }
        reload()
    }

    /// Miniatura leve (sem carregar a imagem inteira na memória).
    func thumbnail(for item: CaptureItem) -> NSImage? {
        let key = "\(item.id)|\(item.modified.timeIntervalSince1970)" as NSString
        if let t = thumbs.object(forKey: key) { return t }
        guard let src = CGImageSourceCreateWithURL(item.displayURL as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 600,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        let img = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        thumbs.setObject(img, forKey: key)
        return img
    }

    /// Nome de arquivo amigável, ex.: "Zendesk Admin Center.png".
    func fileName(for item: CaptureItem) -> String {
        var base = item.title
        for ch in ["/", ":", "\\", "\n", "\r", "\t"] { base = base.replacingOccurrences(of: ch, with: "-") }
        base = base.trimmingCharacters(in: CharacterSet(charactersIn: " .")).prefix(120).description
        return (base.isEmpty ? "Captura \(item.id)" : base) + ".png"
    }

    /// Cópia temporária com nome amigável, para arrastar para outros apps.
    func shareableFile(for item: CaptureItem) -> URL {
        let dir = fm.temporaryDirectory.appendingPathComponent("Captura-arrastar/\(item.id)", isDirectory: true)
        try? fm.removeItem(at: dir)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let dest = dir.appendingPathComponent(fileName(for: item))
        do { try fm.copyItem(at: item.displayURL, to: dest) } catch { return item.displayURL }
        return dest
    }

    func copy(_ item: CaptureItem) {
        guard let data = try? Data(contentsOf: item.displayURL) else { return }
        Self.copyPNG(data)
    }

    /// Move para o Lixo (dá para recuperar pelo Finder).
    func trash(_ item: CaptureItem) {
        NSWorkspace.shared.recycle([item.folder]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.reload() }
        }
    }

    static func copyPNG(_ data: Data) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.declareTypes([.png, .tiff], owner: nil)
        pb.setData(data, forType: .png)
        if let tiff = NSImage(data: data)?.tiffRepresentation {
            pb.setData(tiff, forType: .tiff)
        }
    }
}
