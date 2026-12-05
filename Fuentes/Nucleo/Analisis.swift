import Foundation
import Security
import CoreServices
import SQLite3
import UniformTypeIdentifiers

// MARK: - La ficha de una app

/// De dónde viene una app, según su firma.
enum OrigenApp: String, Codable {
    /// Hecha y firmada por Apple.
    case apple
    /// Publicada en el Mac App Store.
    case appStore
    /// Fuera del App Store, firmada con un certificado que Apple le dio a su creador.
    case identificado
    /// Firmada solo en este Mac (o con un certificado que Apple no emitió): no identifica a nadie.
    case local
    case sinFirma
}

enum FuenteCreador: String, Codable {
    /// El nombre viene del certificado: Apple comprobó quién es.
    case firma
    /// El nombre es lo que la app dice de sí misma: nadie lo comprobó.
    case declarado
}

enum TipoApp: String, Codable { case ventana, sinDock, segundoPlano }

enum NivelConfianza: String, Codable { case confiable, atencion, alerta }

struct Veredicto: Equatable {
    let nivel: NivelConfianza
    let texto: String
}

struct CategoriaApp: Equatable {
    /// "Música"
    let etiqueta: String
    /// "una app de música"
    let frase: String
}

/// Datos que no salen de la app sino de lo que pasa ahora en el Mac.
struct ContextoFicha {
    var abierta: Bool?
    /// nil mientras la búsqueda de rastros no termina.
    var serviciosDeArranque: Int?
    var ayudanteConPrivilegios: Bool
    var version: String? = nil
    var identificador: String? = nil
    /// Ruta ya abreviada para mostrar.
    var ubicacion: String? = nil
}

struct FilaFicha: Hashable {
    let etiqueta: String
    let valor: String
}

struct GrupoFicha: Hashable {
    let titulo: String
    let filas: [FilaFicha]
}

/// Todo lo que se pudo averiguar de una app: quién la hizo, qué es, qué hace y su historia en este Mac.
struct Ficha: Codable, Hashable {
    // Quién la hizo
    var creador: String? = nil
    var fuenteCreador: FuenteCreador? = nil
    var pais: String? = nil
    /// Identificador del creador ante Apple (Team ID).
    var equipo: String? = nil
    var origen: OrigenApp = .sinFirma
    /// Apple revisó esta versión en busca de software malicioso (notarización).
    var revisadaPorApple = false
    var firmaDanada = false
    var firmadaEl: Date? = nil
    var copyright: String? = nil

    // Qué es
    var descripcion: String? = nil
    var categoria: String? = nil
    var queEs: String? = nil
    var tipo: TipoApp = .ventana
    var abre: [String] = []
    var enlaces: [String] = []
    var tecnologia: String? = nil
    var compilacion: String? = nil
    var procesadores: [String] = []
    var sistemaMinimo: String? = nil

    // Qué hace
    var aislada = false
    var actualizaSola = false
    var permisosDeclarados: [String] = []
    /// nil si no se pudo leer la base de privacidad de macOS.
    var permisosConcedidos: [String]? = nil

    // Historia en este Mac
    var instalada: Date? = nil
    var ultimoUso: Date? = nil
    var vecesAbierta: Int? = nil
    var descargadaCon: String? = nil
    var descargadaEl: Date? = nil

    /// Qué es y quién la hizo, en una frase.
    func frase(nombre: String) -> String {
        let que = queEs ?? "una app"
        let genero = que.hasPrefix("un ") ? "o" : "a"
        let quien: String
        if origen == .apple {
            quien = "de Apple"
        } else if let creador {
            if fuenteCreador == .firma {
                quien = "hech\(genero) por \(creador)" + (pais.map { " (\($0))" } ?? "")
            } else if origen == .appStore {
                quien = "de \(creador), publicad\(genero) en el Mac App Store"
            } else {
                quien = "que dice ser de \(creador)"
            }
        } else {
            quien = "de creador desconocido"
        }
        let texto = "\(nombre) es \(que) \(quien)"
        return texto.hasSuffix(".") ? texto : texto + "."
    }

    /// Cuánto se puede confiar en lo que la app dice de sí misma, y por qué.
    var veredicto: Veredicto {
        if firmaDanada {
            return Veredicto(nivel: .alerta, texto: "La firma no pasa la comprobación de macOS: la app pudo cambiar después de que su creador la firmó.")
        }
        switch origen {
        case .apple:
            return Veredicto(nivel: .confiable, texto: "Hecha y firmada por Apple.")
        case .appStore:
            return Veredicto(nivel: .confiable, texto: "Viene del Mac App Store: Apple la revisó antes de publicarla.")
        case .identificado:
            return revisadaPorApple
                ? Veredicto(nivel: .confiable, texto: "Creador identificado ante Apple, y Apple revisó esta versión en busca de software malicioso.")
                : Veredicto(nivel: .atencion, texto: "Creador identificado ante Apple, pero esta versión no pasó por la revisión de Apple.")
        case .local:
            return Veredicto(nivel: .atencion, texto: "Firmada solo en este Mac, sin creador identificado. Es lo normal en apps hechas a medida.")
        case .sinFirma:
            return Veredicto(nivel: .alerta, texto: "No tiene firma: no hay forma de comprobar quién la hizo.")
        }
    }

    /// La ficha completa en cuatro grupos, lista para mostrar en la ventana, en la terminal o en el registro.
    func grupos(_ contexto: ContextoFicha) -> [GrupoFicha] {
        var quien: [FilaFicha] = []
        if origen == .apple {
            quien.append(FilaFicha(etiqueta: "Creador", valor: "Apple"))
        } else if let creador {
            let nota = fuenteCreador == .firma ? "comprobado por su firma" : "lo declara la app, sin comprobar"
            quien.append(FilaFicha(etiqueta: "Creador", valor: "\(creador) (\(nota))"))
        } else {
            quien.append(FilaFicha(etiqueta: "Creador", valor: "Desconocido"))
        }
        if let pais { quien.append(FilaFicha(etiqueta: "País", valor: pais)) }
        if let equipo { quien.append(FilaFicha(etiqueta: "Id. ante Apple", valor: equipo)) }
        let origenes: [OrigenApp: String] = [
            .apple: "Apple", .appStore: "Mac App Store",
            .identificado: revisadaPorApple ? "Fuera del App Store, revisada por Apple" : "Fuera del App Store, sin revisión de Apple",
            .local: "Firmada solo en este Mac", .sinFirma: "Sin firma",
        ]
        quien.append(FilaFicha(etiqueta: "Origen", valor: firmaDanada ? "Firma dañada" : (origenes[origen] ?? "")))
        if let copyright { quien.append(FilaFicha(etiqueta: "Copyright", valor: copyright)) }

        var que: [FilaFicha] = []
        if let descripcion { que.append(FilaFicha(etiqueta: "Descripción", valor: descripcion)) }
        que.append(FilaFicha(etiqueta: "Categoría", valor: categoria ?? "No la declara"))
        if tipo == .sinDock { que.append(FilaFicha(etiqueta: "Tipo", valor: "Sin ícono en el Dock (barra de menús o segundo plano)")) }
        if tipo == .segundoPlano { que.append(FilaFicha(etiqueta: "Tipo", valor: "Solo trabaja en segundo plano")) }
        if let tecnologia { que.append(FilaFicha(etiqueta: "Hecha con", valor: tecnologia)) }
        if !abre.isEmpty { que.append(FilaFicha(etiqueta: "Abre", valor: Ficha.lista(abre, tope: 6))) }
        if !enlaces.isEmpty { que.append(FilaFicha(etiqueta: "Enlaces", valor: Ficha.lista(enlaces.map { $0 + ":" }, tope: 4))) }
        if !procesadores.isEmpty {
            let valor = procesadores == ["Intel"] ? "Solo Intel (en este Mac corre con Rosetta)" : procesadores.joined(separator: " e ")
            que.append(FilaFicha(etiqueta: "Procesador", valor: valor))
        }
        if let version = contexto.version {
            que.append(FilaFicha(etiqueta: "Versión", valor: version + (firmadaEl.map { ", firmada el \(Formato.dia($0))" } ?? "")))
        } else if let firmadaEl {
            que.append(FilaFicha(etiqueta: "Firmada el", valor: Formato.dia(firmadaEl)))
        }
        if let identificador = contexto.identificador { que.append(FilaFicha(etiqueta: "Identificador", valor: identificador)) }
        if let ubicacion = contexto.ubicacion { que.append(FilaFicha(etiqueta: "Ubicación", valor: ubicacion)) }

        var hace: [FilaFicha] = []
        if let abierta = contexto.abierta { hace.append(FilaFicha(etiqueta: "Ahora", valor: abierta ? "Abierta" : "Cerrada")) }
        if let n = contexto.serviciosDeArranque {
            let valor = n == 0 ? "No encontré servicios de arranque" : (n == 1 ? "1 servicio que arranca solo" : "\(n) servicios que arrancan solos")
            hace.append(FilaFicha(etiqueta: "Arranque", valor: valor))
        }
        if contexto.ayudanteConPrivilegios {
            hace.append(FilaFicha(etiqueta: "Privilegios", valor: "Instala un ayudante con permisos de administrador"))
        }
        hace.append(FilaFicha(etiqueta: "Puede pedir", valor: permisosDeclarados.isEmpty ? "No declara permisos especiales" : permisosDeclarados.joined(separator: ", ")))
        if let concedidos = permisosConcedidos {
            hace.append(FilaFicha(etiqueta: "Ya tiene", valor: concedidos.isEmpty ? "Ningún permiso concedido" : concedidos.joined(separator: ", ")))
        } else {
            hace.append(FilaFicha(etiqueta: "Ya tiene", valor: "No se pudo leer (hace falta Acceso total al disco)"))
        }
        if aislada { hace.append(FilaFicha(etiqueta: "Aislamiento", valor: "Trabaja aislada del resto del Mac (sandbox)")) }
        if actualizaSola { hace.append(FilaFicha(etiqueta: "Actualizaciones", valor: "Busca actualizaciones por su cuenta")) }

        var historia: [FilaFicha] = []
        if let instalada { historia.append(FilaFicha(etiqueta: "Instalada", valor: Formato.dia(instalada))) }
        if let ultimoUso {
            historia.append(FilaFicha(etiqueta: "Último uso", valor: "\(Formato.dia(ultimoUso)) (\(Formato.hace(ultimoUso)))"))
        } else {
            historia.append(FilaFicha(etiqueta: "Último uso", valor: "Sin registro"))
        }
        if let vecesAbierta { historia.append(FilaFicha(etiqueta: "Veces abierta", valor: "\(vecesAbierta)")) }
        if let descargadaCon {
            historia.append(FilaFicha(etiqueta: "Descarga", valor: "Con \(descargadaCon)" + (descargadaEl.map { ", el \(Formato.dia($0))" } ?? "")))
        }

        return [
            GrupoFicha(titulo: "Quién la hizo", filas: quien),
            GrupoFicha(titulo: "Qué es", filas: que),
            GrupoFicha(titulo: "Qué hace en tu Mac", filas: hace),
            GrupoFicha(titulo: "Historia", filas: historia),
        ]
    }

    private static func lista(_ items: [String], tope: Int) -> String {
        guard items.count > tope else { return items.joined(separator: ", ") }
        return items.prefix(tope).joined(separator: ", ") + " y \(items.count - tope) más"
    }
}

// MARK: - Lo que dice la firma

struct Firma {
    var firmada = false
    /// Firma hecha en el propio Mac, sin certificado.
    var local = false
    /// Nombre del certificado con que se firmó.
    var hoja: String? = nil
    var organizacion: String? = nil
    /// Código de país del titular del certificado.
    var pais: String? = nil
    var equipo: String? = nil
    var fecha: Date? = nil
    /// Software del propio Apple.
    var deApple = false
    /// El certificado lo emitió Apple (a sí misma o a un desarrollador).
    var emitidaPorApple = false
    var revisada = false
    var valida = true
    var aislada = false
}

// MARK: - Análisis

/// Averigua todo lo que se puede saber de una app sin abrirla: lee su firma, lo que declara
/// y lo que macOS tiene anotado sobre ella. No modifica nada.
struct Analisis {
    let entorno: Entorno

    func analizar(_ app: IdentidadApp) -> Ficha {
        var ficha = Ficha()
        let info = (NSDictionary(contentsOfFile: app.ruta + "/Contents/Info.plist") as? [String: Any]) ?? [:]

        // Quién la hizo
        let firma = Analisis.leerFirma(app.ruta)
        ficha.origen = Analisis.origen(firma, reciboAppStore: Disco.existe(app.ruta + "/Contents/_MASReceipt/receipt"))
        ficha.firmaDanada = firma.firmada && !firma.valida
        // En una firma local el equipo es texto libre: solo se muestra si la firma la emitió Apple.
        ficha.equipo = (ficha.origen == .identificado || ficha.origen == .appStore) ? firma.equipo : nil
        ficha.firmadaEl = firma.fecha
        ficha.revisadaPorApple = firma.revisada
        ficha.aislada = firma.aislada

        let declarado = ((info["NSHumanReadableCopyright"] as? String) ?? (info["CFBundleGetInfoString"] as? String) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if Analisis.tieneMarcaDeCopyright(declarado) {
            ficha.copyright = declarado
        } else if !declarado.isEmpty {
            ficha.descripcion = declarado
        }

        switch ficha.origen {
        case .apple:
            ficha.creador = "Apple"
            ficha.fuenteCreador = .firma
        case .identificado:
            if let nombre = firma.organizacion ?? firma.hoja.flatMap(Analisis.creador(deCertificado:)) {
                ficha.creador = nombre
                ficha.fuenteCreador = .firma
                ficha.pais = firma.pais.flatMap { Locale(identifier: "es").localizedString(forRegionCode: $0) }
            }
        case .appStore where app.esDeApple:
            ficha.creador = "Apple"
            ficha.fuenteCreador = .firma
        default:
            break
        }
        if ficha.creador == nil,
           let nombre = Analisis.titular(deCopyright: declarado) ?? Fabricante.de(bundleID: app.bundleID)?.nombre {
            ficha.creador = nombre
            ficha.fuenteCreador = .declarado
        }

        // Qué es
        if Analisis.activo(info["LSBackgroundOnly"]) {
            ficha.tipo = .segundoPlano
        } else if Analisis.activo(info["LSUIElement"]) {
            ficha.tipo = .sinDock
        }
        ficha.abre = Analisis.abre(info)
        ficha.enlaces = Analisis.enlaces(info)
        if let categoria = Analisis.categoria(info["LSApplicationCategoryType"] as? String, enlaces: ficha.enlaces) {
            ficha.categoria = categoria.etiqueta
            ficha.queEs = categoria.frase
        }
        let piezas = Disco.hijos(app.ruta + "/Contents/Frameworks")
        ficha.tecnologia = Analisis.tecnologia(piezas: piezas, info: info, ruta: app.ruta)
        ficha.compilacion = info["CFBundleVersion"] as? String
        ficha.sistemaMinimo = info["LSMinimumSystemVersion"] as? String
        ficha.procesadores = Analisis.procesadores((Bundle(path: app.ruta)?.executableArchitectures ?? []).map(\.intValue))

        // Qué hace
        ficha.permisosDeclarados = Analisis.permisos(declaradosEn: info)
        ficha.actualizaSola = info["SUFeedURL"] != nil || info["SUPublicEDKey"] != nil
            || piezas.contains("Sparkle.framework") || piezas.contains("Squirrel.framework")
        var clientes = [app.ruta]
        if let id = app.bundleID { clientes.append(id) }
        ficha.permisosConcedidos = Analisis.permisosConcedidos(
            bases: [entorno.lib("Application Support/com.apple.TCC/TCC.db"),
                    entorno.sis("/Library/Application Support/com.apple.TCC/TCC.db")],
            clientes: clientes)

        // Historia
        if let item = MDItemCreate(nil, app.ruta as CFString) {
            ficha.instalada = MDItemCopyAttribute(item, kMDItemDateAdded) as? Date
            ficha.ultimoUso = MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date
            ficha.vecesAbierta = (MDItemCopyAttribute(item, "kMDItemUseCount" as CFString) as? NSNumber)?.intValue
        }
        if ficha.instalada == nil {
            ficha.instalada = (try? FileManager.default.attributesOfItem(atPath: app.ruta))?[.creationDate] as? Date
        }
        if let marca = Analisis.atributo("com.apple.quarantine", de: app.ruta) {
            let descarga = Analisis.descarga(marca)
            ficha.descargadaCon = descarga.con
            ficha.descargadaEl = descarga.fecha
        }
        return ficha
    }

    // MARK: Firma

    static func leerFirma(_ ruta: String) -> Firma {
        var f = Firma()
        var codigo: SecStaticCode?
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: ruta) as CFURL, [], &codigo) == errSecSuccess,
              let codigo else { return f }
        var datos: CFDictionary?
        let pedido = SecCSFlags(rawValue: kSecCSSigningInformation | kSecCSRequirementInformation)
        guard SecCodeCopySigningInformation(codigo, pedido, &datos) == errSecSuccess,
              let dic = datos as? [String: Any], dic[kSecCodeInfoIdentifier as String] != nil else { return f }

        f.firmada = true
        let marcas = (dic[kSecCodeInfoFlags as String] as? NSNumber)?.uint32Value ?? 0
        f.local = marcas & SecCodeSignatureFlags.adhoc.rawValue != 0
        f.equipo = (dic[kSecCodeInfoTeamIdentifier as String] as? String).flatMap { $0.isEmpty ? nil : $0 }
        f.fecha = dic[kSecCodeInfoTimestamp as String] as? Date
        if let certificados = dic[kSecCodeInfoCertificates as String] as? [SecCertificate], let hoja = certificados.first {
            var nombre: CFString?
            SecCertificateCopyCommonName(hoja, &nombre)
            f.hoja = nombre as String?
            if let valores = SecCertificateCopyValues(hoja, [kSecOIDX509V1SubjectName] as CFArray, nil) as? [String: Any],
               let sujeto = valores[kSecOIDX509V1SubjectName as String] as? [String: Any],
               let partes = sujeto[kSecPropertyKeyValue as String] as? [[String: Any]] {
                for parte in partes {
                    guard let valor = parte[kSecPropertyKeyValue as String] as? String, !valor.isEmpty else { continue }
                    switch parte[kSecPropertyKeyLabel as String] as? String {
                    case "2.5.4.10": f.organizacion = valor
                    case "2.5.4.6": f.pais = valor
                    default: break
                    }
                }
            }
        }
        if let permisos = dic[kSecCodeInfoEntitlementsDict as String] as? [String: Any] {
            f.aislada = (permisos["com.apple.security.app-sandbox"] as? Bool) ?? false
        }

        // Comprobación rápida: no repasa cada recurso del paquete, que en apps grandes tarda minutos.
        let rapido = SecCSFlags(rawValue: kSecCSDoNotValidateResources)
        f.valida = SecStaticCodeCheckValidity(codigo, rapido, nil) == errSecSuccess
        func cumple(_ requisito: String) -> Bool {
            var req: SecRequirement?
            guard SecRequirementCreateWithString(requisito as CFString, [], &req) == errSecSuccess, let req else { return false }
            return SecStaticCodeCheckValidity(codigo, rapido, req) == errSecSuccess
        }
        f.deApple = cumple("anchor apple")
        f.emitidaPorApple = f.deApple || cumple("anchor apple generic")
        if f.emitidaPorApple && !f.deApple { f.revisada = cumple("notarized") }
        return f
    }

    static func origen(_ f: Firma, reciboAppStore: Bool) -> OrigenApp {
        guard f.firmada else { return .sinFirma }
        if f.local || !f.emitidaPorApple { return .local }
        if f.deApple { return .apple }
        if reciboAppStore || (f.hoja ?? "").hasPrefix("Apple Mac OS Application Signing") { return .appStore }
        return .identificado
    }

    /// "Developer ID Application: Spotify (2FNC3A47ZF)" -> "Spotify"
    static func creador(deCertificado nombre: String) -> String? {
        guard let dosPuntos = nombre.range(of: ": ") else { return nil }
        var resto = String(nombre[dosPuntos.upperBound...])
        if resto.hasSuffix(")"), let abre = resto.range(of: " (", options: .backwards) {
            resto = String(resto[..<abre.lowerBound])
        }
        resto = resto.trimmingCharacters(in: .whitespaces)
        return resto.isEmpty ? nil : resto
    }

    // MARK: Lo que la app declara

    static func tieneMarcaDeCopyright(_ texto: String) -> Bool {
        let t = texto.lowercased()
        if t.contains("©") || t.contains("(c)") || t.contains("copyright") { return true }
        // "2025 Anthropic PBC": un año al principio y un nombre corto detrás.
        return t.count <= 60 && t.range(of: "^\\s*(19|20)\\d{2}\\b", options: .regularExpression) != nil
    }

    private static let siglasConPunto: Set<String> = ["inc", "ltd", "co", "corp", "ltda", "pty", "cía", "cia", "s.a", "s.l", "b.v", "s.r.l", "s.p.a"]

    /// "Copyright © 2010-2024 Acme Inc. All rights reserved." -> "Acme Inc."
    static func titular(deCopyright texto: String) -> String? {
        guard tieneMarcaDeCopyright(texto) else { return nil }
        var t = texto
        for patron in ["(?i)all rights reserved\\.?", "(?i)todos los derechos reservados\\.?", "(?i)copyright", "©", "(?i)\\(c\\)",
                       "\\b(19|20)\\d{2}(\\s*[-–]\\s*(19|20)?\\d{2})?\\b", "(?i)^\\s*by\\s+"] {
            t = t.replacingOccurrences(of: patron, with: " ", options: .regularExpression)
        }
        t = t.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        t = t.trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-–"))
        if t.hasSuffix(".") {
            let ultima = t.dropLast().split(separator: " ").last.map { $0.lowercased() } ?? ""
            if !siglasConPunto.contains(ultima) { t = String(t.dropLast()).trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-–")) }
        }
        guard t.count <= 60, t.rangeOfCharacter(from: .letters) != nil else { return nil }
        return t
    }

    private static let categorias: [String: CategoriaApp] = [
        "business": CategoriaApp(etiqueta: "Negocios", frase: "una app de negocios"),
        "developer-tools": CategoriaApp(etiqueta: "Herramientas para desarrolladores", frase: "una herramienta para desarrolladores"),
        "education": CategoriaApp(etiqueta: "Educación", frase: "una app de educación"),
        "entertainment": CategoriaApp(etiqueta: "Entretenimiento", frase: "una app de entretenimiento"),
        "finance": CategoriaApp(etiqueta: "Finanzas", frase: "una app de finanzas"),
        "games": CategoriaApp(etiqueta: "Juegos", frase: "un juego"),
        "graphics-design": CategoriaApp(etiqueta: "Diseño gráfico", frase: "una app de diseño gráfico"),
        "healthcare-fitness": CategoriaApp(etiqueta: "Salud y ejercicio", frase: "una app de salud y ejercicio"),
        "lifestyle": CategoriaApp(etiqueta: "Estilo de vida", frase: "una app de estilo de vida"),
        "medical": CategoriaApp(etiqueta: "Medicina", frase: "una app de medicina"),
        "music": CategoriaApp(etiqueta: "Música", frase: "una app de música"),
        "news": CategoriaApp(etiqueta: "Noticias", frase: "una app de noticias"),
        "photography": CategoriaApp(etiqueta: "Fotografía", frase: "una app de fotografía"),
        "productivity": CategoriaApp(etiqueta: "Productividad", frase: "una app de productividad"),
        "reference": CategoriaApp(etiqueta: "Consulta", frase: "una app de consulta"),
        "social-networking": CategoriaApp(etiqueta: "Redes sociales y mensajería", frase: "una app de redes sociales y mensajería"),
        "sports": CategoriaApp(etiqueta: "Deportes", frase: "una app de deportes"),
        "travel": CategoriaApp(etiqueta: "Viajes", frase: "una app de viajes"),
        "utilities": CategoriaApp(etiqueta: "Utilidades", frase: "una utilidad"),
        "video": CategoriaApp(etiqueta: "Video", frase: "una app de video"),
        "weather": CategoriaApp(etiqueta: "Clima", frase: "una app del clima"),
        "navigation": CategoriaApp(etiqueta: "Mapas y navegación", frase: "una app de mapas y navegación"),
        "books": CategoriaApp(etiqueta: "Libros", frase: "una app de libros"),
        "food-drink": CategoriaApp(etiqueta: "Comida y bebida", frase: "una app de comida y bebida"),
        "shopping": CategoriaApp(etiqueta: "Compras", frase: "una app de compras"),
        "magazines-newspapers": CategoriaApp(etiqueta: "Revistas y diarios", frase: "una app de revistas y diarios"),
    ]

    /// "public.app-category.music" -> Música. Si la app no declara categoría pero responde a los enlaces
    /// de la web, es un navegador.
    static func categoria(_ tipo: String?, enlaces: [String] = []) -> CategoriaApp? {
        if let tipo, tipo.hasPrefix("public.app-category.") {
            let clave = String(tipo.dropFirst("public.app-category.".count))
            if let declarada = clave.hasSuffix("-games") ? categorias["games"] : categorias[clave] { return declarada }
        }
        if enlaces.contains("http"), enlaces.contains("https") {
            return CategoriaApp(etiqueta: "Navegador web (deducido: abre los enlaces de la web)", frase: "un navegador web")
        }
        return nil
    }

    static func activo(_ valor: Any?) -> Bool {
        if let b = valor as? Bool { return b }
        if let n = valor as? NSNumber { return n.intValue != 0 }
        if let s = valor as? String { return ["1", "yes", "true"].contains(s.lowercased()) }
        return false
    }

    /// Extensiones de los archivos que la app dice saber abrir.
    static func abre(_ info: [String: Any]) -> [String] {
        var extensiones: [String] = []
        var nombres: [String] = []
        for tipo in (info["CFBundleDocumentTypes"] as? [[String: Any]]) ?? [] {
            var propias = (tipo["CFBundleTypeExtensions"] as? [String]) ?? []
            if propias.isEmpty {
                propias = ((tipo["LSItemContentTypes"] as? [String]) ?? []).compactMap { UTType($0)?.preferredFilenameExtension }
            }
            for e in propias where e != "*" && !e.isEmpty && !extensiones.contains(e.uppercased()) {
                extensiones.append(e.uppercased())
            }
            if let nombre = tipo["CFBundleTypeName"] as? String, !nombre.isEmpty, !nombres.contains(nombre) { nombres.append(nombre) }
        }
        return extensiones.isEmpty ? nombres : extensiones
    }

    /// Tipos de enlace a los que la app responde ("spotify" para spotify:…).
    static func enlaces(_ info: [String: Any]) -> [String] {
        var esquemas: [String] = []
        for tipo in (info["CFBundleURLTypes"] as? [[String: Any]]) ?? [] {
            for e in (tipo["CFBundleURLSchemes"] as? [String]) ?? [] where !e.isEmpty && !esquemas.contains(e) {
                esquemas.append(e)
            }
        }
        return esquemas
    }

    /// Con qué está construida, cuando se nota en el paquete.
    static func tecnologia(piezas: [String], info: [String: Any], ruta: String) -> String? {
        let tabla: [(String, String)] = [
            ("Electron Framework.framework", "Electron (una página web empaquetada como app)"),
            ("Chromium Embedded Framework.framework", "Chromium integrado (muestra contenido web)"),
            ("nwjs Framework.framework", "NW.js (una página web empaquetada como app)"),
            ("FlutterMacOS.framework", "Flutter"),
            ("QtCore.framework", "Qt"),
            ("Python.framework", "Python"),
            ("Xamarin.Mac.framework", "Xamarin (.NET)"),
            ("UnityPlayer.dylib", "Unity (motor de juegos)"),
        ]
        for (pieza, nombre) in tabla where piezas.contains(pieza) { return nombre }
        if info["JavaAppLauncher"] != nil || info["JVMOptions"] != nil || Disco.existe(ruta + "/Contents/runtime")
            || Disco.hijos(ruta + "/Contents/PlugIns").contains(where: { $0.hasSuffix(".jre") || $0.hasSuffix(".jdk") }) {
            return "Java"
        }
        if Disco.esCarpeta(ruta + "/Wrapper") || info["UIDeviceFamily"] != nil && info["LSRequiresIPhoneOS"] != nil {
            return "App de iPhone o iPad adaptada al Mac"
        }
        return nil
    }

    static func procesadores(_ arquitecturas: [Int]) -> [String] {
        var nombres: [String] = []
        if arquitecturas.contains(0x0100_000C) { nombres.append("Apple Silicon") }
        if arquitecturas.contains(0x0100_0007) || arquitecturas.contains(7) { nombres.append("Intel") }
        return nombres
    }

    // MARK: Permisos

    /// Orden en que se muestran los permisos: primero los que más alcance dan.
    private static let ordenDePermisos = [
        "Acceso total al disco", "Controlar el Mac (Accesibilidad)", "Grabar la pantalla", "Leer el teclado",
        "Enviar teclas y clics", "Vigilar el sistema", "Modificar otras apps", "Datos de otras apps",
        "Administración del sistema", "Controlar otras apps", "Extensiones del sistema", "Herramientas de desarrollo",
        "Escritorio remoto", "Cámara", "Micrófono", "Audio del sistema", "Ubicación", "Contactos", "Calendario",
        "Recordatorios", "Fotos", "Escritorio", "Documentos", "Descargas", "Discos externos", "Discos de red", "iCloud",
        "Biblioteca de música", "Bluetooth", "Red local", "Dictado", "Siri", "Casa", "Movimiento", "Modos de concentración",
    ]

    private static let permisosPorClave: [String: String] = [
        "NSCameraUsageDescription": "Cámara", "NSMicrophoneUsageDescription": "Micrófono",
        "NSAudioCaptureUsageDescription": "Audio del sistema",
        "NSLocationUsageDescription": "Ubicación", "NSLocationWhenInUseUsageDescription": "Ubicación",
        "NSLocationAlwaysUsageDescription": "Ubicación", "NSLocationAlwaysAndWhenInUseUsageDescription": "Ubicación",
        "NSContactsUsageDescription": "Contactos",
        "NSCalendarsUsageDescription": "Calendario", "NSCalendarsFullAccessUsageDescription": "Calendario",
        "NSCalendarsWriteOnlyAccessUsageDescription": "Calendario",
        "NSRemindersUsageDescription": "Recordatorios", "NSRemindersFullAccessUsageDescription": "Recordatorios",
        "NSPhotoLibraryUsageDescription": "Fotos", "NSPhotoLibraryAddUsageDescription": "Fotos",
        "NSAppleEventsUsageDescription": "Controlar otras apps",
        "NSSystemAdministrationUsageDescription": "Administración del sistema",
        "NSSystemExtensionUsageDescription": "Extensiones del sistema",
        "NSDesktopFolderUsageDescription": "Escritorio", "NSDocumentsFolderUsageDescription": "Documentos",
        "NSDownloadsFolderUsageDescription": "Descargas", "NSRemovableVolumesUsageDescription": "Discos externos",
        "NSNetworkVolumesUsageDescription": "Discos de red",
        "NSAppleMusicUsageDescription": "Biblioteca de música",
        "NSBluetoothAlwaysUsageDescription": "Bluetooth", "NSBluetoothPeripheralUsageDescription": "Bluetooth",
        "NSLocalNetworkUsageDescription": "Red local", "NSSpeechRecognitionUsageDescription": "Dictado",
        "NSSiriUsageDescription": "Siri", "NSHomeKitUsageDescription": "Casa", "NSMotionUsageDescription": "Movimiento",
        "NSFocusStatusUsageDescription": "Modos de concentración",
        "NSInputMonitoringUsageDescription": "Leer el teclado", "NSScreenCaptureUsageDescription": "Grabar la pantalla",
    ]

    private static let permisosPorServicio: [String: String] = [
        "kTCCServiceSystemPolicyAllFiles": "Acceso total al disco", "kTCCServiceAccessibility": "Controlar el Mac (Accesibilidad)",
        "kTCCServiceScreenCapture": "Grabar la pantalla", "kTCCServiceListenEvent": "Leer el teclado",
        "kTCCServicePostEvent": "Enviar teclas y clics", "kTCCServiceEndpointSecurityClient": "Vigilar el sistema",
        "kTCCServiceSystemPolicyAppBundles": "Modificar otras apps", "kTCCServiceSystemPolicyAppData": "Datos de otras apps",
        "kTCCServiceSystemPolicySysAdminFiles": "Administración del sistema", "kTCCServiceAppleEvents": "Controlar otras apps",
        "kTCCServiceDeveloperTool": "Herramientas de desarrollo", "kTCCServiceRemoteDesktop": "Escritorio remoto",
        "kTCCServiceCamera": "Cámara", "kTCCServiceMicrophone": "Micrófono", "kTCCServiceAudioCapture": "Audio del sistema",
        "kTCCServiceAddressBook": "Contactos", "kTCCServiceCalendar": "Calendario", "kTCCServiceReminders": "Recordatorios",
        "kTCCServicePhotos": "Fotos", "kTCCServicePhotosAdd": "Fotos",
        "kTCCServiceSystemPolicyDesktopFolder": "Escritorio", "kTCCServiceSystemPolicyDocumentsFolder": "Documentos",
        "kTCCServiceSystemPolicyDownloadsFolder": "Descargas", "kTCCServiceSystemPolicyRemovableVolumes": "Discos externos",
        "kTCCServiceSystemPolicyNetworkVolumes": "Discos de red", "kTCCServiceUbiquity": "iCloud",
        "kTCCServiceMediaLibrary": "Biblioteca de música", "kTCCServiceBluetoothAlways": "Bluetooth",
        "kTCCServiceSpeechRecognition": "Dictado", "kTCCServiceSiri": "Siri", "kTCCServiceWillow": "Casa",
        "kTCCServiceMotion": "Movimiento", "kTCCServiceFocusStatus": "Modos de concentración",
    ]

    private static func ordenar(_ permisos: Set<String>) -> [String] {
        permisos.sorted { (ordenDePermisos.firstIndex(of: $0) ?? 999, $0) < (ordenDePermisos.firstIndex(of: $1) ?? 999, $1) }
    }

    /// Permisos que la app declara que puede llegar a pedir (no significa que los tenga).
    static func permisos(declaradosEn info: [String: Any]) -> [String] {
        ordenar(Set(info.keys.compactMap { permisosPorClave[$0] }))
    }

    /// Permisos que el usuario ya le concedió, según las bases de privacidad de macOS.
    /// nil si ninguna base se pudo leer (macOS solo las muestra con "Acceso total al disco").
    static func permisosConcedidos(bases: [String], clientes: [String]) -> [String]? {
        var seLeyoAlguna = false
        var concedidos: Set<String> = []
        for base in bases where Disco.existe(base) {
            var db: OpaquePointer?
            guard sqlite3_open_v2(base, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { sqlite3_close(db); continue }
            defer { sqlite3_close(db) }
            var consulta: OpaquePointer?
            guard sqlite3_prepare_v2(db, "SELECT service, client FROM access WHERE auth_value >= 2", -1, &consulta, nil) == SQLITE_OK else { continue }
            defer { sqlite3_finalize(consulta) }
            var estado = sqlite3_step(consulta)
            if estado == SQLITE_ROW || estado == SQLITE_DONE { seLeyoAlguna = true }
            while estado == SQLITE_ROW {
                if let servicio = sqlite3_column_text(consulta, 0), let cliente = sqlite3_column_text(consulta, 1),
                   clientes.contains(String(cString: cliente)), let nombre = permisosPorServicio[String(cString: servicio)] {
                    concedidos.insert(nombre)
                }
                estado = sqlite3_step(consulta)
            }
        }
        return seLeyoAlguna ? ordenar(concedidos) : nil
    }

    // MARK: Descarga

    static func atributo(_ nombre: String, de ruta: String) -> String? {
        let largo = getxattr(ruta, nombre, nil, 0, 0, XATTR_NOFOLLOW)
        guard largo > 0 else { return nil }
        var bytes = [UInt8](repeating: 0, count: largo)
        guard getxattr(ruta, nombre, &bytes, largo, 0, XATTR_NOFOLLOW) == largo else { return nil }
        return String(bytes: bytes, encoding: .utf8)
    }

    /// Marca que macOS le pone a lo descargado: "03c1;6afb6542;Chrome;IDENTIFICADOR".
    static func descarga(_ marca: String) -> (con: String?, fecha: Date?) {
        let partes = marca.split(separator: ";", omittingEmptySubsequences: false).map(String.init)
        guard partes.count >= 3 else { return (nil, nil) }
        let fecha = UInt64(partes[1], radix: 16).flatMap { $0 > 0 ? Date(timeIntervalSince1970: TimeInterval($0)) : nil }
        let con = partes[2].trimmingCharacters(in: .whitespaces)
        return (con.isEmpty ? nil : con, fecha)
    }
}
