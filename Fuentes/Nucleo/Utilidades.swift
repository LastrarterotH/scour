import Foundation

enum Proceso {
    struct Resultado {
        var salida: String
        var codigo: Int32
    }

    /// Corre un programa y devuelve su salida (estándar y de error juntas).
    @discardableResult
    static func correr(_ ruta: String, _ argumentos: [String], limite: TimeInterval = 120) -> Resultado {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: ruta)
        p.arguments = argumentos
        let tubo = Pipe()
        p.standardOutput = tubo
        p.standardError = tubo
        p.standardInput = FileHandle.nullDevice
        do { try p.run() } catch {
            return Resultado(salida: "No se pudo ejecutar \(ruta): \(error.localizedDescription)", codigo: 127)
        }
        var datos = Data()
        let lector = DispatchQueue(label: Marca.prefijoInterno + ".proceso")
        let listo = DispatchSemaphore(value: 0)
        lector.async {
            datos = tubo.fileHandleForReading.readDataToEndOfFile()
            listo.signal()
        }
        if listo.wait(timeout: .now() + limite) == .timedOut {
            p.terminate()
            _ = listo.wait(timeout: .now() + 2)
        }
        p.waitUntilExit()
        return Resultado(salida: String(data: datos, encoding: .utf8) ?? "", codigo: p.terminationStatus)
    }
}

enum Disco {
    /// Tamaño real ocupado en disco, sin seguir enlaces.
    static func tamano(_ ruta: String) -> Int64 {
        let url = URL(fileURLWithPath: ruta)
        let claves: Set<URLResourceKey> = [.isSymbolicLinkKey, .isDirectoryKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey]
        guard let v = try? url.resourceValues(forKeys: claves) else { return 0 }
        if v.isSymbolicLink == true || v.isDirectory != true {
            return Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0)
        }
        var total: Int64 = 0
        guard let en = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(claves), options: [], errorHandler: { _, _ in true }) else { return 0 }
        for case let hijo as URL in en {
            guard let hv = try? hijo.resourceValues(forKeys: claves) else { continue }
            if hv.isDirectory == true && hv.isSymbolicLink != true { continue }
            total += Int64(hv.totalFileAllocatedSize ?? hv.fileAllocatedSize ?? 0)
        }
        return total
    }

    /// Existe algo en esa ruta, aunque sea un enlace roto.
    static func existe(_ ruta: String) -> Bool {
        var st = stat()
        return lstat(ruta, &st) == 0
    }

    static func esEnlace(_ ruta: String) -> Bool {
        var st = stat()
        guard lstat(ruta, &st) == 0 else { return false }
        return (st.st_mode & S_IFMT) == S_IFLNK
    }

    static func esCarpeta(_ ruta: String) -> Bool {
        var st = stat()
        guard lstat(ruta, &st) == 0 else { return false }
        return (st.st_mode & S_IFMT) == S_IFDIR
    }

    /// Resuelve "." y ".." sin tocar nada más (no sigue enlaces ni recorta /private).
    static func normalizar(_ ruta: String) -> String {
        var partes: [Substring] = []
        for p in ruta.split(separator: "/", omittingEmptySubsequences: true) {
            if p == "." { continue }
            if p == ".." { if !partes.isEmpty { partes.removeLast() }; continue }
            partes.append(p)
        }
        return "/" + partes.joined(separator: "/")
    }

    static func hijos(_ ruta: String) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: ruta)) ?? []
    }
}

enum Formato {
    static func bytes(_ n: Int64) -> String {
        if n <= 0 { return "0 KB" }
        let f = ByteCountFormatter()
        f.countStyle = .file
        f.allowedUnits = [.useKB, .useMB, .useGB]
        f.zeroPadsFractionDigits = false
        return f.string(fromByteCount: n)
    }

    static func fecha(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_CL")
        f.dateFormat = "d 'de' MMMM 'de' yyyy, HH:mm"
        return f.string(from: d)
    }

    /// "30 ago 2026"
    static func dia(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_CL")
        f.dateFormat = "d MMM yyyy"
        return f.string(from: d).replacingOccurrences(of: ".", with: "")
    }

    /// "Hoy, 18:42" / "Ayer, 21:10" / "5 dic, 11:32" / "5 dic 2025, 11:32"
    static func fechaRelativa(_ d: Date, ahora: Date = Date()) -> String {
        let cal = Calendar.current
        let dias = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: ahora)).day ?? 0
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_CL")
        f.dateFormat = "HH:mm"
        let hora = f.string(from: d)
        if dias == 0 { return "Hoy, " + hora }
        if dias == 1 { return "Ayer, " + hora }
        let mismoAnio = cal.component(.year, from: d) == cal.component(.year, from: ahora)
        f.dateFormat = mismoAnio ? "d MMM, HH:mm" : "d MMM yyyy, HH:mm"
        return f.string(from: d).replacingOccurrences(of: ".", with: "")
    }

    /// "hoy", "ayer", "hace 6 días", "hace 3 meses", "hace 2 años"
    static func hace(_ d: Date, ahora: Date = Date()) -> String {
        let calendario = Calendar.current
        let dias = calendario.dateComponents([.day], from: calendario.startOfDay(for: d), to: calendario.startOfDay(for: ahora)).day ?? 0
        if dias <= 0 { return "hoy" }
        if dias == 1 { return "ayer" }
        if dias < 60 { return "hace \(dias) días" }
        if dias < 730 { return "hace \(dias / 30) meses" }
        return "hace \(dias / 365) años"
    }

    static func hora(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: d)
    }

    static func segundos(_ s: Double) -> String {
        String(format: "%.1f s", locale: Locale(identifier: "es_CL"), s)
    }

    static func sello(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd_HHmmss"
        return f.string(from: d)
    }
}
