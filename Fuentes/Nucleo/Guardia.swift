import Foundation

/// Última barrera antes de borrar: decide si una ruta se puede tocar.
/// Nada llega al disco (ni al guion de administrador) sin pasar por aquí.
struct Guardia {
    let entorno: Entorno
    private let protegidas: Set<String>
    private let prohibidas: [String]
    private let permitidas: [String]

    /// Carpetas estándar de una Biblioteca de macOS. Nunca se borran enteras.
    private static let carpetasDeBiblioteca = [
        "Accounts", "Apple", "Application Scripts", "Application Support", "Assistant", "Assistants", "Audio",
        "Autosave Information", "Bluetooth", "Caches", "Calendars", "Catacomb", "CloudStorage", "ColorPickers",
        "Colors", "ColorSync", "Components", "Compositions", "ContainerManager", "Containers", "Cookies",
        "CoreAnalytics", "CoreFollowUp", "CoreMediaIO", "Daemon Containers", "DataAccess", "DataDeliveryServices",
        "DES", "Developer", "Dictionaries", "DirectoryServices", "Documentation", "DuetExpertCenter", "Extensions",
        "Favorites", "FileProvider", "Filesystems", "FontCollections", "Fonts", "Frameworks", "FrontBoard",
        "GPUBundles", "Graphics", "Group Containers", "HomeKit", "HTTPStorages", "IdentityServices", "Image Capture",
        "Input Methods", "InstallerSandboxes", "IntelligencePlatform", "Internet Plug-Ins", "Java", "KernelCollections",
        "Keyboard", "Keyboard Layouts", "KeyboardServices", "Keychains", "LanguageModeling", "LaunchAgents",
        "LaunchDaemons", "Logs", "Mail", "Managed Preferences", "Messages", "Metadata", "Mobile Documents",
        "Modem Scripts", "News", "OpenDirectory", "OSAnalytics", "Passes", "Perl", "PersonalizationPortrait",
        "Photos", "PreferencePanes", "Preferences", "Printers", "PrivilegedHelperTools", "Python", "QuickLook",
        "Receipts", "Reminders", "ResponseKit", "Ruby", "Safari", "SafariSafeBrowsing", "Sandbox",
        "Saved Application State", "Screen Savers", "ScreenRecordings", "Scripts", "Security", "Services", "Sharing",
        "Shortcuts", "Sounds", "Speech", "Spelling", "Spotlight", "StagedExtensions", "StartupItems", "StatusKit",
        "Stickers", "Suggestions", "SyncedPreferences", "SystemExtensions", "SystemMigration", "SystemProfiler",
        "Translation", "Trial", "Updates", "User Pictures", "Video", "Weather", "WebKit", "WebServer", "Widgets",
        "Workflows",
    ]

    /// Archivos y carpetas ocultos de la carpeta personal que no son de ninguna app en particular.
    private static let ocultosIntocables = [
        ".Trash", ".ssh", ".gnupg", ".claude", ".config", ".local", ".cache", ".zshrc", ".zprofile", ".zshenv",
        ".zsh_history", ".zsh_sessions", ".bashrc", ".bash_profile", ".bash_history", ".profile", ".gitconfig",
        ".gitignore", ".gitignore_global", ".npmrc", ".npm", ".CFUserTextEncoding", ".DS_Store", ".aws", ".kube",
        ".oh-my-zsh", ".viminfo", ".vimrc", ".lesshst",
    ]

    /// Carpetas de datos de macOS y de las apps de Apple que no llevan "com.apple" en el nombre.
    /// Una app que se llame igual que una de ellas no tiene por qué ser su dueña.
    private static let datosDeApple: Set<String> = [
        "addressbook", "animoji", "callhistorydb", "callhistorytransactions", "clouddocs", "contactsd", "controlcenter",
        "crashreporter", "differentialprivacy", "diskimages", "facetime", "familycircled", "fileprovider", "homeenergyd",
        "icdd", "icloud", "identityservicesd", "knowledge", "locationaccessstored", "mobilesync", "music",
        "networkserviceproxy", "sesstorage", "syncservices", "tipsd", "tv", "proapps", "dock", "apple", "itunes",
        "ilifemediabrowser", "quick look", "accountsd", "assistantd",
    ]

    /// El nombre lleva "com.apple" como pieza completa: es de Apple, lo declare quien lo declare.
    static func llevaIdentificadorDeApple(_ nombre: String) -> Bool {
        let f = nombre.lowercased()
        var desde = f.startIndex
        while let r = f.range(of: "com.apple", range: desde..<f.endIndex) {
            let antes = r.lowerBound == f.startIndex ? nil : f[f.index(before: r.lowerBound)]
            let despues = r.upperBound == f.endIndex ? nil : f[r.upperBound]
            let libreAntes = antes.map { !($0.isLetter || $0.isNumber) } ?? true
            let libreDespues = despues.map { !($0.isLetter || $0.isNumber) } ?? true
            if libreAntes && libreDespues { return true }
            desde = f.index(after: r.lowerBound)
        }
        return false
    }

    init(entorno e: Entorno) {
        entorno = e
        var p: Set<String> = [e.home, e.raiz.isEmpty ? "/" : e.raiz]
        for n in ["/Applications", "/Library", "/System", "/Users", "/Users/Shared", "/usr", "/usr/local",
                  "/usr/local/bin", "/usr/local/lib", "/usr/local/share", "/usr/local/etc", "/usr/local/opt",
                  "/bin", "/sbin", "/etc", "/var", "/tmp", "/private", "/private/etc", "/private/var",
                  "/private/tmp", "/private/var/db", "/private/var/db/receipts", "/private/var/folders",
                  "/opt", "/opt/homebrew", "/opt/homebrew/bin", "/Volumes", "/cores", "/dev", "/Network"] {
            p.insert(e.sis(n))
        }
        for n in ["Library", "Applications", "Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures",
                  "Public", "Code", "bin", ".local/share", ".local/bin"] + Guardia.ocultosIntocables {
            p.insert(e.home + "/" + n)
        }
        for n in Guardia.carpetasDeBiblioteca {
            p.insert(e.lib(n))
            p.insert(e.sis("/Library/" + n))
        }
        for lugar in Lugares.todos(e) { p.insert(lugar.ruta) }
        for n in [Marca.nombre] + Marca.nombresAnteriores { p.insert(e.lib("Application Support/" + n)) }
        protegidas = p

        prohibidas = ["/System", "/bin", "/sbin", "/dev", "/Volumes", "/cores", "/Network", "/private/etc", "/etc"].map { e.sis($0) }

        permitidas = [
            e.home + "/Library", e.home + "/Applications", e.home + "/.config", e.home + "/.local/share",
            e.home + "/.local/bin", e.home + "/.cache", e.home + "/bin",
            e.sis("/Applications"), e.sis("/Library"), e.sis("/Users/Shared"),
            e.sis("/private/var/db/receipts"), e.sis("/usr/local"), e.sis("/opt/homebrew/bin"),
        ]
    }

    private func dentro(_ ruta: String, _ base: String) -> Bool { ruta.hasPrefix(base + "/") }

    /// Devuelve nil si la ruta se puede borrar; si no, explica por qué no.
    func motivoRechazo(_ ruta: String, comoApp: Bool = false) -> String? {
        guard ruta.hasPrefix("/") else { return "no es una ruta completa" }
        if ruta.unicodeScalars.contains(where: { $0.value < 32 || $0.value == 127 }) {
            return "tiene caracteres de control"
        }
        let partes = ruta.split(separator: "/", omittingEmptySubsequences: false).dropFirst()
        if partes.isEmpty || partes.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }) {
            return "la ruta no está normalizada"
        }
        if protegidas.contains(ruta) { return "es una carpeta base del sistema o del usuario" }
        for zona in prohibidas where ruta == zona || dentro(ruta, zona) {
            return "pertenece al sistema operativo"
        }
        let usr = entorno.sis("/usr")
        if dentro(ruta, usr) && !dentro(ruta, usr + "/local") { return "pertenece al sistema operativo" }

        let ultimo = String(partes.last!).lowercased()
        if Guardia.llevaIdentificadorDeApple(ultimo) { return "es de Apple" }

        if comoApp {
            guard ultimo.hasSuffix(".app"), partes.count >= 2 else { return "no es una aplicación" }
            return nil
        }
        if Guardia.datosDeApple.contains(ultimo) { return "son datos de macOS o de una app de Apple" }

        let padre = (ruta as NSString).deletingLastPathComponent
        if padre == entorno.home {
            return ultimo.hasPrefix(".") ? nil : "es un elemento de tu carpeta personal"
        }
        if entorno.carpetasVolatiles.contains(padre) { return nil }
        for base in permitidas where dentro(ruta, base) { return nil }
        return "está fuera de las zonas donde las apps dejan rastros"
    }

    func esBorrable(_ ruta: String, comoApp: Bool = false) -> Bool {
        motivoRechazo(ruta, comoApp: comoApp) == nil
    }

    /// Igual que `motivoRechazo`, pero además exige que la carpeta que contiene el elemento
    /// sea real y no se alcance a través de un enlace (que podría llevar a otra parte del disco).
    func motivoRechazoEnDisco(_ ruta: String, comoApp: Bool = false) -> String? {
        if let m = motivoRechazo(ruta, comoApp: comoApp) { return m }
        let padre = (ruta as NSString).deletingLastPathComponent
        guard let real = realpath(padre, nil) else { return "su carpeta ya no existe" }
        defer { free(real) }
        if String(cString: real) != padre { return "se llega a ella a través de un enlace" }
        return nil
    }
}
