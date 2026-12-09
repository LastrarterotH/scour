import Foundation

/// Guarda un registro de cada desinstalación: un .json para la app y un .txt para leerlo a simple vista.
struct Bitacora {
    let carpeta: String

    static var porDefecto: Bitacora {
        return Bitacora(carpeta: NSHomeDirectory() + "/Library/Application Support/" + Marca.nombre + "/Registros")
    }

    private static var codificador: JSONEncoder {
        let c = JSONEncoder()
        c.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        c.dateEncodingStrategy = .iso8601
        return c
    }

    private static var decodificador: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    /// Devuelve la ruta del .json guardado.
    @discardableResult
    func guardar(_ informe: Informe, entorno: Entorno, icono: Data? = nil) throws -> String {
        try FileManager.default.createDirectory(atPath: carpeta, withIntermediateDirectories: true)
        let base = carpeta + "/" + Formato.sello(informe.fecha) + " " + Desinstalador.nombreSeguro(informe.app.nombre)
        var sufijo = ""
        var n = 2
        while Disco.existe(base + sufijo + ".json") { sufijo = " (\(n))"; n += 1 }
        let ruta = base + sufijo + ".json"
        var informe = informe
        informe.icono = nil
        if let icono {
            let png = base + sufijo + ".png"
            if (try? icono.write(to: URL(fileURLWithPath: png), options: .atomic)) != nil {
                informe.icono = (png as NSString).lastPathComponent
            }
        }
        try Bitacora.codificador.encode(informe).write(to: URL(fileURLWithPath: ruta), options: .atomic)
        let texto = (ruta as NSString).deletingPathExtension + ".txt"
        try Bitacora.texto(informe, entorno: entorno).write(toFile: texto, atomically: true, encoding: .utf8)
        return ruta
    }

    /// Un nombre de ícono válido es simple: sin "/", sin "..", y termina en .png.
    static func nombreIconoValido(_ nombre: String) -> Bool {
        !nombre.isEmpty && !nombre.contains("/") && !nombre.contains("..") && nombre.hasSuffix(".png")
    }

    /// Ruta del ícono guardado junto al .json del registro (o en la carpeta de la bitácora si no tiene archivo), si existe.
    func rutaIcono(de informe: Informe) -> String? {
        guard let nombre = informe.icono, Bitacora.nombreIconoValido(nombre) else { return nil }
        let donde = informe.archivo.map { ($0 as NSString).deletingLastPathComponent } ?? carpeta
        let ruta = donde + "/" + nombre
        return Disco.existe(ruta) ? ruta : nil
    }

    /// Todos los registros, del más reciente al más antiguo.
    func listar() -> [Informe] {
        var informes: [Informe] = []
        for nombre in Disco.hijos(carpeta) where nombre.hasSuffix(".json") {
            let ruta = carpeta + "/" + nombre
            guard let datos = FileManager.default.contents(atPath: ruta),
                  var informe = try? Bitacora.decodificador.decode(Informe.self, from: datos) else { continue }
            informe.archivo = ruta
            informes.append(informe)
        }
        return informes.sorted { $0.fecha > $1.fecha }
    }

    /// "1 app eliminada" / "11 apps eliminadas"
    static func tituloHistorial(_ cantidad: Int) -> String {
        cantidad == 1 ? "1 app eliminada" : "\(cantidad) apps eliminadas"
    }

    /// Qué pasó, en una frase.
    static func detalle(_ i: Informe) -> String {
        if i.limpio { return "La segunda búsqueda no encontró nada más de la app." }
        var partes: [String] = []
        if !i.fallidas.isEmpty { partes.append(i.fallidas.count == 1 ? "1 acción falló" : "\(i.fallidas.count) acciones fallaron") }
        if !i.restantes.isEmpty { partes.append(i.restantes.count == 1 ? "queda 1 elemento" : "quedan \(i.restantes.count) elementos") }
        let frase = partes.joined(separator: " y ") + "."
        return frase.prefix(1).uppercased() + frase.dropFirst()
    }

    static func resumen(_ i: Informe) -> String {
        (i.limpio ? "Completa. " : "Incompleta. ") + detalle(i)
    }

    static func nombreDeTipo(_ tipo: String) -> String {
        switch tipo {
        case "papelera": return "A la Papelera"
        case "borrar": return "Borrado"
        case "servicio": return "Servicio"
        case "cerrar": return "Cierre"
        case "dock": return "Dock"
        case "llavero": return "Llavero"
        case "limpieza": return "Limpieza"
        case "omitido": return "Omitido"
        case "verificar": return "Verificación"
        default: return "Aviso"
        }
    }

    static func texto(_ i: Informe, entorno: Entorno) -> String {
        var l: [String] = []
        l.append("\(Marca.nombre): registro de desinstalación")
        l.append(String(repeating: "=", count: 38))
        l.append("App:            \(i.app.nombre)\(i.app.version.map { " " + $0 } ?? "")")
        if let id = i.app.bundleID { l.append("Identificador:  \(id)") }
        if let equipo = i.app.teamID { l.append("Desarrollador:  \(equipo)") }
        l.append("Ubicación:      \(entorno.abreviar(i.app.ruta))")
        l.append("Fecha:          \(Formato.fecha(i.fecha))")
        l.append("Modo:           \(i.modo.titulo)")
        l.append("Espacio:        \(Formato.bytes(i.bytesLiberados))\(i.modo == .papelera ? " (se libera al vaciar la Papelera)" : " liberados")")
        l.append("Duración:       \(Formato.segundos(i.duracion))")
        l.append("Resultado:      \(resumen(i))")
        if let ficha = i.ficha {
            l.append("Qué era:        \(ficha.frase(nombre: i.app.nombre))")
            l.append("                \(ficha.veredicto.texto)")
        }
        l.append("")
        l.append("Acciones (\(i.acciones.count))")
        l.append(String(repeating: "-", count: 38))
        for a in i.acciones {
            var linea = "\(Formato.hora(a.hora))  \(a.ok ? "OK    " : "FALLÓ ")  \(nombreDeTipo(a.tipo).padding(toLength: 14, withPad: " ", startingAt: 0))  \(entorno.abreviar(a.objetivo))"
            if a.bytes > 0 { linea += "  (\(Formato.bytes(a.bytes)))" }
            if a.conAdmin { linea += "  [administrador]" }
            l.append(linea)
            if !a.detalle.isEmpty { l.append("                                    \(a.detalle)") }
            if let d = a.destino { l.append("                                    Quedó en: \(entorno.abreviar(d))") }
        }
        if !i.restantes.isEmpty {
            l.append("")
            l.append("Lo que la verificación todavía encontró (\(i.restantes.count))")
            l.append(String(repeating: "-", count: 38))
            for r in i.restantes {
                l.append("\(r.categoria.titulo): \(entorno.abreviar(r.ruta))")
            }
        }
        l.append("")
        return l.joined(separator: "\n")
    }
}
