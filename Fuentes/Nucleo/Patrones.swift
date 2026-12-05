import Foundation

/// Decide, a partir de un nombre de archivo o carpeta, si pertenece a la app que se va a desinstalar.
/// Conoce también las otras apps instaladas para no llevarse nada que sea de ellas.
struct Patrones {
    let app: IdentidadApp
    let fabricante: Fabricante?
    /// Nombres de otras apps instaladas del mismo fabricante o equipo.
    let hermanas: [String]

    private let idPrincipal: String?
    private let idsPropios: [String]
    private let idsAjenos: [String]
    private let idCompartidoCon: [String]
    /// Identificadores de las apps instaladas de otro desarrollador, con el nombre de cada una.
    private let idsDeOtroDesarrollador: [(id: String, nombre: String)]
    private let variantes: [String]
    private let variantesAjenas: Set<String>
    /// Nombres de los fabricantes de las otras apps instaladas ("google", "adobe"…).
    private let fabricantesAjenos: Set<String>
    private let equipo: String?
    private let equipoCompartido: Bool
    /// Cómo se escriben de verdad los identificadores y nombres (para explicarlos en pantalla).
    private var comoSeEscribe: [String: String] = [:]

    private static let extensiones: Set<String> = [
        "plist", "savedstate", "binarycookies", "log", "txt", "json", "db", "sqlite", "sqlite3", "app", "bundle",
        "prefpane", "plugin", "service", "lockfile", "cache", "sfl", "sfl2", "sfl3", "sfl4", "bom", "ips", "crash",
        "diag", "hang", "spin", "xml", "ini", "cfg", "conf", "dat", "data",
    ]
    private static let genericos: Set<String> = [
        "app", "helper", "launcher", "updater", "update", "installer", "uninstaller", "player", "agent", "daemon",
        "service", "main", "electron", "application", "client", "desktop", "setup", "tool", "tools", "mac", "macos",
    ]
    private static let ignorados: Set<String> = [".ds_store", ".localized", "icon\r"]
    /// Piezas que pueden seguir a un identificador sin que eso lo convierta en otro producto.
    private static let sufijosConocidos: Set<String> = extensiones.union(genericos).union([
        "pkg", "shipit", "xpc", "privileged", "login", "loginhelper", "loginitem", "renderer", "gpu", "plugin",
        "framework", "crashreporter", "sentry", "old", "bak", "backup", "tmp", "temp", "lock", "wal", "shm", "journal",
    ])
    /// Piezas que anuncian otra edición del mismo programa, que es otro producto.
    private static let otrasEdiciones: Set<String> = [
        "beta", "canary", "dev", "nightly", "alpha", "insiders", "preview", "testing", "staging", "debug", "edu", "lite",
    ]
    private static let separadores = [" ", "-", "_", "."]

    init(app: IdentidadApp, otras: [IdentidadApp]) {
        self.app = app
        var escritura: [String: String] = [:]
        for id in [app.bundleID].compactMap({ $0 }) + app.idsAnidados + app.ayudantes { escritura[id.lowercased()] = id }
        let principal = app.bundleID?.lowercased()
        let principalValido = principal.flatMap { Patrones.esIdentificador($0) ? $0 : nil }
        idPrincipal = principalValido
        fabricante = Fabricante.de(bundleID: app.bundleID)

        // Identificadores que usan las demás apps instaladas.
        var deOtras: Set<String> = []
        var principalesAjenos: Set<String> = []
        for o in otras {
            if let id = o.bundleID?.lowercased() { deOtras.insert(id); principalesAjenos.insert(id) }
            for id in o.idsAnidados + o.ayudantes { deOtras.insert(id.lowercased()) }
        }

        // Propios: el principal y los ayudantes que ninguna otra app instalada usa.
        // Los ayudantes con privilegios solo cuentan si la app viene de un desarrollador identificado:
        // macOS tampoco los instala de otra forma.
        let ayudantesFiables = app.teamID == nil ? [] : app.ayudantes
        var propios: [String] = []
        if let p = principalValido { propios.append(p) }
        for id in (app.idsAnidados + ayudantesFiables).map({ $0.lowercased() })
        where Patrones.esIdentificador(id) && !deOtras.contains(id) && !propios.contains(id) {
            propios.append(id)
        }
        idsPropios = propios
        idsAjenos = principalesAjenos.filter { $0 != principalValido && Patrones.esIdentificador($0) }.sorted()
        idCompartidoCon = otras.filter { $0.bundleID?.lowercased() == principalValido && principalValido != nil }.map(\.nombre)

        // Un nombre que lleva dentro el identificador de otra app instalada puede estar hecho para pasar por ella.
        // Solo se acepta si las dos son del mismo desarrollador comprobado.
        idsDeOtroDesarrollador = otras.compactMap { o in
            guard let ajeno = o.bundleID?.lowercased(), Patrones.esIdentificador(ajeno) else { return nil }
            if let equipo = app.teamID, o.teamID == equipo { return nil }
            return (ajeno, o.nombre)
        }

        // Nombres propios y ajenos, con sus variantes de escritura.
        // De una app sin desarrollador identificado solo se cree el nombre que se ve: el del archivo.
        var nombres = app.teamID == nil ? [app.nombre] : app.nombres
        if let p = principal, !Patrones.esIdentificador(p) { nombres.append(p) }
        var v: [String] = []
        for n in nombres {
            for variante in Patrones.variantes(de: n) where !v.contains(variante) {
                v.append(variante)
                escritura[variante] = n
            }
        }
        variantes = v.sorted { $0.count > $1.count }
        var ajenas: Set<String> = []
        for o in otras { for n in o.nombres { for variante in Patrones.variantes(de: n) { ajenas.insert(variante) } } }
        variantesAjenas = ajenas
        // Los de las apps del mismo desarrollador comprobado no cuentan: "Adobe Photoshop 2026" puede empezar con "adobe".
        fabricantesAjenos = Set(otras.compactMap { o -> String? in
            if let equipo = app.teamID, o.teamID == equipo { return nil }
            return Fabricante.de(bundleID: o.bundleID)?.nombre
        })

        equipo = app.teamID?.lowercased()
        let mismoEquipo = otras.filter { $0.teamID != nil && $0.teamID?.lowercased() == app.teamID?.lowercased() }
        equipoCompartido = !mismoEquipo.isEmpty
        let prefijo = Fabricante.de(bundleID: app.bundleID)?.prefijo
        let mismoFabricante = otras.filter { o in
            guard let prefijo, let id = o.bundleID?.lowercased() else { return false }
            return id.hasPrefix(prefijo)
        }
        var h: [String] = []
        for o in mismoEquipo + mismoFabricante where !h.contains(o.nombre) { h.append(o.nombre) }
        hermanas = h
        comoSeEscribe = escritura
    }

    private func escrito(_ clave: String) -> String { comoSeEscribe[clave] ?? clave }

    /// Un identificador de app: tiene puntos y no empieza como un grupo ("group.…") ni como un código de equipo
    /// ("UBF8T346G9.…"), que es como se llaman las carpetas compartidas entre varias apps.
    private static func esIdentificador(_ s: String) -> Bool {
        guard s.contains("."), s.count >= 6, let primera = s.split(separator: ".").first else { return false }
        if primera == "group" { return false }
        return !(primera.count == 10 && primera.allSatisfy({ $0.isLetter || $0.isNumber }) && primera.contains(where: \.isNumber))
    }

    /// El nombre tiene forma de identificador (tres piezas con puntos), de grupo ("group.…") o lleva delante
    /// un código de equipo ("UBF8T346G9.…"). Así se llaman las carpetas compartidas, no las apps.
    private static func pareceIdentificador(_ n: String) -> Bool {
        let piezas = n.split(separator: ".", omittingEmptySubsequences: false)
        guard piezas.count >= 2, let primera = piezas.first else { return false }
        if piezas.count >= 3 || primera == "group" { return true }
        return primera.count == 10 && primera.allSatisfy({ $0.isLetter || $0.isNumber }) && primera.contains(where: \.isNumber)
    }

    private static func variantes(de nombre: String) -> [String] {
        let n = nombre.lowercased().trimmingCharacters(in: .whitespaces)
        guard n.count >= 3, !genericos.contains(n), !pareceIdentificador(n) else { return [] }
        var r = [n]
        if n.contains(" ") {
            for reemplazo in ["", "-", "_", "."] {
                let v = n.replacingOccurrences(of: " ", with: reemplazo)
                if v.count >= 3, !r.contains(v) { r.append(v) }
            }
        }
        return r
    }

    private static func sinExtension(_ f: String) -> String {
        let ext = (f as NSString).pathExtension
        guard !ext.isEmpty, extensiones.contains(ext) else { return f }
        return (f as NSString).deletingPathExtension
    }

    /// `id` aparece en `f` como una pieza completa, no como parte de una palabra más larga.
    private static func contieneAcotado(_ f: String, _ id: String) -> Bool {
        var desde = f.startIndex
        while let r = f.range(of: id, range: desde..<f.endIndex) {
            let antes = r.lowerBound == f.startIndex ? nil : f[f.index(before: r.lowerBound)]
            let despues = r.upperBound == f.endIndex ? nil : f[r.upperBound]
            let libreAntes = antes.map { !($0.isLetter || $0.isNumber) } ?? true
            let libreDespues = despues.map { !($0.isLetter || $0.isNumber) } ?? true
            if libreAntes && libreDespues { return true }
            desde = f.index(after: r.lowerBound)
        }
        return false
    }

    private func empiezaCon(_ f: String, _ v: String) -> Bool {
        Patrones.separadores.contains { f.hasPrefix(v + $0) }
    }

    /// Qué viene después del identificador dentro del nombre: cuántas piezas no son extensiones,
    /// roles conocidos ni números, y si alguna anuncia otra edición del programa.
    private static func resto(_ f: String, tras id: String) -> (desconocidas: Int, otraEdicion: Bool) {
        guard let r = f.range(of: id) else { return (0, false) }
        var desconocidas = 0
        var otraEdicion = false
        for pieza in f[r.upperBound...].split(whereSeparator: { !($0.isLetter || $0.isNumber) }) {
            let p = String(pieza)
            if otrasEdiciones.contains(p) { otraEdicion = true }
            if sufijosConocidos.contains(p) || p.allSatisfy(\.isHexDigit) { continue }
            desconocidas += 1
        }
        return (desconocidas, otraEdicion)
    }

    /// En las carpetas de informes de fallos: el nombre exacto seguido de la fecha o del código del informe.
    private static func esInformeDe(_ f: String, _ v: String) -> Bool {
        let resto = f.dropFirst(v.count)
        guard let separador = resto.first, separador == "_" || separador == "-" else { return false }
        let cola = resto.dropFirst()
        if cola.count >= 4, cola.prefix(4).allSatisfy(\.isNumber) { return true }
        return cola.count >= 9 && cola.prefix(8).allSatisfy(\.isHexDigit) && cola.dropFirst(8).first == "-"
    }

    func esCarpetaFabricante(_ nombre: String) -> Bool {
        guard let fabricante else { return false }
        let f = nombre.lowercased()
        return f == fabricante.nombre && !variantes.contains(f)
    }

    private var textoHermanas: String {
        if hermanas.isEmpty { return "No hay otras apps suyas instaladas, pero puede usarlo otra herramienta." }
        return "También puede usarlo: " + hermanas.prefix(4).joined(separator: ", ") + (hermanas.count > 4 ? " y otras." : ".")
    }

    func evaluar(_ nombre: String, prefijoFuerte: Bool = false) -> Coincidencia? {
        let f = nombre.lowercased()
        if f.isEmpty || Patrones.ignorados.contains(f) { return nil }
        // Lo de Apple no se propone nunca, lo declare quien lo declare.
        if Guardia.llevaIdentificadorDeApple(f) { return nil }
        let raiz = Patrones.sinExtension(f)

        // 1. Identificadores: gana el más específico entre el propio y los de otras apps.
        let propio = idsPropios.filter { Patrones.contieneAcotado(f, $0) }.max { $0.count < $1.count }
        let ajeno = idsAjenos.filter { Patrones.contieneAcotado(f, $0) }.max { $0.count < $1.count }
        if let propio {
            if let ajeno, ajeno.count > propio.count { return nil }
            if let duena = idsDeOtroDesarrollador.first(where: { Patrones.contieneAcotado(f, $0.id) }) {
                return Coincidencia(certeza: .revisar,
                                    motivo: "Lleva dentro el identificador de \(duena.nombre), otra app instalada de otro desarrollador.",
                                    compartido: true)
            }
            // Un identificador de dos piezas, o uno que otras apps instaladas extienden, es del fabricante entero:
            // ahí cualquier nombre que siga puede ser de otro producto.
            let esDeFabricante = propio.split(separator: ".").count < 3 || idsAjenos.contains { $0.hasPrefix(propio + ".") }
            let resto = Patrones.resto(f, tras: propio)
            if resto.otraEdicion || resto.desconocidas > (esDeFabricante ? 0 : 1) {
                return Coincidencia(certeza: .revisar,
                                    motivo: "Empieza con el identificador de la app (\(escrito(propio))), pero sigue con otro nombre: puede ser de otro producto.",
                                    compartido: esDeFabricante)
            }
            if propio == idPrincipal, !idCompartidoCon.isEmpty {
                return Coincidencia(certeza: .revisar, motivo: "Lleva el identificador \(escrito(propio)), que también usa \(idCompartidoCon.joined(separator: ", ")).", compartido: true)
            }
            return Coincidencia(certeza: .propia, motivo: "Lleva el identificador de la app (\(escrito(propio))).")
        }
        if ajeno != nil { return nil }

        // 2. Nombre exacto.
        let esNombreAjeno = variantesAjenas.contains(raiz) || variantesAjenas.contains(f)
        if variantes.contains(raiz) || variantes.contains(f) {
            if esNombreAjeno {
                return Coincidencia(certeza: .revisar, motivo: "Se llama igual que esta app, pero otra app instalada usa el mismo nombre.", compartido: true)
            }
            // "Google", pero también "BraveSoftware" si está instalado algo de "brave", o "Epic" si hay algo de "epicgames".
            let parecido = fabricantesAjenos.contains { fab in
                fab == raiz || fab == f || (fab.count >= 4 && raiz.hasPrefix(fab)) || (raiz.count >= 4 && fab.hasPrefix(raiz))
            }
            if parecido {
                return Coincidencia(certeza: .revisar, motivo: "Se llama igual que la app, pero el nombre coincide con el fabricante de otra app instalada.", compartido: true)
            }
            return Coincidencia(certeza: .propia, motivo: "Se llama igual que la app.")
        }
        if esNombreAjeno { return nil }

        // 3. Grupo del equipo desarrollador.
        if let equipo, f.hasPrefix(equipo + ".") {
            if equipoCompartido {
                return Coincidencia(certeza: .revisar, motivo: "Es del mismo desarrollador. " + textoHermanas, compartido: true)
            }
            return Coincidencia(certeza: .propia, motivo: "Es del desarrollador de la app y no hay otras apps suyas instaladas.")
        }

        // 4. El nombre empieza igual que la app.
        if let v = variantes.first(where: { empiezaCon(f, $0) }) {
            let masLargoAjeno = variantesAjenas.contains { $0.count > v.count && ($0 == raiz || empiezaCon(f, $0)) }
            if masLargoAjeno { return nil }
            if prefijoFuerte, Patrones.esInformeDe(f, v) {
                return Coincidencia(certeza: .propia, motivo: "Informe de fallos de la app.")
            }
            return Coincidencia(certeza: .revisar, motivo: "Su nombre empieza con \"\(escrito(v))\", pero podría ser de otra cosa.")
        }

        // 5. Mismo fabricante.
        if let fabricante, raiz == fabricante.nombre || f == fabricante.nombre || f.hasPrefix(fabricante.prefijo) {
            return Coincidencia(certeza: .revisar, motivo: "Es del fabricante \"\(fabricante.nombre)\", no solo de esta app. " + textoHermanas, compartido: true)
        }
        return nil
    }
}
