import Foundation

/// Contraseñas y llaves que las apps guardan en el llavero de inicio de sesión.
/// Solo se leen los nombres (servicio y cuenta), nunca los secretos.
enum Llavero {
    static var rutaLlavero: String { NSHomeDirectory() + "/Library/Keychains/login.keychain-db" }

    static func analizar(_ volcado: String) -> [EntradaLlavero] {
        var entradas: [EntradaLlavero] = []
        var clase: String? = nil
        var servicio: String? = nil
        var cuenta: String? = nil

        func cerrar() {
            if clase == "genp", let s = servicio, !s.isEmpty {
                let e = EntradaLlavero(servicio: s, cuenta: cuenta)
                if !entradas.contains(e) { entradas.append(e) }
            }
            clase = nil; servicio = nil; cuenta = nil
        }

        for linea in volcado.split(separator: "\n", omittingEmptySubsequences: true) {
            let l = linea.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("keychain:") { cerrar(); continue }
            if l.hasPrefix("class:") {
                clase = l.replacingOccurrences(of: "class:", with: "").trimmingCharacters(in: CharacterSet(charactersIn: " \""))
                continue
            }
            if l.hasPrefix("\"svce\"<blob>=") { servicio = valor(String(l.dropFirst("\"svce\"<blob>=".count))) }
            if l.hasPrefix("\"acct\"<blob>=") { cuenta = valor(String(l.dropFirst("\"acct\"<blob>=".count))) }
        }
        cerrar()
        return entradas
    }

    /// Interpreta un valor del volcado: "texto", 0xHEX "texto escapado" o <NULL>.
    private static func valor(_ crudo: String) -> String? {
        let v = crudo.trimmingCharacters(in: .whitespaces)
        if v == "<NULL>" || v.isEmpty { return nil }
        if v.hasPrefix("0x") {
            let hex = v.dropFirst(2).prefix { $0.isHexDigit }
            var bytes: [UInt8] = []
            var i = hex.startIndex
            while i < hex.endIndex, let j = hex.index(i, offsetBy: 2, limitedBy: hex.endIndex) {
                if let b = UInt8(hex[i..<j], radix: 16) { bytes.append(b) }
                i = j
            }
            return String(bytes: bytes, encoding: .utf8)
        }
        if v.hasPrefix("\""), v.hasSuffix("\""), v.count >= 2 {
            return String(v.dropFirst().dropLast())
        }
        return nil
    }

    static func rastros(de entradas: [EntradaLlavero], patrones: Patrones) -> [Rastro] {
        var resultado: [Rastro] = []
        for e in entradas {
            var c: Coincidencia? = nil
            let sufijo = " Safe Storage"
            if e.servicio.hasSuffix(sufijo),
               patrones.evaluar(String(e.servicio.dropLast(sufijo.count)))?.certeza == .propia {
                c = Coincidencia(certeza: .propia, motivo: "Llave con la que la app cifra sus datos guardados.")
            } else if let ev = patrones.evaluar(e.servicio) {
                c = Coincidencia(certeza: ev.certeza, motivo: "Guardado en el llavero. " + ev.motivo, compartido: ev.compartido)
            }
            guard let c else { continue }
            resultado.append(Rastro(clase: .llavero, ruta: e.servicio, cuenta: e.cuenta, categoria: .llavero,
                                    certeza: c.certeza, motivo: c.motivo + " No pasa por la Papelera.", compartido: c.compartido))
        }
        return resultado
    }

    static func listar() -> [EntradaLlavero] {
        let r = Proceso.correr("/usr/bin/security", ["dump-keychain", rutaLlavero], limite: 30)
        guard r.codigo == 0 else { return [] }
        return analizar(r.salida)
    }

    /// Sin cuenta, el llavero borra la primera llave que tenga ese servicio: solo es seguro si hay una sola.
    static func puedeBorrar(servicio: String, cuenta: String?, entre entradas: [EntradaLlavero]) -> Bool {
        if cuenta != nil { return true }
        return entradas.filter { $0.servicio == servicio }.count <= 1
    }

    @discardableResult
    static func borrar(servicio: String, cuenta: String?) -> Proceso.Resultado {
        if !puedeBorrar(servicio: servicio, cuenta: cuenta, entre: listar()) {
            return Proceso.Resultado(salida: "Hay varias llaves con ese nombre y esta no tiene cuenta: no se borró para no quitar la equivocada.", codigo: 1)
        }
        var args = ["delete-generic-password", "-s", servicio]
        if let cuenta { args += ["-a", cuenta] }
        args.append(rutaLlavero)
        return Proceso.correr("/usr/bin/security", args, limite: 30)
    }
}
