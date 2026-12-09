import Foundation

/// Pasa los registros que dejó The Eliminator a la carpeta de Scour. Nunca borra un registro: solo lo mueve.
enum Traspaso {
    /// Mueve todo lo que hay en `vieja` a `nueva` sin sobrescribir; devuelve cuántos archivos movió.
    /// Un registro son varios archivos con el mismo nombre (.json, .txt, .png): si alguno choca con uno
    /// de `nueva`, todo el grupo toma el primer sufijo libre " (n)", desde n = 2.
    static func moverRegistros(desde vieja: String, hacia nueva: String) throws -> Int {
        let fm = FileManager.default
        guard fm.fileExists(atPath: vieja) else { return 0 }

        func hay(_ ruta: String) -> Bool { (try? fm.attributesOfItem(atPath: ruta)) != nil }

        let nombres = try fm.contentsOfDirectory(atPath: vieja)
        if nombres.isEmpty == false {
            try fm.createDirectory(atPath: nueva, withIntermediateDirectories: true)
        }

        var grupos: [String: [String]] = [:]
        for n in nombres { grupos[(n as NSString).deletingPathExtension, default: []].append(n) }

        var movidos = 0
        for base in grupos.keys.sorted() {
            let miembros = grupos[base]!.sorted()
            func nombre(_ m: String, _ sufijo: String) -> String {
                let ext = (m as NSString).pathExtension
                return sufijo.isEmpty ? m : base + sufijo + (ext.isEmpty ? "" : "." + ext)
            }
            var sufijo = ""
            var n = 2
            while miembros.contains(where: { hay(nueva + "/" + nombre($0, sufijo)) }) {
                sufijo = " (\(n))"
                n += 1
            }
            for m in miembros {
                try fm.moveItem(atPath: vieja + "/" + m, toPath: nueva + "/" + nombre(m, sufijo))
                movidos += 1
            }
        }

        // Solo se quitan carpetas que quedaron vacías.
        func quitarSiVacia(_ ruta: String) -> Bool {
            guard let resto = try? fm.contentsOfDirectory(atPath: ruta), resto.isEmpty else { return false }
            return quitarCarpetaVacia(ruta)
        }
        if quitarSiVacia(vieja) { _ = quitarSiVacia((vieja as NSString).deletingLastPathComponent) }
        return movidos
    }

    /// Quita una carpeta solo si está vacía (rmdir): si justo recibió un archivo, falla y no borra nada.
    static func quitarCarpetaVacia(_ ruta: String) -> Bool {
        rmdir(ruta) == 0
    }

    /// Traspasa los registros de cada nombre anterior a la carpeta de registros de Scour.
    /// Nunca se llama desde `--privilegiado`.
    @discardableResult static func traspasarAnteriores(home: String = NSHomeDirectory()) -> Int {
        let soporte = home + "/Library/Application Support/"
        let nueva = soporte + Marca.nombre + "/Registros"
        var total = 0
        for anterior in Marca.nombresAnteriores {
            total += (try? moverRegistros(desde: soporte + anterior + "/Registros", hacia: nueva)) ?? 0
        }
        return total
    }
}
