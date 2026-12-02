import AppKit
import SwiftUI

struct LibraryView: View {
    @ObservedObject var store: LibraryStore
    var onOpen: (CaptureItem) -> Void
    var onCapture: (CaptureMode) -> Void
    var onCaptureDelayed: () -> Void

    @State private var query = ""
    @State private var renaming: CaptureItem?
    @State private var newName = ""

    private let columns = [GridItem(.adaptive(minimum: 200, maximum: 300), spacing: 16)]

    private var filtered: [CaptureItem] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return store.items }
        return store.items.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.dateTitle.localizedCaseInsensitiveContains(q)
                || ($0.sourceApp ?? "").localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
        }
        .frame(minWidth: 560, minHeight: 380)
        .alert(L("Renomear captura"), isPresented: Binding(
            get: { renaming != nil },
            set: { if !$0 { renaming = nil } }
        )) {
            TextField(L("Nome"), text: $newName)
            Button(L("Renomear")) {
                if let item = renaming { store.rename(item, to: newName) }
                renaming = nil
            }
            Button(L("Cancelar"), role: .cancel) { renaming = nil }
        } message: {
            Text(L("Deixe em branco para voltar a usar a data."))
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField(L("Buscar por nome, app ou data"), text: $query)
                    .textFieldStyle(.plain)
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.secondary.opacity(0.25)))
            .frame(maxWidth: 280)

            Text(countLabel).foregroundStyle(.secondary).font(.callout)
            Spacer()
            Button { NSWorkspace.shared.open(store.root) } label: {
                Label(L("Abrir pasta"), systemImage: "folder")
            }
            captureButton
        }
        .padding(12)
    }

    /// Botão principal em destaque (captura uma região) + menu com as outras opções.
    private var captureButton: some View {
        HStack(spacing: 2) {
            Button { onCapture(.region) } label: {
                Label(L("Capturar"), systemImage: "camera.viewfinder")
                    .padding(.horizontal, 4)
            }
            .keyboardShortcut("n")
            .help(L("Capturar uma região da tela (⌘N, ou ⌃⇧C de qualquer app)"))

            Menu {
                Button { onCapture(.region) } label: { Label(L("Região") + "  ⌃⇧C", systemImage: "rectangle.dashed") }
                Button { onCapture(.window) } label: { Label(L("Janela") + "  ⌃⇧2", systemImage: "macwindow") }
                Button { onCapture(.fullScreen) } label: { Label(L("Tela inteira") + "  ⌃⇧3", systemImage: "display") }
                Divider()
                Button { onCaptureDelayed() } label: { Label(L("Tela inteira em 5 s"), systemImage: "timer") }
            } label: {
                Image(systemName: "chevron.down")
            }
            .menuIndicator(.hidden)
            .menuStyle(.button)
            .fixedSize()
            .help(L("Outras formas de captura"))
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }

    private var countLabel: String {
        let n = filtered.count
        return n == 1 ? L("1 captura") : L("%d capturas", n)
    }

    @ViewBuilder
    private var content: some View {
        if store.items.isEmpty {
            VStack(spacing: 14) {
                placeholder(icon: "photo.on.rectangle.angled", title: L("Nenhuma captura ainda"),
                            subtitle: L("Clique em Capturar ou use ⌃⇧C de qualquer app."))
                    .frame(maxHeight: 160)
                HStack(spacing: 10) {
                    Button { onCapture(.region) } label: { Label(L("Região"), systemImage: "rectangle.dashed") }
                    Button { onCapture(.window) } label: { Label(L("Janela"), systemImage: "macwindow") }
                    Button { onCapture(.fullScreen) } label: { Label(L("Tela inteira"), systemImage: "display") }
                }
                .controlSize(.large)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if filtered.isEmpty {
            placeholder(icon: "magnifyingglass", title: L("Nada encontrado"),
                        subtitle: L("Nenhuma captura corresponde a “%@”.", query))
        } else {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(filtered) { item in
                        LibraryCell(item: item, store: store)
                            .onTapGesture(count: 2) { onOpen(item) }
                            .onDrag { NSItemProvider(contentsOf: store.shareableFile(for: item)) ?? NSItemProvider() }
                            .contextMenu {
                                Button(L("Abrir no editor")) { onOpen(item) }
                                Button(L("Copiar imagem")) { store.copy(item) }
                                Button(L("Renomear…")) {
                                    newName = item.name ?? ""
                                    renaming = item
                                }
                                Button(L("Mostrar no Finder")) {
                                    NSWorkspace.shared.activateFileViewerSelecting([item.displayURL])
                                }
                                Divider()
                                Button(L("Mover para o Lixo"), role: .destructive) { store.trash(item) }
                            }
                    }
                }
                .padding(16)
            }
        }
    }

    private func placeholder(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 42)).foregroundStyle(.tertiary)
            Text(title).font(.headline)
            Text(subtitle).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct LibraryCell: View {
    let item: CaptureItem
    let store: LibraryStore

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ZStack {
                Rectangle().fill(Color(nsColor: .underPageBackgroundColor))
                if let img = store.thumbnail(for: item) {
                    Image(nsImage: img).resizable().scaledToFit().padding(6)
                }
            }
            .frame(height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.25)))

            Text(item.title).font(.callout).lineLimit(1).truncationMode(.tail)
            if item.name != nil {
                Text([item.sourceApp, item.dateTitle].compactMap { $0 }.filter { $0 != item.title }
                        .joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .contentShape(Rectangle())
        .help(item.title + "\n" + L("Clique duas vezes para editar. Arraste para outro app. Botão direito para mais opções."))
    }
}
