import Foundation

/// Quita del Dock el ícono de una app desinstalada (si no, queda con un signo de interrogación).
enum Dock {
    private static let dominio = "com.apple.dock" as CFString
    private static let listas = ["persistent-apps", "recent-apps"]

    private static func ruta(de item: [String: Any]) -> String? {
        guard let tile = item["tile-data"] as? [String: Any],
              let archivo = tile["file-data"] as? [String: Any],
              let texto = archivo["_CFURLString"] as? String else { return nil }
        var ruta: String
        if texto.hasPrefix("file://"), let url = URL(string: texto) {
            ruta = url.path
        } else {
            ruta = texto.removingPercentEncoding ?? texto
        }
        while ruta.count > 1, ruta.hasSuffix("/") { ruta.removeLast() }
        return ruta
    }

    private static func esDeLaApp(_ item: [String: Any], rutaApp: String, bundleID: String?, idCompartido: Bool) -> Bool {
        if ruta(de: item) == rutaApp { return true }
        if !idCompartido, let bundleID,
           let id = (item["tile-data"] as? [String: Any])?["bundle-identifier"] as? String,
           id.lowercased() == bundleID.lowercased() {
            return true
        }
        return false
    }

    static func filtrar(_ items: [[String: Any]], rutaApp: String, bundleID: String?, idCompartido: Bool)
        -> (quedan: [[String: Any]], quitados: Int) {
        let quedan = items.filter { !esDeLaApp($0, rutaApp: rutaApp, bundleID: bundleID, idCompartido: idCompartido) }
        return (quedan, items.count - quedan.count)
    }

    private static func leer(_ lista: String) -> [[String: Any]] {
        CFPreferencesAppSynchronize(dominio)
        return (CFPreferencesCopyAppValue(lista as CFString, dominio) as? [[String: Any]]) ?? []
    }

    static func contiene(rutaApp: String, bundleID: String?, idCompartido: Bool) -> Bool {
        listas.contains { filtrar(leer($0), rutaApp: rutaApp, bundleID: bundleID, idCompartido: idCompartido).quitados > 0 }
    }

    /// Quita los íconos y reinicia el Dock. Devuelve cuántos quitó.
    static func quitar(rutaApp: String, bundleID: String?, idCompartido: Bool) -> Int {
        var total = 0
        for lista in listas {
            let r = filtrar(leer(lista), rutaApp: rutaApp, bundleID: bundleID, idCompartido: idCompartido)
            guard r.quitados > 0 else { continue }
            CFPreferencesSetAppValue(lista as CFString, r.quedan as CFArray, dominio)
            total += r.quitados
        }
        if total > 0 {
            CFPreferencesAppSynchronize(dominio)
            Proceso.correr("/usr/bin/killall", ["Dock"], limite: 10)
        }
        return total
    }
}
