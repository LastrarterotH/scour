import Foundation

/// Un sitio del disco donde las apps suelen dejar cosas.
struct Lugar {
    enum Dominio { case usuario, sistema }

    let ruta: String
    let categoria: Categoria
    /// En carpetas de informes de fallos basta que el nombre empiece igual que la app.
    var prefijoFuerte = false
    /// Entra a las carpetas generales del fabricante (Adobe, Google…) a buscar lo de esta app.
    var descender = false
    /// Carpetas de comandos: solo interesan los enlaces que apuntan dentro de la app.
    var soloEnlaces = false
    /// Todo lo que se encuentre aquí queda sin marcar, para que el usuario decida.
    var soloRevisar = false
    /// Solo mira archivos ocultos (los que empiezan con punto) y compara sin el punto.
    var soloOcultos = false
    /// Carpeta de aplicaciones: nunca propone otras apps.
    var deApps = false
    /// Carpeta de servicios de arranque (launchd).
    var arranque: Dominio? = nil
    /// Lo que hay aquí corre para todo el Mac y se quita como administrador: solo se marca
    /// si su firma es del mismo desarrollador que la app.
    var verificarFirma = false
}

enum Lugares {
    static func todos(_ e: Entorno) -> [Lugar] {
        var l: [Lugar] = []

        // Biblioteca del usuario
        l.append(Lugar(ruta: e.lib("Application Support"), categoria: .datos, descender: true))
        for n in ["Containers", "Group Containers", "Application Scripts", "WebKit", "HTTPStorages", "Cookies", "Autosave Information"] {
            l.append(Lugar(ruta: e.lib(n), categoria: .datos))
        }
        l.append(Lugar(ruta: e.home + "/Library", categoria: .datos, descender: true))
        l.append(Lugar(ruta: e.lib("Preferences"), categoria: .preferencias, descender: true))
        for n in ["Preferences/ByHost", "SyncedPreferences", "Saved Application State",
                  "Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments"] {
            l.append(Lugar(ruta: e.lib(n), categoria: .preferencias))
        }
        l.append(Lugar(ruta: e.lib("Caches"), categoria: .caches, descender: true))
        for n in ["Caches/com.plausiblelabs.crashreporter.data", "Caches/SentryCrash"] {
            l.append(Lugar(ruta: e.lib(n), categoria: .caches))
        }
        for v in e.carpetasVolatiles {
            l.append(Lugar(ruta: v, categoria: .caches))
        }
        l.append(Lugar(ruta: e.lib("Logs"), categoria: .registros, descender: true))
        l.append(Lugar(ruta: e.lib("Logs/DiagnosticReports"), categoria: .registros, prefijoFuerte: true))
        l.append(Lugar(ruta: e.lib("Application Support/CrashReporter"), categoria: .registros, prefijoFuerte: true))
        l.append(Lugar(ruta: e.lib("LaunchAgents"), categoria: .arranque, arranque: .usuario))
        for n in ["Services", "Internet Plug-Ins", "PreferencePanes", "Screen Savers", "QuickLook", "Input Methods", "Spotlight"] {
            l.append(Lugar(ruta: e.lib(n), categoria: .sistema))
        }

        // Carpeta personal: configuración oculta
        l.append(Lugar(ruta: e.home, categoria: .datos, soloRevisar: true, soloOcultos: true))
        l.append(Lugar(ruta: e.home + "/.config", categoria: .datos, soloRevisar: true))
        l.append(Lugar(ruta: e.home + "/.local/share", categoria: .datos, soloRevisar: true))
        l.append(Lugar(ruta: e.home + "/.cache", categoria: .caches, soloRevisar: true))
        l.append(Lugar(ruta: e.home + "/.local/bin", categoria: .sistema, soloEnlaces: true))
        l.append(Lugar(ruta: e.home + "/bin", categoria: .sistema, soloEnlaces: true))

        // Aplicaciones
        l.append(Lugar(ruta: e.sis("/Applications"), categoria: .aplicacion, deApps: true))
        l.append(Lugar(ruta: e.home + "/Applications", categoria: .aplicacion, deApps: true))

        // Biblioteca del sistema
        l.append(Lugar(ruta: e.sis("/Library/Application Support"), categoria: .datos, descender: true))
        l.append(Lugar(ruta: e.sis("/Library"), categoria: .datos, descender: true))
        l.append(Lugar(ruta: e.sis("/Users/Shared"), categoria: .datos, descender: true))
        l.append(Lugar(ruta: e.sis("/Library/Preferences"), categoria: .preferencias, descender: true))
        l.append(Lugar(ruta: e.sis("/Library/Caches"), categoria: .caches, descender: true))
        l.append(Lugar(ruta: e.sis("/Library/Logs"), categoria: .registros, descender: true))
        l.append(Lugar(ruta: e.sis("/Library/Logs/DiagnosticReports"), categoria: .registros, prefijoFuerte: true))
        l.append(Lugar(ruta: e.sis("/Library/Application Support/CrashReporter"), categoria: .registros, prefijoFuerte: true))
        l.append(Lugar(ruta: e.sis("/Library/LaunchAgents"), categoria: .arranque, arranque: .usuario, verificarFirma: true))
        l.append(Lugar(ruta: e.sis("/Library/LaunchDaemons"), categoria: .arranque, arranque: .sistema, verificarFirma: true))
        l.append(Lugar(ruta: e.sis("/Library/PrivilegedHelperTools"), categoria: .arranque, verificarFirma: true))
        l.append(Lugar(ruta: e.sis("/Library/StartupItems"), categoria: .arranque))
        for n in ["Internet Plug-Ins", "PreferencePanes", "Frameworks", "Extensions", "QuickLook", "Screen Savers",
                  "Services", "Spotlight", "Input Methods", "Audio/Plug-Ins/HAL", "Audio/Plug-Ins/Components",
                  "Audio/Plug-Ins/VST", "Audio/Plug-Ins/VST3"] {
            l.append(Lugar(ruta: e.sis("/Library/" + n), categoria: .sistema))
        }
        l.append(Lugar(ruta: e.sis("/private/var/db/receipts"), categoria: .sistema))
        l.append(Lugar(ruta: e.sis("/usr/local/bin"), categoria: .sistema, soloEnlaces: true))
        l.append(Lugar(ruta: e.sis("/opt/homebrew/bin"), categoria: .sistema, soloEnlaces: true))
        return l
    }
}
