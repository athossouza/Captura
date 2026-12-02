import AppKit

/// Texto traduzido. As chaves são o próprio texto em português; a tradução em inglês fica em
/// Resources/en.lproj/Localizable.strings (copiada para dentro do app pelo build.sh).
func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }

func L(_ key: String, _ args: CVarArg...) -> String {
    String(format: NSLocalizedString(key, comment: ""), arguments: args)
}

/// Idioma da interface: o do sistema (padrão) ou um escolhido no menu Idioma.
enum AppLanguage: String, CaseIterable {
    case system, portuguese = "pt-BR", english = "en"

    /// Nome sempre no próprio idioma, para quem não entende o idioma atual achar o seu.
    var menuTitle: String {
        switch self {
        case .system: return L("Automático (idioma do sistema)")
        case .portuguese: return "Português"
        case .english: return "English"
        }
    }

    /// Escolha salva (AppleLanguages no domínio do app).
    static var selected: AppLanguage {
        guard let langs = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?["AppleLanguages"] as? [String],
              let first = langs.first else { return .system }
        return first.hasPrefix("pt") ? .portuguese : (first.hasPrefix("en") ? .english : .system)
    }

    /// Idioma em uso agora (o que o macOS escolheu entre os disponíveis no app).
    static var isPortuguese: Bool {
        (Bundle.main.preferredLocalizations.first ?? "en").hasPrefix("pt")
    }

    func apply() {
        if self == .system {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([rawValue], forKey: "AppleLanguages")
        }
        UserDefaults.standard.synchronize()
    }
}
