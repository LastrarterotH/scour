import Foundation

// MARK: - Marca

/// El nombre de la app, en un solo lugar.
enum Marca {
    static let nombre = "Scour"
    static let identificador = "local.scour"
    static let nombresAnteriores = ["The Eliminator"]
    static let prefijoInterno = "scour"
    /// "/Users/Shared/.scour-": la carpeta de entrega empieza así (sin raíz).
    static var prefijoEntrega: String { "/Users/Shared/." + prefijoInterno + "-" }
}

// MARK: - Entorno

/// Describe el Mac sobre el que se trabaja. En uso real apunta al disco de verdad;
/// en las pruebas apunta a un árbol de carpetas falso para no tocar nada del usuario.
struct Entorno {
    var home: String
    /// Prefijo de las rutas de sistema. Vacío en el Mac real.
    var raiz: String
    var usuario: String
    var uid: UInt32
    var gid: UInt32
    var esReal: Bool
    /// Carpetas temporales y de caché por usuario (/private/var/folders/…/C y /T).
    var carpetasVolatiles: [String]
    /// Solo para las pruebas: qué desarrollador "firmó" cada archivo del Mac de mentira, donde nada está firmado de verdad.
    var firmasDePrueba: [String: String] = [:]

    func sis(_ ruta: String) -> String { raiz + ruta }
    func lib(_ ruta: String) -> String { home + "/Library/" + ruta }

    /// Ruta corta para mostrar: reemplaza la carpeta personal por ~.
    func abreviar(_ ruta: String) -> String {
        if ruta == home { return "~" }
        if ruta.hasPrefix(home + "/") { return "~" + ruta.dropFirst(home.count) }
        if !raiz.isEmpty, ruta.hasPrefix(raiz + "/") { return String(ruta.dropFirst(raiz.count)) }
        return ruta
    }

    /// Como `abreviar`, pero además nombra las carpetas temporales de macOS, que tienen rutas ilegibles.
    func legible(_ ruta: String) -> String {
        for v in carpetasVolatiles where ruta.hasPrefix(v + "/") {
            let nombre = v.hasSuffix("/T") ? "Temporales de macOS" : "Cachés temporales de macOS"
            return nombre + ruta.dropFirst(v.count)
        }
        return abreviar(ruta)
    }

    static let real: Entorno = {
        var volatiles: [String] = []
        for clave in [_CS_DARWIN_USER_CACHE_DIR, _CS_DARWIN_USER_TEMP_DIR] {
            var buf = [CChar](repeating: 0, count: 1024)
            if confstr(clave, &buf, buf.count) > 0 {
                var s = String(cString: buf)
                while s.count > 1, s.hasSuffix("/") { s.removeLast() }
                if s.hasPrefix("/var/") { s = "/private" + s }
                if !s.isEmpty { volatiles.append(s) }
            }
        }
        return Entorno(home: NSHomeDirectory(), raiz: "", usuario: NSUserName(),
                       uid: getuid(), gid: getgid(), esReal: true, carpetasVolatiles: volatiles)
    }()

    static func dePrueba(base: String) -> Entorno {
        Entorno(home: base + "/home", raiz: base + "/raiz", usuario: NSUserName(),
                uid: getuid(), gid: getgid(), esReal: false,
                carpetasVolatiles: [base + "/raiz/private/var/folders/ab/cd/C"])
    }
}

// MARK: - Identidad de una app

struct IdentidadApp: Codable, Hashable {
    var ruta: String
    /// Nombre del archivo sin ".app".
    var nombre: String
    var bundleID: String?
    /// Todos los nombres con que la app se presenta (archivo, CFBundleName, ejecutable…).
    var nombres: [String]
    var version: String?
    var teamID: String?
    /// Identificadores de ayudantes que viven dentro del paquete.
    var idsAnidados: [String]
    /// Ayudantes con privilegios declarados por la app (SMPrivilegedExecutables).
    var ayudantes: [String]

    init(ruta: String, nombre: String, bundleID: String? = nil, nombres: [String]? = nil,
         version: String? = nil, teamID: String? = nil, idsAnidados: [String] = [], ayudantes: [String] = []) {
        self.ruta = ruta
        self.nombre = nombre
        self.bundleID = bundleID
        self.nombres = nombres ?? [nombre]
        self.version = version
        self.teamID = teamID
        self.idsAnidados = idsAnidados
        self.ayudantes = ayudantes
    }

    /// Las apps de Apple no se desinstalan con esta herramienta.
    var esDeApple: Bool {
        let id = (bundleID ?? "").lowercased()
        return id == "com.apple" || id.hasPrefix("com.apple.")
    }
}

struct Fabricante: Equatable {
    /// Prefijo de identificador, en minúsculas y con punto final: "com.adobe."
    let prefijo: String
    /// Nombre corto en minúsculas: "adobe"
    let nombre: String
}

// MARK: - Rastros

enum Certeza: String, Codable {
    /// Es de la app sin duda razonable: se marca sola.
    case propia
    /// Puede ser compartido o ajeno: queda sin marcar hasta que el usuario lo revise.
    case revisar
}

struct Coincidencia: Equatable {
    let certeza: Certeza
    let motivo: String
    /// Lo usan (o pueden usar) otras apps del mismo fabricante.
    var compartido = false
}

enum Categoria: String, Codable, CaseIterable {
    case aplicacion, datos, preferencias, caches, registros, arranque, sistema, dock, llavero

    var titulo: String {
        switch self {
        case .aplicacion: return "Aplicación"
        case .datos: return "Datos y soporte"
        case .preferencias: return "Preferencias y estado"
        case .caches: return "Cachés y temporales"
        case .registros: return "Registros e informes de fallos"
        case .arranque: return "Arranque automático"
        case .sistema: return "Piezas del sistema"
        case .dock: return "Dock"
        case .llavero: return "Llavero"
        }
    }
}

enum ClaseRastro: String, Codable { case archivo, dock, llavero }

struct Rastro: Codable, Hashable, Identifiable {
    var clase: ClaseRastro = .archivo
    /// Archivo: ruta completa. Dock: ruta de la app. Llavero: nombre del servicio.
    var ruta: String
    /// Solo para el llavero.
    var cuenta: String? = nil
    var categoria: Categoria
    var certeza: Certeza
    var motivo: String
    var bytes: Int64 = 0
    var requiereAdmin: Bool = false
    /// Etiqueta de launchd si el archivo es un servicio de arranque.
    var etiquetaLaunchd: String? = nil
    var servicioDelSistema: Bool = false
    /// Carpeta general del fabricante (puede contener cosas de otras apps).
    var carpetaFabricante: Bool = false

    /// Lo usan (o pueden usar) otras apps del mismo fabricante.
    var compartido: Bool = false

    var id: String { clase.rawValue + ":" + ruta + ":" + (cuenta ?? "") }

    /// Quita de la lista lo que ya va dentro de otra carpeta de la misma lista.
    static func raices(de lista: [Rastro]) -> [Rastro] {
        let archivos = lista.filter { $0.clase == .archivo }.sorted { $0.ruta.count < $1.ruta.count }
        var raices: [Rastro] = []
        for r in archivos where !raices.contains(where: { r.ruta.hasPrefix($0.ruta + "/") }) {
            raices.append(r)
        }
        return raices + lista.filter { $0.clase != .archivo }
    }

    /// Tamaño total sin contar dos veces lo anidado.
    static func bytesTotales(de lista: [Rastro]) -> Int64 {
        raices(de: lista).reduce(0) { $0 + $1.bytes }
    }
}

// MARK: - Desinstalación

enum Modo: String, Codable {
    case papelera, definitivo
    var titulo: String { self == .papelera ? "A la Papelera" : "Borrado definitivo" }
}

struct Accion: Codable, Hashable, Identifiable {
    var id = UUID()
    var hora = Date()
    /// cerrar, servicio, borrar, papelera, dock, llavero, limpieza, omitido, verificar, aviso
    var tipo: String
    var objetivo: String
    var detalle: String = ""
    var ok: Bool = true
    var bytes: Int64 = 0
    var destino: String? = nil
    var conAdmin: Bool = false
}

struct Informe: Codable, Identifiable, Hashable {
    var id: String
    var fecha: Date
    var app: IdentidadApp
    var modo: Modo
    var acciones: [Accion]
    /// Lo que la verificación final todavía encontró.
    var restantes: [Rastro]
    var bytesLiberados: Int64
    var duracion: Double
    var archivo: String? = nil
    /// Qué era la app y quién la hizo, tal como se vio antes de quitarla.
    var ficha: Ficha? = nil
    /// Nombre del PNG con el ícono de la app, guardado junto al .json.
    var icono: String? = nil

    var fallidas: [Accion] { acciones.filter { !$0.ok } }
    var limpio: Bool { restantes.isEmpty && fallidas.isEmpty }
    /// Alguna acción falló porque se canceló o se rechazó la contraseña de administrador.
    var faltoContrasena: Bool {
        fallidas.contains { $0.tipo == "aviso" && ($0.objetivo == "Contraseña de administrador" || $0.objetivo == "Permisos de administrador") }
    }
}

// MARK: - Operaciones con permisos de administrador

enum OperacionAdmin: Codable, Equatable {
    /// Borra una ruta. `comoApp` indica que es la app misma (que puede estar fuera de las zonas habituales).
    case borrar(String, comoApp: Bool)
    /// Mueve una ruta a la carpeta de entrega que el usuario ya creó, y le entrega la propiedad.
    case mover(String, aCarpeta: String, comoApp: Bool)
    /// Detiene un servicio de arranque del sistema.
    case descargar(String)
    /// Cierra un proceso, solo si su programa sigue dentro de esa carpeta.
    case matar(Int32, dentroDe: String)
}

/// Todo lo que se le pide al administrador de una vez, con lo que necesita saber del Mac para volver a revisarlo.
struct LoteAdmin: Codable, Equatable {
    var uid: UInt32
    var gid: UInt32
    var home: String
    var raiz: String
    var volatiles: [String]
    var operaciones: [OperacionAdmin]
}

struct ResultadoAdmin {
    var salida: String
    var codigo: Int32
    var cancelado: Bool
}

typealias EjecutorAdmin = (_ lote: LoteAdmin, _ mensaje: String) -> ResultadoAdmin

struct EntradaLlavero: Equatable, Hashable {
    let servicio: String
    let cuenta: String?
}
