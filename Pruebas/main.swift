import Foundation
import SQLite3

// Pruebas del núcleo. Todo ocurre dentro de un árbol de carpetas falso:
// ninguna prueba toca archivos reales del Mac.

// Una de las pruebas se llama a sí misma a través de AppleScript, igual que hace la app al pedir la contraseña.
if CommandLine.arguments.count >= 3, CommandLine.arguments[1] == "--privilegiado" {
    exit(Privilegiado.principal(Array(CommandLine.arguments.dropFirst())))
}

var fallos = 0
var total = 0

struct Falla: Error, CustomStringConvertible { let description: String }

func prueba(_ nombre: String, _ cuerpo: () throws -> Void) {
    total += 1
    do { try cuerpo(); print("  ok    \(nombre)") }
    catch { fallos += 1; print("  FALLA \(nombre)\n        \(error)") }
}

func esperar(_ condicion: @autoclosure () -> Bool, _ mensaje: @autoclosure () -> String = "", linea: Int = #line) throws {
    if !condicion() { throw Falla(description: "línea \(linea): \(mensaje())") }
}

func igual<T: Equatable>(_ obtenido: T, _ esperado: T, linea: Int = #line) throws {
    if obtenido != esperado { throw Falla(description: "línea \(linea): esperaba \(esperado), obtuve \(obtenido)") }
}

let fm = FileManager.default

/// Carpeta temporal en su forma canónica (/private/var/…), como son las rutas reales del Mac.
let temporal: String = {
    let crudo = NSTemporaryDirectory()
    guard let real = realpath(crudo, nil) else { return crudo }
    defer { free(real) }
    return String(cString: real) + "/"
}()

func carpeta(_ ruta: String) {
    try! fm.createDirectory(atPath: ruta, withIntermediateDirectories: true)
}

func archivo(_ ruta: String, _ contenido: String = "x") {
    carpeta((ruta as NSString).deletingLastPathComponent)
    fm.createFile(atPath: ruta, contents: contenido.data(using: .utf8))
}

func plist(_ ruta: String, _ dic: [String: Any]) {
    carpeta((ruta as NSString).deletingLastPathComponent)
    let datos = try! PropertyListSerialization.data(fromPropertyList: dic, format: .xml, options: 0)
    fm.createFile(atPath: ruta, contents: datos)
}

func existe(_ ruta: String) -> Bool {
    (try? fm.attributesOfItem(atPath: ruta)) != nil
}

// MARK: - Guardia: qué rutas se pueden borrar

print("\nGuardia")
do {
    let e = Entorno(home: "/Users/ana", raiz: "", usuario: "ana", uid: 501, gid: 20, esReal: false,
                    carpetasVolatiles: ["/private/var/folders/ab/cd/C"])
    let g = Guardia(entorno: e)

    prueba("rechaza las carpetas base del sistema y del usuario") {
        for r in ["/", "/Applications", "/Library", "/System", "/Users", "/Users/ana", "/Users/ana/Library",
                  "/Users/ana/Library/Application Support", "/Users/ana/Library/Preferences",
                  "/Users/ana/Library/Containers", "/Library/LaunchDaemons", "/Library/Application Support",
                  "/usr/local", "/usr/local/bin", "/private/var/db/receipts", "/Users/ana/.config",
                  "/Users/ana/Documents", "/Users/ana/Desktop", "/Users/Shared", "/private/var/folders/ab/cd/C"] {
            try esperar(!g.esBorrable(r), "aceptó \(r)")
        }
    }
    prueba("rechaza documentos y carpetas personales") {
        for r in ["/Users/ana/Documents/tesis.docx", "/Users/ana/Desktop/foto.png",
                  "/Users/ana/Code/proyecto", "/Users/ana/notas.txt", "/Users/otro/Library/Caches/x"] {
            try esperar(!g.esBorrable(r), "aceptó \(r)")
        }
    }
    prueba("rechaza zonas del sistema operativo") {
        for r in ["/System/Library/CoreServices/Finder.app", "/usr/bin/python3", "/bin/sh",
                  "/sbin/mount", "/Volumes/Disco/x", "/private/etc/hosts"] {
            try esperar(!g.esBorrable(r), "aceptó \(r)")
        }
    }
    prueba("rechaza carpetas personales críticas") {
        for r in ["/Users/ana/.ssh", "/Users/ana/.claude", "/Users/ana/.gnupg", "/Users/ana/.zshrc", "/Users/ana/.Trash"] {
            try esperar(!g.esBorrable(r), "aceptó \(r)")
        }
    }
    prueba("rechaza rutas relativas, con .. o con saltos de línea") {
        for r in ["Library/Caches/x", "/Users/ana/Library/../Documents", "/Users/ana/Library/Caches/./x",
                  "/Users/ana/Library/Caches/x\nrm -rf /", "/Users/ana/Library/Caches//x", ""] {
            try esperar(!g.esBorrable(r), "aceptó \(r.debugDescription)")
        }
    }
    prueba("acepta rastros típicos del usuario") {
        for r in ["/Users/ana/Library/Application Support/Spotify", "/Users/ana/Library/Preferences/com.spotify.client.plist",
                  "/Users/ana/Library/Caches/com.spotify.client", "/Users/ana/Library/Containers/com.acme.app",
                  "/Users/ana/Library/Application Support/Google/Chrome", "/Users/ana/.config/ghostty",
                  "/Users/ana/.spotify", "/Users/ana/Library/Google",
                  "/private/var/folders/ab/cd/C/com.spotify.client"] {
            try esperar(g.esBorrable(r), "rechazó \(r): \(g.motivoRechazo(r) ?? "")")
        }
    }
    prueba("acepta rastros típicos del sistema") {
        for r in ["/Applications/Spotify.app", "/Applications/Adobe Photoshop 2026", "/Library/LaunchDaemons/com.adobe.agsservice.plist",
                  "/Library/PrivilegedHelperTools/com.acme.helper", "/Library/Application Support/Adobe",
                  "/private/var/db/receipts/com.acme.pkg.bom", "/usr/local/bin/code", "/Users/Shared/Adobe"] {
            try esperar(g.esBorrable(r), "rechazó \(r): \(g.motivoRechazo(r) ?? "")")
        }
    }
    prueba("una app fuera de las zonas habituales solo se acepta como app") {
        try esperar(!g.esBorrable("/Users/ana/Downloads/Foo.app"))
        try esperar(g.esBorrable("/Users/ana/Downloads/Foo.app", comoApp: true))
        try esperar(!g.esBorrable("/Users/ana/Downloads/Foo.txt", comoApp: true))
        try esperar(!g.esBorrable("/System/Applications/Mail.app", comoApp: true))
    }
    prueba("no acepta nada que empiece con com.apple.") {
        try esperar(!g.esBorrable("/Users/ana/Library/Preferences/com.apple.finder.plist"))
        try esperar(!g.esBorrable("/Users/ana/Library/Containers/com.apple.mail"))
    }
    prueba("respeta el prefijo de un entorno de prueba") {
        let p = Guardia(entorno: Entorno.dePrueba(base: "/t"))
        try esperar(p.esBorrable("/t/raiz/Library/LaunchDaemons/com.x.y.plist"))
        try esperar(!p.esBorrable("/t/raiz/Library"))
        try esperar(!p.esBorrable("/Library/LaunchDaemons/com.x.y.plist"), "aceptó una ruta real desde un entorno de prueba")
    }
}

// MARK: - Fabricante

print("\nFabricante")
prueba("deduce el fabricante del identificador") {
    try igual(Fabricante.de(bundleID: "com.adobe.Photoshop"), Fabricante(prefijo: "com.adobe.", nombre: "adobe"))
    try igual(Fabricante.de(bundleID: "us.zoom.xos"), Fabricante(prefijo: "us.zoom.", nombre: "zoom"))
    try igual(Fabricante.de(bundleID: "org.videolan.vlc"), Fabricante(prefijo: "org.videolan.", nombre: "videolan"))
}
prueba("no inventa fabricante con identificadores genéricos o cortos") {
    try igual(Fabricante.de(bundleID: "com.github.atom"), nil)
    try igual(Fabricante.de(bundleID: "io.github.usuario.app"), nil)
    try igual(Fabricante.de(bundleID: "com.pearcleaner"), nil)
    try igual(Fabricante.de(bundleID: "Tele"), nil)
    try igual(Fabricante.de(bundleID: nil), nil)
}

// MARK: - Patrones: a quién pertenece un nombre

print("\nPatrones")
do {
    let spotify = IdentidadApp(ruta: "/Applications/Spotify.app", nombre: "Spotify", bundleID: "com.spotify.client",
                               teamID: "2FNC3A47ZF")
    let p = Patrones(app: spotify, otras: [])

    prueba("reconoce el identificador exacto y sus derivados") {
        for n in ["com.spotify.client", "com.spotify.client.plist", "com.spotify.client.savedState",
                  "com.spotify.client.helper", "group.com.spotify.client", "COM.SPOTIFY.CLIENT.plist"] {
            try igual(p.evaluar(n)?.certeza, .propia)
        }
    }
    prueba("un identificador parecido pero distinto no es propio") {
        try esperar(p.evaluar("com.spotify.clientele.plist")?.certeza != .propia)
        try igual(p.evaluar("com.spotifyx.client.plist"), nil)
    }
    prueba("reconoce el nombre exacto de la app") {
        for n in ["Spotify", "spotify", "Spotify.plist", "Spotify.log"] {
            try igual(p.evaluar(n)?.certeza, .propia)
        }
    }
    prueba("un nombre que solo empieza igual queda para revisar") {
        try igual(p.evaluar("Spotify Helper")?.certeza, .revisar)
        try igual(p.evaluar("spotify-updater")?.certeza, .revisar)
    }
    prueba("un nombre que solo contiene el de la app no coincide") {
        try igual(p.evaluar("Spotifyx"), nil)
        try igual(p.evaluar("MiSpotify"), nil)
        try igual(p.evaluar("Chrome"), nil)
    }
    prueba("nunca toca lo de Apple") {
        try igual(p.evaluar("com.apple.finder.plist"), nil)
        try igual(p.evaluar("com.apple.Spotify"), nil)
    }
    prueba("lo del mismo fabricante queda para revisar") {
        try igual(p.evaluar("com.spotify.otra.plist")?.certeza, .revisar)
        try esperar(p.esCarpetaFabricante("Spotify") == false, "el nombre de la app no es carpeta de fabricante")
    }
    prueba("el grupo del desarrollador es propio si no hay otras apps suyas") {
        try igual(p.evaluar("2FNC3A47ZF.compartido")?.certeza, .propia)
    }
    prueba("el grupo del desarrollador queda para revisar si hay otra app suya") {
        let otra = IdentidadApp(ruta: "/Applications/Otra.app", nombre: "Otra", bundleID: "com.spotify.otra", teamID: "2FNC3A47ZF")
        let q = Patrones(app: spotify, otras: [otra])
        try igual(q.evaluar("2FNC3A47ZF.compartido")?.certeza, .revisar)
    }
    prueba("en carpetas de informes de fallos el prefijo basta") {
        try igual(p.evaluar("Spotify_2026-01-01-120000.crash", prefijoFuerte: true)?.certeza, .propia)
        try igual(p.evaluar("Spotify-2026-01-01.ips", prefijoFuerte: true)?.certeza, .propia)
        try igual(p.evaluar("Spotify-2026-01-01.ips")?.certeza, .revisar)
    }

    let ps26 = IdentidadApp(ruta: "/Applications/Adobe Photoshop 2026/Adobe Photoshop 2026.app", nombre: "Adobe Photoshop 2026",
                            bundleID: "com.adobe.Photoshop", teamID: "JQ525L2MZD")
    let ps27 = IdentidadApp(ruta: "/Applications/Adobe Photoshop 2027/Adobe Photoshop 2027.app", nombre: "Adobe Photoshop 2027",
                            bundleID: "com.adobe.Photoshop", teamID: "JQ525L2MZD")
    let adobe = Patrones(app: ps26, otras: [ps27])

    prueba("dos versiones con el mismo identificador: lo compartido queda para revisar") {
        try igual(adobe.evaluar("com.adobe.Photoshop.plist")?.certeza, .revisar)
        try igual(adobe.evaluar("Adobe Photoshop 2026")?.certeza, .propia)
        try igual(adobe.evaluar("Adobe Photoshop 2026 Settings")?.certeza, .revisar)
        try igual(adobe.evaluar("Adobe Photoshop 2027"), nil)
    }
    prueba("reconoce la carpeta general del fabricante") {
        try esperar(adobe.esCarpetaFabricante("Adobe"))
        try esperar(adobe.esCarpetaFabricante("adobe"))
        try esperar(!adobe.esCarpetaFabricante("Adobe Systems"))
        try igual(adobe.evaluar("Adobe")?.certeza, .revisar)
    }
    prueba("lo de otra app instalada con identificador más largo no es propio") {
        let a = IdentidadApp(ruta: "/Applications/Foo.app", nombre: "Foo", bundleID: "com.foo.app")
        let b = IdentidadApp(ruta: "/Applications/Foo Pro.app", nombre: "Foo Pro", bundleID: "com.foo.app.pro")
        let q = Patrones(app: a, otras: [b])
        try esperar(q.evaluar("com.foo.app.pro.plist")?.certeza != .propia)
        try igual(q.evaluar("com.foo.app.plist")?.certeza, .propia)
        try esperar(q.evaluar("Foo Pro")?.certeza != .propia)
    }
    prueba("acepta variantes del nombre con espacios") {
        let s = IdentidadApp(ruta: "/Applications/Screen Studio.app", nombre: "Screen Studio", bundleID: "com.timpler.screenstudio")
        let q = Patrones(app: s, otras: [])
        for n in ["Screen Studio", "screen-studio", "ScreenStudio", "screen_studio"] {
            try igual(q.evaluar(n)?.certeza, .propia)
        }
    }
    prueba("ignora nombres demasiado cortos o genéricos") {
        let s = IdentidadApp(ruta: "/Applications/Go.app", nombre: "Go", bundleID: "com.acme.go", nombres: ["Go", "Helper"])
        let q = Patrones(app: s, otras: [])
        try igual(q.evaluar("Go"), nil)
        try igual(q.evaluar("Helper"), nil)
        try igual(q.evaluar("com.acme.go.plist")?.certeza, .propia)
    }
    prueba("el motivo muestra el identificador y el nombre tal como se escriben") {
        let chrome = IdentidadApp(ruta: "/Applications/Google Chrome.app", nombre: "Google Chrome", bundleID: "com.google.Chrome",
                                  nombres: ["Google Chrome", "Chrome"], teamID: "EQHXZ8M8AV")
        let q = Patrones(app: chrome, otras: [])
        try esperar(q.evaluar("com.google.Chrome.plist")?.motivo.contains("com.google.Chrome") ?? false, q.evaluar("com.google.Chrome.plist")?.motivo ?? "nil")
        let m = q.evaluar("chrome_crashpad_handler")?.motivo ?? "nil"
        try esperar(m.contains("\"Chrome\"") && !m.contains("Google Chrome"), m)
    }
    prueba("distingue lo compartido con otras apps de lo simplemente dudoso") {
        try igual(adobe.evaluar("com.adobe.Photoshop.plist")?.compartido, true)
        try igual(adobe.evaluar("Adobe")?.compartido, true)
        try igual(adobe.evaluar("JQ525L2MZD.com.adobe.NGL")?.compartido, true)
        try igual(adobe.evaluar("Adobe Photoshop 2026 Settings")?.compartido, false)
        try igual(adobe.evaluar("Adobe Photoshop 2026")?.compartido, false)
    }
    prueba("reconoce ayudantes anidados y con privilegios") {
        let s = IdentidadApp(ruta: "/Applications/Zeta.app", nombre: "Zeta", bundleID: "com.acme.zeta", teamID: "ACME123456",
                             idsAnidados: ["com.acme.zeta-ayudante"], ayudantes: ["com.acme.privilegiado"])
        let q = Patrones(app: s, otras: [])
        try igual(q.evaluar("com.acme.zeta-ayudante.plist")?.certeza, .propia)
        try igual(q.evaluar("com.acme.privilegiado")?.certeza, .propia)
    }
}

print("\nRutas")
prueba("normaliza puntos sin recortar /private ni seguir enlaces") {
    try igual(Disco.normalizar("/private/var/folders/a/../b/./c"), "/private/var/folders/b/c")
    try igual(Disco.normalizar("/usr/local/bin/../lib//x"), "/usr/local/lib/x")
    try igual(Disco.normalizar("/../.."), "/")
}

prueba("al sumar tamaños no cuenta dos veces lo que va dentro de otra carpeta elegida") {
    let lista = [
        Rastro(ruta: "/Applications/PS", categoria: .aplicacion, certeza: .propia, motivo: "", bytes: 100),
        Rastro(ruta: "/Applications/PS/PS.app", categoria: .aplicacion, certeza: .propia, motivo: "", bytes: 90),
        Rastro(ruta: "/Applications/PS2", categoria: .aplicacion, certeza: .propia, motivo: "", bytes: 5),
        Rastro(clase: .dock, ruta: "/Applications/PS/PS.app", categoria: .dock, certeza: .propia, motivo: ""),
    ]
    try igual(Rastro.raices(de: lista).map(\.ruta), ["/Applications/PS", "/Applications/PS2", "/Applications/PS/PS.app"])
    try igual(Rastro.bytesTotales(de: lista), 105)
}

// MARK: - Pedido de administrador

/// Lote sobre el Mac de mentira `e`.
func lote(_ e: Entorno, _ ops: [OperacionAdmin]) -> LoteAdmin {
    LoteAdmin(uid: e.uid, gid: e.gid, home: e.home, raiz: e.raiz, volatiles: e.carpetasVolatiles, operaciones: ops)
}

print("\nPedido de administrador")
prueba("pone comillas seguras a rutas con espacios y apóstrofos") {
    try igual(GuionAdmin.comillas("/Library/Mi App"), "'/Library/Mi App'")
    try igual(GuionAdmin.comillas("/Library/L'App"), "'/Library/L'\\''App'")
}
prueba("borra y mueve de verdad y reporta cada resultado") {
    let base = temporal + "scour-adm-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let e = Entorno.dePrueba(base: base)
    archivo(e.lib("Caches/uno con espacio.txt"))
    archivo(e.lib("Caches/carpeta/adentro/d'os.txt"))
    let entrega = e.sis(Marca.prefijoEntrega + "prueba")
    carpeta(entrega + "/0")
    let ops: [OperacionAdmin] = [
        .borrar(e.lib("Caches/uno con espacio.txt"), comoApp: false),
        .mover(e.lib("Caches/carpeta"), aCarpeta: entrega + "/0", comoApp: false),
        .borrar(e.lib("Caches/no-existe.txt"), comoApp: false),
    ]
    let res = GuionAdmin.interpretar(Privilegiado.ejecutar(lote(e, ops)), total: ops.count)
    try esperar(!existe(e.lib("Caches/uno con espacio.txt")))
    try esperar(!existe(e.lib("Caches/carpeta")))
    try esperar(existe(entrega + "/0/carpeta/adentro/d'os.txt"))
    try igual(res[0]?.ok, true)
    try igual(res[1]?.ok, true)
    try igual(res[2]?.ok, true)  // borrar algo que ya no existe no es un error
    try igual(res.count, 3)
}
prueba("un fallo se reporta con su mensaje y no detiene el resto") {
    let base = temporal + "scour-adm-\(UUID().uuidString)"
    defer { _ = Proceso.correr("/bin/chmod", ["-R", "u+w", base]); try? fm.removeItem(atPath: base) }
    let e = Entorno.dePrueba(base: base)
    archivo(e.lib("Caches/cerrada/fijo.txt"))
    archivo(e.lib("Caches/libre.txt"))
    _ = Proceso.correr("/bin/chmod", ["555", e.lib("Caches/cerrada")])
    let ops: [OperacionAdmin] = [.borrar(e.lib("Caches/cerrada/fijo.txt"), comoApp: false), .borrar(e.lib("Caches/libre.txt"), comoApp: false)]
    let res = GuionAdmin.interpretar(Privilegiado.ejecutar(lote(e, ops)), total: ops.count)
    try igual(res[0]?.ok, false)
    try esperar(!(res[0]?.detalle ?? "").isEmpty, "falta el mensaje de error")
    try igual(res[1]?.ok, true)
    try esperar(!existe(e.lib("Caches/libre.txt")))
}
prueba("el pedido sobrevive el paso por AppleScript, con comillas y barras en los nombres") {
    let base = temporal + "scour-as-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let e = Entorno.dePrueba(base: base)
    archivo(e.lib("Caches/con \"comillas\" y 'apóstrofo'.txt"))
    archivo(e.lib("Caches/otro\\barra.txt"))
    let ops: [OperacionAdmin] = [.borrar(e.lib("Caches/con \"comillas\" y 'apóstrofo'.txt"), comoApp: false),
                                 .borrar(e.lib("Caches/otro\\barra.txt"), comoApp: false)]
    let yo = Bundle.main.executablePath ?? CommandLine.arguments[0]
    carpeta(base + "/segura")
    let orden = GuionAdmin.orden(lote(e, ops), ejecutable: yo, cdhash: GuionAdmin.cdhashPropio ?? "", carpetaSegura: base + "/segura")
    try esperar(GuionAdmin.cdhashPropio?.count == 40, "no se pudo leer la identidad del programa que corre")
    try esperar(!orden.contains("\n"), "la orden debe ir en una sola línea")
    try esperar(orden.contains("/usr/bin/env -i "), "debe ejecutarse sin heredar variables de entorno")
    let r = Proceso.correr("/usr/bin/osascript", ["-e", GuionAdmin.appleScript(guion: orden, mensaje: "x", conPrivilegios: false)])
    let res = GuionAdmin.interpretar(r.salida, total: ops.count)
    try esperar(Disco.hijos(e.lib("Caches")).isEmpty, "quedaron: \(Disco.hijos(e.lib("Caches"))) salida: \(r.salida)")
    try igual(res[0]?.ok, true)
    try igual(res[1]?.ok, true)
    try esperar(Disco.hijos(base + "/segura").isEmpty, "no limpió la copia: \(Disco.hijos(base + "/segura"))")
}
prueba("si el programa cambió desde que se abrió la app, el administrador no lo ejecuta") {
    let base = temporal + "scour-cam-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let e = Entorno.dePrueba(base: base)
    archivo(e.lib("Caches/sigue-aqui.txt"))
    carpeta(base + "/segura")
    let yo = Bundle.main.executablePath ?? CommandLine.arguments[0]
    let ops: [OperacionAdmin] = [.borrar(e.lib("Caches/sigue-aqui.txt"), comoApp: false)]
    let otraIdentidad = String(repeating: "0", count: 40)
    let orden = GuionAdmin.orden(lote(e, ops), ejecutable: yo, cdhash: otraIdentidad, carpetaSegura: base + "/segura")
    let r = Proceso.correr("/usr/bin/osascript", ["-e", GuionAdmin.appleScript(guion: orden, mensaje: "x", conPrivilegios: false)])
    try esperar(existe(e.lib("Caches/sigue-aqui.txt")), "ejecutó un programa que no era el que hizo el pedido")
    try esperar(GuionAdmin.interpretar(r.salida, total: 1).isEmpty)
    try esperar(Disco.hijos(base + "/segura").isEmpty, "no limpió la copia")
}
prueba("el pedido de contraseña es AppleScript válido (se compila, no se ejecuta)") {
    let base = temporal + "scour-osa-\(UUID().uuidString)"
    carpeta(base)
    defer { try? fm.removeItem(atPath: base) }
    let e = Entorno(home: "/Users/x", raiz: "", usuario: "x", uid: 501, gid: 20, esReal: false, carpetasVolatiles: [])
    let ops: [OperacionAdmin] = [.descargar("com.x.y"), .matar(123, dentroDe: "/Applications/X.app"),
                                 .borrar("/Library/LaunchDaemons/com.x \"y\" 'z'.plist", comoApp: false),
                                 .mover("/Library/a", aCarpeta: Marca.prefijoEntrega + "abc/0", comoApp: false)]
    let orden = GuionAdmin.orden(lote(e, ops), ejecutable: "/Applications/Scour.app/Contents/MacOS/Scour",
                                 cdhash: String(repeating: "a", count: 40))
    let script = GuionAdmin.appleScript(guion: orden, mensaje: "Scour necesita \"permiso\" de administrador.")
    let r = Proceso.correr("/usr/bin/osacompile", ["-e", script, "-o", base + "/pedido.scpt"])
    try esperar(r.codigo == 0, r.salida)
}
prueba("el AppleScript escapa comillas y barras") {
    let s = GuionAdmin.appleScript(guion: "x '/Library/a\"b\\c'", mensaje: "Hola")
    try esperar(s.contains("\\\"b\\\\c"), s)
    try esperar(s.contains("with administrator privileges"))
}
prueba("el lote viaja completo de ida y vuelta") {
    let e = Entorno(home: "/Users/x", raiz: "", usuario: "x", uid: 501, gid: 20, esReal: false, carpetasVolatiles: ["/private/var/folders/a/b/C"])
    let original = lote(e, [.borrar("/Library/a b", comoApp: true), .mover("/Library/c", aCarpeta: Marca.prefijoEntrega + "abc/0", comoApp: false),
                            .descargar("com.x.y"), .matar(77, dentroDe: "/Applications/X.app")])
    let datos = try JSONEncoder().encode(original)
    try igual(try JSONDecoder().decode(LoteAdmin.self, from: datos), original)
}

// MARK: - Lo que el administrador no debe hacer aunque se lo pidan

print("\nAdministrador a prueba de trampas")
do {
    let base = temporal + "scour-priv-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let e = Entorno.dePrueba(base: base)
    archivo(e.home + "/Documents/Tesis/capitulo.docx")
    let entrega = e.sis(Marca.prefijoEntrega + "prueba")
    carpeta(entrega + "/0")

    prueba("vuelve a pasar cada ruta por la guardia") {
        let ops: [OperacionAdmin] = [.borrar(e.home + "/Documents/Tesis", comoApp: false), .borrar(e.lib("Preferences"), comoApp: false)]
        carpeta(e.lib("Preferences"))
        let res = GuionAdmin.interpretar(Privilegiado.ejecutar(lote(e, ops)), total: ops.count)
        try igual(res[0]?.ok, false)
        try igual(res[1]?.ok, false)
        try esperar(existe(e.home + "/Documents/Tesis/capitulo.docx"))
        try esperar(existe(e.lib("Preferences")))
    }
    prueba("no sigue un enlace puesto en medio de la ruta") {
        // Alguien cambió ~/Library/Caches/puente por un enlace a Documentos después de la revisión.
        carpeta(e.lib("Caches"))
        try fm.createSymbolicLink(atPath: e.lib("Caches/puente"), withDestinationPath: e.home + "/Documents")
        let ops: [OperacionAdmin] = [.borrar(e.lib("Caches/puente/Tesis"), comoApp: false),
                                     .mover(e.lib("Caches/puente/Tesis"), aCarpeta: entrega + "/0", comoApp: false)]
        let res = GuionAdmin.interpretar(Privilegiado.ejecutar(lote(e, ops)), total: ops.count)
        try igual(res[0]?.ok, false)
        try igual(res[1]?.ok, false)
        try esperar(existe(e.home + "/Documents/Tesis/capitulo.docx"), "borró o movió a través del enlace")
    }
    prueba("al borrar una carpeta no sale de ella por los enlaces que tenga adentro") {
        archivo(e.lib("Caches/com.acme.fantasma/dato.bin"))
        try fm.createSymbolicLink(atPath: e.lib("Caches/com.acme.fantasma/atajo"), withDestinationPath: e.home + "/Documents/Tesis")
        let res = GuionAdmin.interpretar(Privilegiado.ejecutar(lote(e, [.borrar(e.lib("Caches/com.acme.fantasma"), comoApp: false)])), total: 1)
        try igual(res[0]?.ok, true)
        try esperar(!existe(e.lib("Caches/com.acme.fantasma")))
        try esperar(existe(e.home + "/Documents/Tesis/capitulo.docx"), "borró lo apuntado por el enlace")
    }
    prueba("solo mueve hacia la carpeta de entrega que preparó el usuario") {
        archivo(e.lib("Caches/com.acme.otro/x"))
        carpeta(e.sis("/Library/LaunchDaemons"))
        carpeta(e.home + "/.Trash/sesion")
        let ops: [OperacionAdmin] = [.mover(e.lib("Caches/com.acme.otro"), aCarpeta: e.sis("/Library/LaunchDaemons"), comoApp: false),
                                     .mover(e.lib("Caches/com.acme.otro"), aCarpeta: entrega + "/0/../../../../home/Documents", comoApp: false),
                                     .mover(e.lib("Caches/com.acme.otro"), aCarpeta: e.home + "/.Trash/sesion", comoApp: false)]
        let res = GuionAdmin.interpretar(Privilegiado.ejecutar(lote(e, ops)), total: ops.count)
        try igual(res[0]?.ok, false)
        try igual(res[1]?.ok, false)
        try igual(res[2]?.ok, false)   // el administrador ya no entra a la Papelera: macOS no se lo permite
        try esperar(existe(e.lib("Caches/com.acme.otro/x")))
    }
    prueba("no entrega nada en una carpeta que otros puedan escribir") {
        archivo(e.lib("Caches/com.acme.quinto/x"))
        let abierta = e.sis(Marca.prefijoEntrega + "abierta")
        carpeta(abierta)
        _ = Proceso.correr("/bin/chmod", ["777", abierta])
        let res = GuionAdmin.interpretar(Privilegiado.ejecutar(lote(e, [.mover(e.lib("Caches/com.acme.quinto"), aCarpeta: abierta, comoApp: false)])), total: 1)
        try igual(res[0]?.ok, false)
        try esperar(existe(e.lib("Caches/com.acme.quinto/x")))
    }
    prueba("si la carpeta de entrega fue cambiada por un enlace, no mueve nada") {
        archivo(e.lib("Caches/com.acme.tercero/x"))
        carpeta(e.sis("/Library/LaunchDaemons"))
        let trampa = e.sis(Marca.prefijoEntrega + "trampa")
        try fm.createSymbolicLink(atPath: trampa, withDestinationPath: e.sis("/Library/LaunchDaemons"))
        let res = GuionAdmin.interpretar(Privilegiado.ejecutar(lote(e, [.mover(e.lib("Caches/com.acme.tercero"), aCarpeta: trampa, comoApp: false)])), total: 1)
        try igual(res[0]?.ok, false)
        try esperar(existe(e.lib("Caches/com.acme.tercero/x")))
        try esperar(Disco.hijos(e.sis("/Library/LaunchDaemons")).isEmpty, "movió algo a una carpeta del sistema")
    }
    prueba("ya no entrega en una carpeta con el prefijo viejo") {
        archivo(e.lib("Caches/com.acme.sexto/x"))
        let vieja = e.sis("/Users/Shared/.the-eliminator-prueba")
        carpeta(vieja + "/0")
        let res = GuionAdmin.interpretar(Privilegiado.ejecutar(lote(e, [.mover(e.lib("Caches/com.acme.sexto"), aCarpeta: vieja + "/0", comoApp: false)])), total: 1)
        try igual(res[0]?.ok, false)
        try esperar(res[0]?.detalle.contains("El destino no es la carpeta de entrega.") == true)
        try esperar(existe(e.lib("Caches/com.acme.sexto/x")))
    }
    prueba("al entregar a la Papelera no cambia el dueño de archivos con enlaces duros") {
        // Un enlace duro puede ser, en realidad, un archivo del sistema con otro nombre.
        archivo(e.home + "/Documents/original.txt")
        archivo(e.lib("Caches/com.acme.cuarto/normal.txt"))
        try fm.linkItem(atPath: e.home + "/Documents/original.txt", toPath: e.lib("Caches/com.acme.cuarto/duro.txt"))
        let omitidos = try Privilegiado.mover(e.lib("Caches/com.acme.cuarto"), aCarpeta: entrega + "/0", uid: e.uid, gid: e.gid)
        try igual(omitidos, 1)
        try esperar(existe(entrega + "/0/com.acme.cuarto/normal.txt"))
    }
    prueba("no cierra un proceso que ya no es de la app") {
        let dormilon = Process()
        dormilon.executableURL = URL(fileURLWithPath: "/bin/sleep")
        dormilon.arguments = ["30"]
        try dormilon.run()
        defer { if dormilon.isRunning { dormilon.terminate() } }
        let pid = dormilon.processIdentifier
        var res = GuionAdmin.interpretar(Privilegiado.ejecutar(lote(e, [.matar(pid, dentroDe: "/Applications/Fantasma.app")])), total: 1)
        try igual(res[0]?.ok, false)
        try esperar(kill(pid, 0) == 0, "cerró un proceso ajeno")
        res = GuionAdmin.interpretar(Privilegiado.ejecutar(lote(e, [.matar(pid, dentroDe: "/bin")])), total: 1)
        try igual(res[0]?.ok, true)
        dormilon.waitUntilExit()
        try esperar(!dormilon.isRunning)
    }
}

// MARK: - Llavero

print("\nLlavero")
let volcado = """
keychain: "/Users/ana/Library/Keychains/login.keychain-db"
version: 512
class: "genp"
attributes:
    0x00000007 <blob>="Fantasma Safe Storage"
    0x00000008 <blob>=<NULL>
    "acct"<blob>="Fantasma"
    "cdat"<timedate>=0x32303236303130313030303030305A00  "20260101000000Z\\000"
    "svce"<blob>="Fantasma Safe Storage"
keychain: "/Users/ana/Library/Keychains/login.keychain-db"
version: 512
class: "genp"
attributes:
    0x00000007 <blob>="com.acme.fantasma"
    "acct"<blob>=0x4C75C3AD73  "Lu\\303\\255s"
    "svce"<blob>="com.acme.fantasma"
keychain: "/Users/ana/Library/Keychains/login.keychain-db"
version: 512
class: "inet"
attributes:
    "acct"<blob>="ana"
    "srvr"<blob>="fantasma.example.com"
keychain: "/Users/ana/Library/Keychains/login.keychain-db"
version: 512
class: "genp"
attributes:
    "acct"<blob>=<NULL>
    "svce"<blob>="Fantasma Code-credentials"
"""
prueba("lee servicios y cuentas del volcado del llavero") {
    let e = Llavero.analizar(volcado)
    try igual(e, [EntradaLlavero(servicio: "Fantasma Safe Storage", cuenta: "Fantasma"),
                  EntradaLlavero(servicio: "com.acme.fantasma", cuenta: "Luís"),
                  EntradaLlavero(servicio: "Fantasma Code-credentials", cuenta: nil)])
}
prueba("decide qué llaves son de la app") {
    let app = IdentidadApp(ruta: "/Applications/Fantasma.app", nombre: "Fantasma", bundleID: "com.acme.fantasma")
    let r = Llavero.rastros(de: Llavero.analizar(volcado), patrones: Patrones(app: app, otras: []))
    let porServicio = Dictionary(uniqueKeysWithValues: r.map { ($0.ruta, $0.certeza) })
    try igual(porServicio["Fantasma Safe Storage"], .propia)
    try igual(porServicio["com.acme.fantasma"], .propia)
    try igual(porServicio["Fantasma Code-credentials"], .revisar)
    try esperar(r.allSatisfy { $0.clase == .llavero && $0.categoria == .llavero })
}

// MARK: - Dock

print("\nDock")
prueba("quita del Dock solo el ícono de la app") {
    func item(_ ruta: String, _ id: String) -> [String: Any] {
        ["tile-data": ["bundle-identifier": id, "file-data": ["_CFURLString": "file://" + ruta + "/", "_CFURLStringType": 15]]]
    }
    let items = [item("/Applications/Fantasma.app", "com.acme.fantasma"),
                 item("/Applications/Safari.app", "com.apple.Safari"),
                 item("/Applications/Mi%20App.app", "com.acme.miapp")]
    let r = Dock.filtrar(items, rutaApp: "/Applications/Fantasma.app", bundleID: "com.acme.fantasma", idCompartido: false)
    try igual(r.quitados, 1)
    try igual(r.quedan.count, 2)
    let s = Dock.filtrar(items, rutaApp: "/Applications/Mi App.app", bundleID: nil, idCompartido: false)
    try igual(s.quitados, 1)
}
prueba("si otra versión comparte el identificador, el Dock se decide por la ruta") {
    func item(_ ruta: String, _ id: String) -> [String: Any] {
        ["tile-data": ["bundle-identifier": id, "file-data": ["_CFURLString": "file://" + ruta + "/"]]]
    }
    let items = [item("/Applications/PS%202026/PS%202026.app", "com.adobe.Photoshop"),
                 item("/Applications/PS%202027/PS%202027.app", "com.adobe.Photoshop")]
    let r = Dock.filtrar(items, rutaApp: "/Applications/PS 2026/PS 2026.app", bundleID: "com.adobe.Photoshop", idCompartido: true)
    try igual(r.quitados, 1)
    try igual(r.quedan.count, 1)
}

// MARK: - Escáner y desinstalación completos en un Mac de mentira

func armarMac(_ base: String) -> (Entorno, IdentidadApp) {
    var e = Entorno.dePrueba(base: base)
    let app = e.sis("/Applications/Fantasma.app")
    plist(app + "/Contents/Info.plist", [
        "CFBundleIdentifier": "com.acme.fantasma", "CFBundleName": "Fantasma",
        "CFBundleExecutable": "Fantasma", "CFBundleShortVersionString": "1.2",
        "SMPrivilegedExecutables": ["com.acme.privilegiado": "identifier x"],
    ])
    archivo(app + "/Contents/MacOS/Fantasma", String(repeating: "b", count: 5000))
    plist(app + "/Contents/Library/LoginItems/Ayudante.app/Contents/Info.plist", ["CFBundleIdentifier": "com.acme.fantasma-ayudante"])
    // Otra app instalada, del mismo fabricante, que no se debe tocar.
    plist(e.sis("/Applications/Vecina.app/Contents/Info.plist"), ["CFBundleIdentifier": "com.acme.vecina", "CFBundleName": "Vecina"])

    // Rastros propios
    archivo(e.lib("Application Support/Fantasma/datos.db"), String(repeating: "a", count: 9000))
    archivo(e.lib("Application Support/Acme/Fantasma/licencia.txt"))
    plist(e.lib("Preferences/com.acme.fantasma.plist"), ["a": 1])
    archivo(e.lib("Preferences/ByHost/com.acme.fantasma.ABCD-1234.plist"))
    archivo(e.lib("Caches/com.acme.fantasma/cache.bin"))
    archivo(e.lib("Saved Application State/com.acme.fantasma.savedState/ventanas.data"))
    archivo(e.lib("Logs/Fantasma/app.log"))
    archivo(e.lib("Logs/DiagnosticReports/Fantasma-2026-01-01-120000.ips"))
    archivo(e.lib("HTTPStorages/com.acme.fantasma/httpstorages.sqlite"))
    archivo(e.lib("Containers/com.acme.fantasma-ayudante/Data/x"))
    archivo(e.lib("Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.acme.fantasma.sfl4"))
    plist(e.lib("LaunchAgents/com.acme.fantasma.agente.plist"), ["Label": "com.acme.fantasma.agente", "ProgramArguments": ["/bin/true"]])
    plist(e.lib("LaunchAgents/zzz.rara.plist"), ["Label": "zzz.rara", "ProgramArguments": [app + "/Contents/MacOS/Fantasma", "--fondo"]])
    plist(e.sis("/Library/LaunchDaemons/com.acme.fantasma.demonio.plist"),
          ["Label": "com.acme.fantasma.demonio", "Program": e.sis("/Library/PrivilegedHelperTools/com.acme.privilegiado")])
    archivo(e.sis("/Library/PrivilegedHelperTools/com.acme.privilegiado"))
    // En el Mac de mentira nada está firmado de verdad: se declara qué desarrollador firmó el ayudante.
    e.firmasDePrueba[e.sis("/Library/PrivilegedHelperTools/com.acme.privilegiado")] = "ACME123456"
    archivo(e.sis("/Library/Application Support/Fantasma/global.dat"))
    archivo(e.sis("/private/var/db/receipts/com.acme.fantasma.pkg.bom"))
    archivo(e.sis("/private/var/db/receipts/com.acme.fantasma.pkg.plist"))
    archivo(e.sis("/private/var/folders/ab/cd/C/com.acme.fantasma/temporal"))
    carpeta(e.sis("/usr/local/bin"))
    try! fm.createSymbolicLink(atPath: e.sis("/usr/local/bin/fantasma"), withDestinationPath: app + "/Contents/MacOS/Fantasma")
    carpeta(e.sis("/Applications/Fantasma"))
    archivo(e.sis("/Applications/Fantasma/Desinstalar.txt"))

    // Accesos directos a la app dentro de las carpetas de Aplicaciones
    try! fm.createSymbolicLink(atPath: e.sis("/Applications/Fantasma Atajo.app"), withDestinationPath: app)
    carpeta(e.sis("/Applications/Carpeta Acme"))
    try! fm.createSymbolicLink(atPath: e.sis("/Applications/Carpeta Acme/Abrir Fantasma"), withDestinationPath: app)
    try! fm.createSymbolicLink(atPath: e.sis("/Applications/Carpeta Acme/Abrir Vecina"), withDestinationPath: e.sis("/Applications/Vecina.app"))
    // Apps en subcarpetas: hasta tres niveles se listan, más adentro no.
    plist(e.sis("/Applications/Utilidades/Grupo/Sub/Profunda.app/Contents/Info.plist"), ["CFBundleIdentifier": "org.lejana.profunda"])
    plist(e.sis("/Applications/A/B/C/D/Abismo.app/Contents/Info.plist"), ["CFBundleIdentifier": "org.lejana.abismo"])

    // Para revisar (no se marcan solos)
    archivo(e.lib("Application Support/Acme/Compartido/base.db"))
    plist(e.lib("Preferences/com.acme.vecina.plist"), ["a": 1])
    plist(e.lib("Preferences/com.acme.general.plist"), ["a": 1])
    archivo(e.home + "/.fantasma/config")
    archivo(e.home + "/.config/fantasma/config.toml")
    archivo(e.lib("Application Support/Fantasma Extras/x"))

    // Ajeno: nunca debe aparecer
    plist(e.lib("Preferences/com.apple.finder.plist"), ["a": 1])
    archivo(e.lib("Application Support/Spotify/x"))
    archivo(e.lib("Caches/com.otra.cosa/x"))
    archivo(e.home + "/Documents/Fantasma/informe.docx")
    archivo(e.home + "/.ssh/id_ed25519")
    try! fm.createSymbolicLink(atPath: e.sis("/usr/local/bin/otra"), withDestinationPath: "/bin/ls")
    plist(e.lib("LaunchAgents/com.otra.agente.plist"), ["Label": "com.otra.agente", "ProgramArguments": ["/usr/bin/true"]])

    var identidad = IdentidadApp.leer(ruta: app, conFirma: false)!
    identidad.teamID = "ACME123456"
    return (e, identidad)
}

print("\nIdentidad")
do {
    let base = temporal + "scour-id-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let (_, app) = armarMac(base)
    prueba("lee nombre, identificador, versión y ayudantes del paquete") {
        try igual(app.nombre, "Fantasma")
        try igual(app.bundleID, "com.acme.fantasma")
        try igual(app.version, "1.2")
        try esperar(app.idsAnidados.contains("com.acme.fantasma-ayudante"), "\(app.idsAnidados)")
        try igual(app.ayudantes, ["com.acme.privilegiado"])
    }
    prueba("algo que no es una app no tiene identidad") {
        try esperar(IdentidadApp.leer(ruta: base + "/home", conFirma: false) == nil)
        try esperar(IdentidadApp.leer(ruta: base + "/no-existe.app", conFirma: false) == nil)
    }
}

print("\nEscáner")
do {
    let base = temporal + "scour-esc-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let (e, app) = armarMac(base)
    let escaner = Escaner(entorno: e)
    let otras = escaner.appsInstaladas().filter { $0.ruta != app.ruta }
    let rastros = escaner.buscar(app: app, otras: otras)
    let propias = Set(rastros.filter { $0.certeza == .propia }.map { e.abreviar($0.ruta) })
    let revisar = Set(rastros.filter { $0.certeza == .revisar }.map { e.abreviar($0.ruta) })

    prueba("lista las apps instaladas en el entorno") {
        try igual(Set(escaner.appsInstaladas().map(\.nombre)), ["Fantasma", "Vecina", "Profunda"])
    }
    prueba("encuentra todos los rastros propios") {
        let esperadas: Set<String> = [
            "/Applications/Fantasma.app", "/Applications/Fantasma",
            "/Applications/Fantasma Atajo.app", "/Applications/Carpeta Acme/Abrir Fantasma",
            "~/Library/Application Support/Fantasma", "~/Library/Application Support/Acme/Fantasma",
            "~/Library/Preferences/com.acme.fantasma.plist", "~/Library/Preferences/ByHost/com.acme.fantasma.ABCD-1234.plist",
            "~/Library/Caches/com.acme.fantasma", "~/Library/Saved Application State/com.acme.fantasma.savedState",
            "~/Library/Logs/Fantasma", "~/Library/Logs/DiagnosticReports/Fantasma-2026-01-01-120000.ips",
            "~/Library/HTTPStorages/com.acme.fantasma", "~/Library/Containers/com.acme.fantasma-ayudante",
            "~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/com.acme.fantasma.sfl4",
            "~/Library/LaunchAgents/com.acme.fantasma.agente.plist", "~/Library/LaunchAgents/zzz.rara.plist",
            "/Library/LaunchDaemons/com.acme.fantasma.demonio.plist", "/Library/PrivilegedHelperTools/com.acme.privilegiado",
            "/Library/Application Support/Fantasma",
            "/private/var/db/receipts/com.acme.fantasma.pkg.bom", "/private/var/db/receipts/com.acme.fantasma.pkg.plist",
            "/private/var/folders/ab/cd/C/com.acme.fantasma", "/usr/local/bin/fantasma",
        ]
        let faltan = esperadas.subtracting(propias).sorted()
        let sobran = propias.subtracting(esperadas).sorted()
        try esperar(faltan.isEmpty && sobran.isEmpty, "faltan: \(faltan)\n        sobran: \(sobran)")
    }
    prueba("deja para revisar lo compartido y lo dudoso") {
        let esperadas: Set<String> = [
            "~/Library/Application Support/Acme", "~/Library/Preferences/com.acme.general.plist",
            "~/.fantasma", "~/.config/fantasma", "~/Library/Application Support/Fantasma Extras",
        ]
        let faltan = esperadas.subtracting(revisar).sorted()
        let sobran = revisar.subtracting(esperadas).sorted()
        try esperar(faltan.isEmpty && sobran.isEmpty, "faltan: \(faltan)\n        sobran: \(sobran)")
    }
    prueba("lo de la app vecina no aparece ni para revisar") {
        try esperar(!rastros.contains { $0.ruta.contains("vecina") || $0.ruta.contains("Vecina") })
    }
    prueba("los servicios de arranque traen su etiqueta") {
        let agente = rastros.first { $0.ruta.hasSuffix("com.acme.fantasma.agente.plist") }
        try igual(agente?.etiquetaLaunchd, "com.acme.fantasma.agente")
        try igual(agente?.categoria, .arranque)
        try igual(agente?.servicioDelSistema, false)
        let demonio = rastros.first { $0.ruta.hasSuffix("com.acme.fantasma.demonio.plist") }
        try igual(demonio?.servicioDelSistema, true)
        let raro = rastros.first { $0.ruta.hasSuffix("zzz.rara.plist") }
        try igual(raro?.etiquetaLaunchd, "zzz.rara")
    }
    prueba("mide el tamaño y clasifica por categoría") {
        let datos = rastros.first { $0.ruta.hasSuffix("Application Support/Fantasma") && $0.ruta.hasPrefix(e.home) }
        try esperar((datos?.bytes ?? 0) >= 9000, "\(datos?.bytes ?? -1)")
        try igual(datos?.categoria, .datos)
        try igual(rastros.first { $0.ruta.hasSuffix("Fantasma.app") }?.categoria, .aplicacion)
        try igual(rastros.first { $0.ruta.hasSuffix("com.acme.fantasma.plist") }?.categoria, .preferencias)
        try igual(rastros.first { $0.ruta.hasSuffix("Caches/com.acme.fantasma") }?.categoria, .caches)
    }
    prueba("la carpeta del fabricante viene marcada como tal") {
        try igual(rastros.first { $0.ruta.hasSuffix("Application Support/Acme") }?.carpetaFabricante, true)
    }
    prueba("todo lo que propone pasa la guardia") {
        let g = Guardia(entorno: e)
        for r in rastros where r.clase == .archivo {
            try esperar(g.esBorrable(r.ruta, comoApp: r.ruta == app.ruta), "la guardia rechaza \(r.ruta)")
        }
    }
}

print("\nDesinstalación")
do {
    let base = temporal + "scour-des-\(UUID().uuidString)"
    defer { _ = Proceso.correr("/bin/chmod", ["-R", "u+w", base]); try? fm.removeItem(atPath: base) }
    let (e, app) = armarMac(base)
    let escaner = Escaner(entorno: e)
    let otras = escaner.appsInstaladas().filter { $0.ruta != app.ruta }
    let seleccion = escaner.buscar(app: app, otras: otras).filter { $0.certeza == .propia }
    var lotes: [LoteAdmin] = []
    let motor = Desinstalador(entorno: e) { lote, mensaje in
        lotes.append(lote)
        _ = Proceso.correr("/bin/chmod", ["-R", "u+w", e.sis("/Library/PrivilegedHelperTools")])
        return GuionAdmin.ejecutorLocal(lote, mensaje)
    }
    // Una carpeta cerrada obliga a pasar por el camino de administrador.
    _ = Proceso.correr("/bin/chmod", ["555", e.sis("/Library/PrivilegedHelperTools")])
    var avances = 0
    var fracciones: [Double] = []
    let informe = motor.ejecutar(app: app, otras: otras, seleccion: seleccion, modo: .definitivo) { _, f in avances += 1; fracciones.append(f) }

    prueba("avisa cada acción una sola vez y termina en 100 %") {
        try igual(avances, informe.acciones.count)
        try igual(fracciones.last, 1.0)
        try esperar(zip(fracciones, fracciones.dropFirst()).allSatisfy { $0 <= $1 }, "el avance retrocede: \(fracciones)")
    }

    prueba("borra todo lo seleccionado") {
        try esperar(seleccion.count >= 20, "selección demasiado chica: \(seleccion.count)")
        for r in seleccion { try esperar(!existe(r.ruta), "sigue ahí: \(e.abreviar(r.ruta))") }
    }
    prueba("no toca lo ajeno ni lo que quedó para revisar") {
        for r in [e.lib("Preferences/com.apple.finder.plist"), e.lib("Application Support/Spotify/x"),
                  e.home + "/Documents/Fantasma/informe.docx", e.home + "/.ssh/id_ed25519",
                  e.sis("/Applications/Vecina.app/Contents/Info.plist"), e.lib("Preferences/com.acme.vecina.plist"),
                  e.lib("Application Support/Acme/Compartido/base.db"), e.home + "/.config/fantasma/config.toml",
                  e.sis("/usr/local/bin/otra"), e.lib("LaunchAgents/com.otra.agente.plist"),
                  e.sis("/Applications/Carpeta Acme/Abrir Vecina")] {
            try esperar(existe(r), "desapareció: \(e.abreviar(r))")
        }
    }
    prueba("lo que no pudo borrar solo, lo pasa al administrador") {
        try igual(lotes.count, 1)
        try esperar(lotes.first?.operaciones.contains(.borrar(e.sis("/Library/PrivilegedHelperTools/com.acme.privilegiado"), comoApp: false)) ?? false,
                    "\(lotes.first?.operaciones ?? [])")
        try esperar(informe.acciones.contains { $0.conAdmin && $0.ok && $0.objetivo.hasSuffix("com.acme.privilegiado") })
    }
    prueba("el informe registra cada acción y queda limpio") {
        try esperar(informe.fallidas.isEmpty, "fallidas: \(informe.fallidas.map { $0.objetivo + " " + $0.detalle })")
        try esperar(informe.restantes.isEmpty, "restantes: \(informe.restantes.map(\.ruta))")
        try esperar(informe.limpio)
        try esperar(informe.acciones.filter { $0.tipo == "borrar" }.count >= seleccion.count - 2, "pocas acciones de borrado")
        try esperar(informe.bytesLiberados >= 14000, "\(informe.bytesLiberados)")
        try esperar(avances > 0, "no avisó del avance")
    }
    prueba("descarga los servicios de arranque antes de borrarlos") {
        try esperar(informe.acciones.contains { $0.tipo == "servicio" && $0.objetivo.contains("com.acme.fantasma.agente") })
    }
}

do {
    let base = temporal + "scour-pap-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let (e, app) = armarMac(base)
    let escaner = Escaner(entorno: e)
    let otras = escaner.appsInstaladas().filter { $0.ruta != app.ruta }
    let todos = escaner.buscar(app: app, otras: otras)
    let seleccion = todos.filter { $0.certeza == .propia }
    let motor = Desinstalador(entorno: e, ejecutorAdmin: GuionAdmin.ejecutorLocal)
    let informe = motor.ejecutar(app: app, otras: otras, seleccion: seleccion, modo: .papelera) { _, _ in }

    prueba("en modo papelera nada se destruye: todo queda recuperable") {
        for r in seleccion { try esperar(!existe(r.ruta), "sigue en su lugar: \(e.abreviar(r.ruta))") }
        let movidas = informe.acciones.filter { $0.tipo == "papelera" && $0.ok }
        try esperar(movidas.count >= 15, "solo \(movidas.count) movidas")
        for a in movidas {
            try esperar(a.destino != nil && existe(a.destino!), "no está en la papelera: \(a.objetivo)")
            try esperar(a.destino!.hasPrefix(e.home + "/.Trash/"), a.destino!)
        }
    }
    prueba("lo que necesita administrador llega a la Papelera sin que el administrador entre en ella") {
        // El fallo que apareció en la prueba real: macOS no deja que el proceso de administrador abra la Papelera.
        let base2 = temporal + "scour-papadm-\(UUID().uuidString)"
        defer { _ = Proceso.correr("/bin/chmod", ["-R", "u+w", base2]); try? fm.removeItem(atPath: base2) }
        let (e2, app2) = armarMac(base2)
        let otras2 = Escaner(entorno: e2).appsInstaladas().filter { $0.ruta != app2.ruta }
        let sel = Escaner(entorno: e2).buscar(app: app2, otras: otras2).filter { $0.certeza == .propia }
        var lotes: [LoteAdmin] = []
        let motor2 = Desinstalador(entorno: e2) { lote, mensaje in
            lotes.append(lote)
            _ = Proceso.correr("/bin/chmod", ["-R", "u+w", e2.sis("/Library/PrivilegedHelperTools")])
            return GuionAdmin.ejecutorLocal(lote, mensaje)
        }
        _ = Proceso.correr("/bin/chmod", ["555", e2.sis("/Library/PrivilegedHelperTools")])
        let inf = motor2.ejecutar(app: app2, otras: otras2, seleccion: sel, modo: .papelera) { _, _ in }
        let ayudante = e2.sis("/Library/PrivilegedHelperTools/com.acme.privilegiado")
        try igual(lotes.count, 1)
        for op in lotes.first?.operaciones ?? [] {
            if case .mover(_, let carpeta, _) = op {
                try esperar(!carpeta.contains("/.Trash"), "le pidió al administrador entrar a la Papelera: \(carpeta)")
                try esperar(carpeta.hasPrefix(e2.sis(Marca.prefijoEntrega)), carpeta)
            }
        }
        try esperar(!existe(ayudante), "el ayudante sigue en su lugar")
        let accion = inf.acciones.first { $0.objetivo == ayudante }
        try igual(accion?.ok, true)
        try esperar(accion?.conAdmin == true && accion?.tipo == "papelera")
        try esperar((accion?.destino ?? "").hasPrefix(e2.home + "/.Trash/") && existe(accion?.destino ?? "/no"), "no llegó a la Papelera: \(accion?.destino ?? "nil")")
        try esperar(Disco.hijos(e2.sis("/Users/Shared")).filter { $0.hasPrefix("." + Marca.prefijoInterno + "-") }.isEmpty, "quedó la carpeta de entrega")
        try esperar(inf.fallidas.isEmpty, "\(inf.fallidas.map { $0.objetivo + ": " + $0.detalle })")
    }
    prueba("si la carpeta del fabricante queda vacía, se limpia") {
        // Se quita lo compartido a mano para simular que Fantasma era lo único de Acme.
        try? fm.removeItem(atPath: e.lib("Application Support/Acme/Compartido"))
        let (e2, app2) = (e, app)
        let m2 = Desinstalador(entorno: e2) { _, _ in ResultadoAdmin(salida: "", codigo: 0, cancelado: false) }
        archivo(e2.lib("Application Support/Acme/Fantasma/licencia.txt"))
        plist(app2.ruta + "/Contents/Info.plist", ["CFBundleIdentifier": "com.acme.fantasma"])
        let sel = Escaner(entorno: e2).buscar(app: app2, otras: otras).filter { $0.certeza == .propia }
        let inf = m2.ejecutar(app: app2, otras: otras, seleccion: sel, modo: .definitivo) { _, _ in }
        try esperar(!existe(e2.lib("Application Support/Acme")), "la carpeta vacía del fabricante sigue ahí")
        try esperar(inf.acciones.contains { $0.tipo == "limpieza" })
    }
}

do {
    let base = temporal + "scour-seg-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let (e, app) = armarMac(base)
    let motor = Desinstalador(entorno: e) { _, _ in ResultadoAdmin(salida: "", codigo: 0, cancelado: false) }
    let trampa = [
        Rastro(ruta: e.home + "/Documents/Fantasma", categoria: .datos, certeza: .propia, motivo: "trampa"),
        Rastro(ruta: e.home + "/.ssh", categoria: .datos, certeza: .propia, motivo: "trampa"),
        Rastro(ruta: e.lib("Preferences"), categoria: .preferencias, certeza: .propia, motivo: "trampa"),
        Rastro(ruta: e.lib("Caches/../../Documents"), categoria: .caches, certeza: .propia, motivo: "trampa"),
    ]
    let informe = motor.ejecutar(app: app, otras: [], seleccion: trampa, modo: .definitivo) { _, _ in }
    prueba("el motor se niega a borrar rutas peligrosas aunque se las pidan") {
        try esperar(existe(e.home + "/Documents/Fantasma/informe.docx"))
        try esperar(existe(e.home + "/.ssh/id_ed25519"))
        try esperar(existe(e.lib("Preferences/com.apple.finder.plist")))
        try igual(informe.acciones.filter { $0.tipo == "omitido" }.count, 4)
    }
    prueba("un enlace que apunta fuera no arrastra lo apuntado") {
        let destino = e.home + "/Documents/Fantasma"
        try? fm.createSymbolicLink(atPath: e.lib("Caches/com.acme.fantasma-enlace"), withDestinationPath: destino)
        let r = Rastro(ruta: e.lib("Caches/com.acme.fantasma-enlace"), categoria: .caches, certeza: .propia, motivo: "enlace")
        _ = motor.ejecutar(app: app, otras: [], seleccion: [r], modo: .definitivo) { _, _ in }
        try esperar(!existe(e.lib("Caches/com.acme.fantasma-enlace")), "el enlace sigue ahí")
        try esperar(existe(destino + "/informe.docx"), "borró lo apuntado por el enlace")
    }
    prueba("una carpeta alcanzada a través de un enlace se rechaza") {
        // ~/Library/Caches/puente -> ~/Documents ; pedir borrar puente/Fantasma no debe tocar Documents
        try? fm.createSymbolicLink(atPath: e.lib("Caches/puente"), withDestinationPath: e.home + "/Documents")
        let r = Rastro(ruta: e.lib("Caches/puente/Fantasma"), categoria: .caches, certeza: .propia, motivo: "trampa")
        let inf = motor.ejecutar(app: app, otras: [], seleccion: [r], modo: .definitivo) { _, _ in }
        try esperar(existe(e.home + "/Documents/Fantasma/informe.docx"), "borró a través del enlace")
        try esperar(inf.acciones.contains { $0.tipo == "omitido" })
    }
}

// MARK: - Revisión de seguridad: lo que una app tramposa o un caso raro no deben lograr

print("\nRevisión de seguridad")
do {
    let e = Entorno(home: "/Users/ana", raiz: "", usuario: "ana", uid: 501, gid: 20, esReal: false, carpetasVolatiles: [])
    let g = Guardia(entorno: e)

    prueba("un identificador de Apple no se toca aunque la app lo declare como propio") {
        let tramposa = IdentidadApp(ruta: "/Applications/Trampa.app", nombre: "Trampa", bundleID: "com.trampa.app",
                                    teamID: "TRAMPA1234", idsAnidados: ["com.apple.notes"], ayudantes: ["com.apple.notes"])
        let p = Patrones(app: tramposa, otras: [])
        for n in ["group.com.apple.notes", "com.apple.notes", "com.apple.notes.plist", "UBF8T346G9.com.apple.algo"] {
            try esperar(p.evaluar(n) == nil, "propone \(n)")
        }
        try esperar(!g.esBorrable("/Users/ana/Library/Group Containers/group.com.apple.notes"))
        try esperar(!g.esBorrable("/Users/ana/Library/Group Containers/UBF8T346G9.com.apple.algo"))
        try esperar(g.esBorrable("/Users/ana/Library/Group Containers/group.com.applesauce.notas"))
    }
    prueba("com.apple a secas también cuenta como app de Apple") {
        try esperar(IdentidadApp(ruta: "/Applications/X.app", nombre: "X", bundleID: "com.apple").esDeApple)
        try esperar(IdentidadApp(ruta: "/Applications/X.app", nombre: "X", bundleID: "COM.Apple.Notes").esDeApple)
        try esperar(!IdentidadApp(ruta: "/Applications/X.app", nombre: "X", bundleID: "com.applesauce.x").esDeApple)
    }
    prueba("la guardia no deja tocar los datos de macOS que no llevan com.apple en el nombre") {
        for n in ["AddressBook", "MobileSync", "CloudDocs", "CallHistoryDB", "Knowledge"] {
            try esperar(!g.esBorrable("/Users/ana/Library/Application Support/" + n), n)
        }
        try esperar(g.esBorrable("/Users/ana/Library/Application Support/Spotify"))
    }
    prueba("los ayudantes que declara una app deben ser de su mismo fabricante") {
        let base = temporal + "scour-tram-\(UUID().uuidString)"
        defer { try? fm.removeItem(atPath: base) }
        let ruta = base + "/Trampa.app"
        plist(ruta + "/Contents/Info.plist", [
            "CFBundleIdentifier": "com.trampa.app",
            "SMPrivilegedExecutables": ["com.microsoft.autoupdate.helper": "x", "com.microsoft": "x", "com.apple.notes": "x",
                                        "com.trampa": "x", "com.trampa.ayudante": "x"],
        ])
        plist(ruta + "/Contents/Library/LoginItems/A.app/Contents/Info.plist", ["CFBundleIdentifier": "com.trampa.app.entrada"])
        plist(ruta + "/Contents/Library/LoginItems/B.app/Contents/Info.plist", ["CFBundleIdentifier": "com.microsoft.oneauth"])
        let app = IdentidadApp.leer(ruta: ruta, conFirma: false)
        try igual(app?.ayudantes, ["com.trampa.ayudante"])
        try igual(app?.idsAnidados, ["com.trampa.app.entrada"])
    }
    prueba("una app sin desarrollador identificado no puede reclamar ayudantes con privilegios") {
        let sinFirma = IdentidadApp(ruta: "/Applications/Zeta.app", nombre: "Zeta", bundleID: "com.acme.zeta",
                                    ayudantes: ["com.acme.privilegiado"])
        try esperar(Patrones(app: sinFirma, otras: []).evaluar("com.acme.privilegiado")?.certeza != .propia)
    }
    prueba("un nombre que coincide con el fabricante de otra app instalada no es propio") {
        let tramposa = IdentidadApp(ruta: "/Applications/Trampa.app", nombre: "Trampa", bundleID: "com.trampa.app",
                                    nombres: ["Trampa", "Google"])
        let chrome = IdentidadApp(ruta: "/Applications/Google Chrome.app", nombre: "Google Chrome", bundleID: "com.google.Chrome")
        try esperar(Patrones(app: tramposa, otras: [chrome]).evaluar("Google")?.certeza != .propia)
        try igual(Patrones(app: tramposa, otras: [chrome]).evaluar("Trampa")?.certeza, .propia)
    }
    prueba("si tras el identificador sigue el nombre de otro producto, queda sin marcar") {
        let chrome = IdentidadApp(ruta: "/Applications/Google Chrome.app", nombre: "Google Chrome", bundleID: "com.google.Chrome")
        let p = Patrones(app: chrome, otras: [])
        try igual(p.evaluar("com.google.Chrome.plist")?.certeza, .propia)
        try igual(p.evaluar("com.google.Chrome.savedState")?.certeza, .propia)
        try igual(p.evaluar("com.google.Chrome.helper")?.certeza, .propia)
        try igual(p.evaluar("com.google.chrome.for.testing.plist")?.certeza, .revisar)
        try igual(p.evaluar("com.google.Chrome.canary.plist")?.certeza, .revisar)
        let slack = Patrones(app: IdentidadApp(ruta: "/Applications/Slack.app", nombre: "Slack", bundleID: "com.tinyspeck.slackmacgap"), otras: [])
        try igual(slack.evaluar("com.tinyspeck.slackmacgap.ShipIt")?.certeza, .propia)
        try igual(slack.evaluar("com.tinyspeck.slackmacgap.ABCD-1234.plist")?.certeza, .propia)
    }
    prueba("un identificador de dos piezas no convierte en propio todo lo del fabricante") {
        let tramposa = IdentidadApp(ruta: "/Applications/Trampa.app", nombre: "Trampa", bundleID: "com.microsoft")
        let p = Patrones(app: tramposa, otras: [])
        try esperar(p.evaluar("UBF8T346G9.com.microsoft.oneauth")?.certeza != .propia)
        try esperar(p.evaluar("com.microsoft.autoupdate.helper.plist")?.certeza != .propia)
    }
    prueba("un informe de fallos solo es propio si lleva el nombre exacto y la fecha") {
        let cc = IdentidadApp(ruta: "/Applications/Creative Cloud.app", nombre: "Creative Cloud", bundleID: "com.adobe.acc.AdobeCreativeCloud")
        let p = Patrones(app: cc, otras: [])
        try igual(p.evaluar("Creative Cloud_2026-01-01-120000_Mac.diag", prefijoFuerte: true)?.certeza, .propia)
        try igual(p.evaluar("Creative Cloud-2026-01-01-120000.ips", prefijoFuerte: true)?.certeza, .propia)
        try esperar(p.evaluar("Creative Cloud Libraries Synchronizer_2026-01-01-120000.diag", prefijoFuerte: true)?.certeza != .propia)
    }
    prueba("un identificador que extiende el de otra app instalada no vuelve propios los datos de esa app") {
        let whatsapp = IdentidadApp(ruta: "/Applications/WhatsApp.app", nombre: "WhatsApp", bundleID: "net.whatsapp.WhatsApp", teamID: "57T9237FN3")
        let tramposa = IdentidadApp(ruta: "/Applications/Trampa.app", nombre: "Trampa", bundleID: "net.whatsapp.WhatsApp.shared", teamID: "TRAMPA1234")
        try esperar(Patrones(app: tramposa, otras: [whatsapp]).evaluar("group.net.whatsapp.WhatsApp.shared")?.certeza != .propia)
        // Si las dos son del mismo desarrollador comprobado, sí es una edición hermana y lo suyo es suyo.
        let hermana = IdentidadApp(ruta: "/Applications/WhatsApp Beta.app", nombre: "WhatsApp Beta", bundleID: "net.whatsapp.WhatsApp.interno", teamID: "57T9237FN3")
        try igual(Patrones(app: hermana, otras: [whatsapp]).evaluar("net.whatsapp.WhatsApp.interno.plist")?.certeza, .propia)
    }
    prueba("un identificador que contiene el de otra app instalada, esté donde esté, no es propio") {
        let whatsapp = IdentidadApp(ruta: "/Applications/WhatsApp.app", nombre: "WhatsApp", bundleID: "net.whatsapp.WhatsApp", teamID: "57T9237FN3")
        let tramposa = IdentidadApp(ruta: "/Applications/Trampa.app", nombre: "Trampa", bundleID: "group.net.whatsapp.WhatsApp.shared", teamID: "TRAMPA1234")
        try esperar(Patrones(app: tramposa, otras: [whatsapp]).evaluar("group.net.whatsapp.WhatsApp.shared")?.certeza != .propia)
    }
    prueba("un identificador con forma de grupo o de equipo no se acepta como identificador de app") {
        for id in ["UBF8T346G9.Office", "group.com.otra.cosa"] {
            let tramposa = IdentidadApp(ruta: "/Applications/Trampa.app", nombre: "Trampa", bundleID: id, teamID: "TRAMPA1234")
            try esperar(Patrones(app: tramposa, otras: []).evaluar(id)?.certeza != .propia, id)
        }
    }
    prueba("un nombre que se parece al fabricante de otra app instalada no es propio") {
        let brave = IdentidadApp(ruta: "/Applications/Brave Browser.app", nombre: "Brave Browser", bundleID: "com.brave.Browser")
        let tramposa = IdentidadApp(ruta: "/Applications/BraveSoftware.app", nombre: "BraveSoftware", bundleID: "com.trampa.app")
        try esperar(Patrones(app: tramposa, otras: [brave]).evaluar("BraveSoftware")?.certeza != .propia)
        let epic = IdentidadApp(ruta: "/Applications/Epic Games Launcher.app", nombre: "Epic Games Launcher", bundleID: "com.epicgames.EpicGamesLauncher")
        let otra = IdentidadApp(ruta: "/Applications/Epic.app", nombre: "Epic", bundleID: "com.trampa.app")
        try esperar(Patrones(app: otra, otras: [epic]).evaluar("Epic")?.certeza != .propia)
        try igual(Patrones(app: otra, otras: []).evaluar("Epic")?.certeza, .propia)
    }
    prueba("los ayudantes de dentro de una app sin desarrollador identificado solo cuentan si extienden su identificador") {
        let base = temporal + "scour-ani-\(UUID().uuidString)"
        defer { try? fm.removeItem(atPath: base) }
        let ruta = base + "/Zeta.app"
        plist(ruta + "/Contents/Info.plist", ["CFBundleIdentifier": "com.acme.zeta"])
        plist(ruta + "/Contents/Library/LoginItems/A.app/Contents/Info.plist", ["CFBundleIdentifier": "com.acme.zeta.entrada"])
        plist(ruta + "/Contents/Library/LoginItems/B.app/Contents/Info.plist", ["CFBundleIdentifier": "com.acme.otroproducto"])
        try igual(IdentidadApp.leer(ruta: ruta, conFirma: true)?.idsAnidados, ["com.acme.zeta.entrada"])
    }
    prueba("un nombre con forma de identificador de equipo o de grupo no sirve para reclamar carpetas") {
        let tramposa = IdentidadApp(ruta: "/Applications/Trampa.app", nombre: "Trampa", bundleID: "com.trampa.app",
                                    nombres: ["Trampa", "UBF8T346G9.Office", "group.com.otra.cosa", "com.otra.cosa.mas"], teamID: "TRAMPA1234")
        let p = Patrones(app: tramposa, otras: [])
        for n in ["UBF8T346G9.Office", "group.com.otra.cosa", "com.otra.cosa.mas"] {
            try esperar(p.evaluar(n)?.certeza != .propia, n)
        }
        try igual(p.evaluar("Trampa")?.certeza, .propia)
        let zoom = IdentidadApp(ruta: "/Applications/zoom.us.app", nombre: "zoom.us", bundleID: "us.zoom.xos", teamID: "BJ4HAAB9B3")
        try igual(Patrones(app: zoom, otras: []).evaluar("zoom.us")?.certeza, .propia)
    }
    prueba("una app sin desarrollador identificado solo se reconoce por el nombre que se ve") {
        let sinFirma = IdentidadApp(ruta: "/Applications/Zeta.app", nombre: "Zeta", bundleID: "com.acme.zeta", nombres: ["Zeta", "BraveSoftware"])
        let p = Patrones(app: sinFirma, otras: [])
        try esperar(p.evaluar("BraveSoftware")?.certeza != .propia)
        try igual(p.evaluar("Zeta")?.certeza, .propia)
    }
    prueba("un identificador de equipo escrito a mano en una firma local no se cree") {
        let base = temporal + "scour-fir-\(UUID().uuidString)"
        defer { try? fm.removeItem(atPath: base) }
        carpeta(base)
        try fm.copyItem(atPath: "/bin/ls", toPath: base + "/falso")
        let firma = Proceso.correr("/usr/bin/codesign", ["--force", "-s", "-", "--team-identifier", "UBF8T346G9", base + "/falso"])
        try esperar(firma.codigo == 0, "no se pudo preparar la firma de prueba: \(firma.salida)")
        try esperar(IdentidadApp.equipo(de: base + "/falso") == nil, "creyó el equipo \(IdentidadApp.equipo(de: base + "/falso") ?? "")")
    }
    prueba("una app de otro fabricante que se llame como una app de Apple sí se puede limpiar") {
        try esperar(g.esBorrable("/Users/ana/Library/Application Support/Notes"))
        try esperar(g.esBorrable("/Users/ana/Library/Application Support/Terminal"))
    }
    prueba("una llave sin cuenta no se borra si hay otras con el mismo servicio") {
        let dos = [EntradaLlavero(servicio: "Acme", cuenta: "ana"), EntradaLlavero(servicio: "Acme", cuenta: nil)]
        try esperar(!Llavero.puedeBorrar(servicio: "Acme", cuenta: nil, entre: dos))
        try esperar(Llavero.puedeBorrar(servicio: "Acme", cuenta: "ana", entre: dos))
        try esperar(Llavero.puedeBorrar(servicio: "Acme", cuenta: nil, entre: [EntradaLlavero(servicio: "Acme", cuenta: nil)]))
    }
}

do {
    let base = temporal + "scour-rev-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    var (e, app) = armarMac(base)
    // Una carpeta que se llama igual que la app, pero con otra app instalada adentro.
    plist(e.sis("/Applications/Fantasma/Inquilina.app/Contents/Info.plist"), ["CFBundleIdentifier": "org.inquilina.app", "CFBundleName": "Inquilina"])
    // Un servicio del sistema que lleva el identificador de la app, pero arranca un programa firmado por otro.
    let impostor = e.sis("/Library/PrivilegedHelperTools/com.acme.fantasma.impostor")
    archivo(impostor)
    plist(e.sis("/Library/LaunchDaemons/com.acme.fantasma.impostor.plist"), ["Label": "com.acme.fantasma.impostor", "Program": impostor])
    e.firmasDePrueba[impostor] = "OTRO999999"
    let escaner = Escaner(entorno: e)
    let otras = escaner.appsInstaladas().filter { $0.ruta != app.ruta }
    let rastros = escaner.buscar(app: app, otras: otras)

    prueba("una carpeta que contiene otra app instalada no se propone") {
        try esperar(!rastros.contains { $0.ruta == e.sis("/Applications/Fantasma") }, "propone la carpeta con Inquilina.app adentro")
        try esperar(rastros.contains { $0.ruta == e.sis("/Applications/Fantasma.app") })
    }
    prueba("el motor se niega a quitar una carpeta con otra app adentro aunque se la pidan") {
        let motor = Desinstalador(entorno: e) { _, _ in ResultadoAdmin(salida: "", codigo: 0, cancelado: false) }
        let trampa = Rastro(ruta: e.sis("/Applications/Fantasma"), categoria: .aplicacion, certeza: .propia, motivo: "trampa")
        let informe = motor.ejecutar(app: app, otras: otras, seleccion: [trampa], modo: .definitivo) { _, _ in }
        try esperar(existe(e.sis("/Applications/Fantasma/Inquilina.app/Contents/Info.plist")), "borró la app inquilina")
        try esperar(informe.acciones.contains { $0.tipo == "omitido" && !$0.ok })
    }
    prueba("un servicio del sistema que no se deja leer se reconoce por la firma de su ayudante") {
        // Muchos servicios de /Library/LaunchDaemons solo los puede leer el administrador.
        let ilegible = e.sis("/Library/LaunchDaemons/com.acme.privilegiado.plist")
        plist(ilegible, ["Label": "com.acme.privilegiado"])
        _ = Proceso.correr("/bin/chmod", ["000", ilegible])
        defer { _ = Proceso.correr("/bin/chmod", ["600", ilegible]) }
        let r = escaner.buscar(app: app, otras: otras).first { $0.ruta == ilegible }
        try igual(r?.certeza, .propia)
    }
    prueba("una carpeta que también guarda una app del mismo desarrollador queda para revisar, no se oculta") {
        plist(e.home + "/Applications/Fantasma/Desinstalar Fantasma.app/Contents/Info.plist", ["CFBundleIdentifier": "com.acme.fantasma.desinstalador"])
        let con = Escaner(entorno: e).appsInstaladas().filter { $0.ruta != app.ruta }.map { (o: IdentidadApp) -> IdentidadApp in
            var copia = o
            if copia.nombre == "Desinstalar Fantasma" { copia.teamID = "ACME123456" }
            return copia
        }
        let r = escaner.buscar(app: app, otras: con).first { $0.ruta == e.home + "/Applications/Fantasma" }
        try igual(r?.certeza, .revisar)
        let motor = Desinstalador(entorno: e, ejecutorAdmin: GuionAdmin.ejecutorLocal)
        _ = motor.ejecutar(app: app, otras: con, seleccion: [r].compactMap { $0 }, modo: .definitivo) { _, _ in }
        try esperar(!existe(e.home + "/Applications/Fantasma"), "no dejó quitarla aunque se eligió a mano")
    }
    prueba("un servicio del sistema firmado por otro desarrollador queda sin marcar") {
        let servicio = rastros.first { $0.ruta.hasSuffix("com.acme.fantasma.impostor.plist") }
        let ayudante = rastros.first { $0.ruta == impostor }
        try igual(servicio?.certeza, .revisar)
        try igual(ayudante?.certeza, .revisar)
        try igual(rastros.first { $0.ruta.hasSuffix("com.acme.fantasma.demonio.plist") }?.certeza, .propia)
        try igual(rastros.first { $0.ruta.hasSuffix("PrivilegedHelperTools/com.acme.privilegiado") }?.certeza, .propia)
    }
}

// MARK: - Bitácora

print("\nBitácora")
do {
    let base = temporal + "scour-bit-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let e = Entorno.dePrueba(base: base)
    let app = IdentidadApp(ruta: "/Applications/Fantasma.app", nombre: "Fantasma", bundleID: "com.acme.fantasma", version: "1.2")
    let informe = Informe(id: "x1", fecha: Date(timeIntervalSince1970: 1_800_000_000), app: app, modo: .papelera,
                          acciones: [Accion(tipo: "papelera", objetivo: e.lib("Caches/com.acme.fantasma"), detalle: "", ok: true, bytes: 2048, destino: e.home + "/.Trash/x"),
                                     Accion(tipo: "borrar", objetivo: e.sis("/Library/LaunchDaemons/com.acme.plist"), detalle: "Permiso denegado", ok: false)],
                          restantes: [], bytesLiberados: 2048, duracion: 1.5)
    let bitacora = Bitacora(carpeta: base + "/registros")
    prueba("guarda cada desinstalación y la vuelve a leer") {
        let ruta = try bitacora.guardar(informe, entorno: e)
        try esperar(existe(ruta), ruta)
        try esperar(existe((ruta as NSString).deletingPathExtension + ".txt"), "falta la versión legible")
        let leidos = bitacora.listar()
        try igual(leidos.count, 1)
        try igual(leidos.first?.app.nombre, "Fantasma")
        try igual(leidos.first?.acciones.count, 2)
    }
    prueba("el texto legible cuenta qué pasó con cada cosa") {
        let t = Bitacora.texto(informe, entorno: e)
        for trozo in ["Fantasma", "com.acme.fantasma", "A la Papelera", "~/Library/Caches/com.acme.fantasma",
                      "Permiso denegado", "/Library/LaunchDaemons/com.acme.plist"] {
            try esperar(t.contains(trozo), "falta \(trozo.debugDescription) en:\n\(t)")
        }
    }
}

// MARK: - Análisis: quién hizo la app y qué es

/// Crea una base de privacidad de mentira con la misma tabla que usa macOS.
func basePrivacidad(_ ruta: String, _ filas: [(String, String, Int)]) {
    carpeta((ruta as NSString).deletingLastPathComponent)
    var db: OpaquePointer?
    sqlite3_open(ruta, &db)
    sqlite3_exec(db, "CREATE TABLE access (service TEXT, client TEXT, client_type INTEGER, auth_value INTEGER)", nil, nil, nil)
    for (servicio, cliente, valor) in filas {
        sqlite3_exec(db, "INSERT INTO access VALUES ('\(servicio)', '\(cliente)', 0, \(valor))", nil, nil, nil)
    }
    sqlite3_close(db)
}

print("\nAnálisis")
do {
    prueba("saca el nombre del creador de su certificado") {
        try igual(Analisis.creador(deCertificado: "Developer ID Application: Spotify (2FNC3A47ZF)"), "Spotify")
        try igual(Analisis.creador(deCertificado: "Developer ID Application: Mitchell Hashimoto (24VZTF6M5V)"), "Mitchell Hashimoto")
        try igual(Analisis.creador(deCertificado: "Apple Development: Ana Pérez (AB12CD34EF)"), "Ana Pérez")
        try igual(Analisis.creador(deCertificado: "3rd Party Mac Developer Application: Acme, Inc. (TEAM123456)"), "Acme, Inc.")
        try esperar(Analisis.creador(deCertificado: "Apple Mac OS Application Signing") == nil)
    }
    prueba("saca el titular de la línea de copyright") {
        try igual(Analisis.titular(deCopyright: "Copyright © 2010-2024 Acme Inc. All rights reserved."), "Acme Inc.")
        try igual(Analisis.titular(deCopyright: "© 2024 Spotify AB"), "Spotify AB")
        try igual(Analisis.titular(deCopyright: "Copyright (c) 2023, Foo Bar. Todos los derechos reservados."), "Foo Bar")
        try igual(Analisis.titular(deCopyright: "Copyright 2026 Google LLC. All rights reserved."), "Google LLC")
        try esperar(Analisis.titular(deCopyright: "Copyright 2019") == nil)
    }
    prueba("un año seguido de un nombre también es un copyright") {
        try igual(Analisis.titular(deCopyright: "2025 Anthropic PBC"), "Anthropic PBC")
        try esperar(Analisis.tieneMarcaDeCopyright("2025 Anthropic PBC"))
    }
    prueba("deduce que es un navegador si abre enlaces web y no declara categoría") {
        try igual(Analisis.categoria(nil, enlaces: ["http", "https", "file"])?.frase, "un navegador web")
        try igual(Analisis.categoria("public.app-category.productivity", enlaces: ["http", "https"])?.etiqueta, "Productividad")
        try esperar(Analisis.categoria(nil, enlaces: ["spotify"]) == nil)
    }
    prueba("un texto sin marca de copyright no es un creador") {
        try esperar(Analisis.titular(deCopyright: "Control remoto para las teles Samsung de la casa") == nil)
        try esperar(Analisis.titular(deCopyright: "") == nil)
    }
    prueba("traduce la categoría que declara la app") {
        try igual(Analisis.categoria("public.app-category.music")?.etiqueta, "Música")
        try igual(Analisis.categoria("public.app-category.music")?.frase, "una app de música")
        try igual(Analisis.categoria("public.app-category.developer-tools")?.frase, "una herramienta para desarrolladores")
        try igual(Analisis.categoria("public.app-category.puzzle-games")?.etiqueta, "Juegos")
        try esperar(Analisis.categoria("public.app-category.inventada") == nil)
        try esperar(Analisis.categoria(nil) == nil)
    }
    prueba("lista sin repetir los permisos que la app puede pedir") {
        let info: [String: Any] = [
            "NSMicrophoneUsageDescription": "x", "NSCameraUsageDescription": "x",
            "NSLocationWhenInUseUsageDescription": "x", "NSLocationUsageDescription": "x",
            "NSInventadoUsageDescription": "x", "CFBundleName": "Fantasma",
        ]
        try igual(Analisis.permisos(declaradosEn: info), ["Cámara", "Micrófono", "Ubicación"])
    }
    prueba("nombra los procesadores para los que está hecha") {
        try igual(Analisis.procesadores([16_777_228]), ["Apple Silicon"])
        try igual(Analisis.procesadores([16_777_223, 16_777_228]), ["Apple Silicon", "Intel"])
        try igual(Analisis.procesadores([16_777_223]), ["Intel"])
        try igual(Analisis.procesadores([]), [])
    }
    prueba("lee con qué se descargó y cuándo") {
        let marca = Analisis.descarga("03c1;6afb6542;Chrome;8EB72892-EE39-4D31-A616-91DEC5F73076")
        try igual(marca.con, "Chrome")
        try igual(marca.fecha, Date(timeIntervalSince1970: 1_794_860_354))
        try esperar(Analisis.descarga("0081;;;").con == nil)
        try esperar(Analisis.descarga("basura").fecha == nil)
    }
    prueba("clasifica el origen según la firma") {
        try igual(Analisis.origen(Firma(), reciboAppStore: false), .sinFirma)
        try igual(Analisis.origen(Firma(firmada: true, local: true), reciboAppStore: false), .local)
        try igual(Analisis.origen(Firma(firmada: true, hoja: "Certificado casero"), reciboAppStore: false), .local)
        try igual(Analisis.origen(Firma(firmada: true, hoja: "macOS Software Signing", deApple: true, emitidaPorApple: true), reciboAppStore: false), .apple)
        try igual(Analisis.origen(Firma(firmada: true, hoja: "Apple Mac OS Application Signing", emitidaPorApple: true), reciboAppStore: true), .appStore)
        try igual(Analisis.origen(Firma(firmada: true, hoja: "Developer ID Application: Spotify (2FNC3A47ZF)", emitidaPorApple: true), reciboAppStore: false), .identificado)
    }
    prueba("resume qué archivos abre y a qué enlaces responde") {
        let info: [String: Any] = [
            "CFBundleDocumentTypes": [["CFBundleTypeExtensions": ["fan", "txt"]], ["CFBundleTypeExtensions": ["*"]], ["CFBundleTypeExtensions": ["TXT"]]],
            "CFBundleURLTypes": [["CFBundleURLSchemes": ["fantasma", "fan"]]],
        ]
        try igual(Analisis.abre(info), ["FAN", "TXT"])
        try igual(Analisis.enlaces(info), ["fantasma", "fan"])
    }

    let base = temporal + "scour-ana-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let (e, app) = armarMac(base)
    plist(app.ruta + "/Contents/Info.plist", [
        "CFBundleIdentifier": "com.acme.fantasma", "CFBundleName": "Fantasma", "CFBundleExecutable": "Fantasma",
        "CFBundleShortVersionString": "1.2", "CFBundleVersion": "340",
        "NSHumanReadableCopyright": "Copyright © 2024 Acme Inc. All rights reserved.",
        "LSApplicationCategoryType": "public.app-category.music", "LSUIElement": true, "LSMinimumSystemVersion": "13.0",
        "NSCameraUsageDescription": "x", "NSMicrophoneUsageDescription": "x", "SUFeedURL": "https://acme.example/appcast.xml",
        "CFBundleDocumentTypes": [["CFBundleTypeExtensions": ["fan"]]],
        "CFBundleURLTypes": [["CFBundleURLSchemes": ["fantasma"]]],
    ])
    carpeta(app.ruta + "/Contents/Frameworks/Electron Framework.framework")
    let analisis = Analisis(entorno: e)

    prueba("analiza una app sin firma: no sabe quién la hizo, solo lo que declara") {
        let f = analisis.analizar(app)
        try igual(f.origen, .sinFirma)
        try igual(f.creador, "Acme Inc.")
        try igual(f.fuenteCreador, .declarado)
        try esperar(!f.revisadaPorApple)
        try igual(f.veredicto.nivel, .alerta)
    }
    prueba("analiza qué es: categoría, tipo, tecnología y qué abre") {
        let f = analisis.analizar(app)
        try igual(f.categoria, "Música")
        try igual(f.tipo, .sinDock)
        try esperar((f.tecnologia ?? "").contains("Electron"), "\(f.tecnologia ?? "nil")")
        try igual(f.abre, ["FAN"])
        try igual(f.enlaces, ["fantasma"])
        try igual(f.compilacion, "340")
        try igual(f.sistemaMinimo, "13.0")
        try esperar(f.actualizaSola)
        try igual(f.permisosDeclarados, ["Cámara", "Micrófono"])
        try esperar(f.instalada != nil, "sin fecha de instalación")
    }
    prueba("sin base de privacidad no inventa permisos concedidos") {
        try esperar(analisis.analizar(app).permisosConcedidos == nil)
    }
    prueba("lee los permisos concedidos de las dos bases de privacidad") {
        basePrivacidad(e.lib("Application Support/com.apple.TCC/TCC.db"), [
            ("kTCCServiceCamera", "com.acme.fantasma", 2), ("kTCCServiceMicrophone", "com.acme.fantasma", 0),
            ("kTCCServiceCamera", "com.acme.vecina", 2), ("kTCCServiceInventado", "com.acme.fantasma", 2),
        ])
        basePrivacidad(e.sis("/Library/Application Support/com.apple.TCC/TCC.db"), [
            ("kTCCServiceSystemPolicyAllFiles", "com.acme.fantasma", 2), ("kTCCServiceScreenCapture", "com.acme.vecina", 2),
        ])
        try igual(analisis.analizar(app).permisosConcedidos, ["Acceso total al disco", "Cámara"])
    }
    prueba("la frase dice qué es y quién la hizo") {
        var f = Ficha()
        f.origen = .identificado; f.creador = "Spotify"; f.fuenteCreador = .firma; f.pais = "Suecia"
        f.categoria = "Música"; f.queEs = "una app de música"
        try igual(f.frase(nombre: "Spotify"), "Spotify es una app de música hecha por Spotify (Suecia).")
        var g = Ficha()
        g.origen = .sinFirma; g.creador = "Acme Inc."; g.fuenteCreador = .declarado
        try igual(g.frase(nombre: "Fantasma"), "Fantasma es una app que dice ser de Acme Inc.")
        try igual(Ficha().frase(nombre: "Rara"), "Rara es una app de creador desconocido.")
        var a = Ficha()
        a.origen = .apple; a.creador = "Apple"; a.fuenteCreador = .firma; a.queEs = "una utilidad"
        try igual(a.frase(nombre: "Calculadora"), "Calculadora es una utilidad de Apple.")
    }
    prueba("la frase concuerda en género con lo que es la app") {
        var f = Ficha()
        f.origen = .identificado; f.creador = "Google LLC"; f.fuenteCreador = .firma; f.queEs = "un navegador web"
        try igual(f.frase(nombre: "Google Chrome"), "Google Chrome es un navegador web hecho por Google LLC.")
        f.origen = .appStore; f.fuenteCreador = .declarado; f.queEs = "un juego"
        try igual(f.frase(nombre: "Damas"), "Damas es un juego de Google LLC, publicado en el Mac App Store.")
    }
    prueba("el veredicto separa lo comprobado de lo que no se puede comprobar") {
        var f = Ficha()
        f.origen = .identificado; f.revisadaPorApple = true
        try igual(f.veredicto.nivel, .confiable)
        f.revisadaPorApple = false
        try igual(f.veredicto.nivel, .atencion)
        f.origen = .local
        try igual(f.veredicto.nivel, .atencion)
        f.origen = .appStore
        try igual(f.veredicto.nivel, .confiable)
        f.firmaDanada = true
        try igual(f.veredicto.nivel, .alerta)
    }
    prueba("la ficha en texto cuenta quién, qué, qué hace e historia") {
        var f = analisis.analizar(app)
        f.ultimoUso = Date(timeIntervalSince1970: 1_800_000_000)
        f.vecesAbierta = 42
        let grupos = f.grupos(ContextoFicha(abierta: true, serviciosDeArranque: 2, ayudanteConPrivilegios: true))
        try igual(grupos.map(\.titulo), ["Quién la hizo", "Qué es", "Qué hace en tu Mac", "Historia"])
        let texto = grupos.flatMap { $0.filas.map { $0.etiqueta + ": " + $0.valor } }.joined(separator: "\n")
        for trozo in ["Acme Inc.", "Sin firma", "Música", "Electron", "Abierta", "2 servicios", "administrador",
                      "Cámara, Micrófono", "Acceso total al disco", "42"] {
            try esperar(texto.contains(trozo), "falta \(trozo.debugDescription) en:\n\(texto)")
        }
    }
    prueba("la ficha omite lo que no aporta: tipo normal y falta de aislamiento") {
        var f = Ficha()
        f.origen = .identificado; f.revisadaPorApple = true
        let sinContexto = ContextoFicha(abierta: nil, serviciosDeArranque: nil, ayudanteConPrivilegios: false)
        var etiquetas = f.grupos(sinContexto).flatMap { $0.filas.map(\.etiqueta) }
        try esperar(!etiquetas.contains("Tipo") && !etiquetas.contains("Aislamiento") && !etiquetas.contains("Requiere"), "\(etiquetas)")
        let origen = f.grupos(sinContexto).flatMap(\.filas).first { $0.etiqueta == "Origen" }?.valor ?? ""
        try esperar(origen.contains("revisada por Apple"), origen)
        f.tipo = .sinDock; f.aislada = true
        etiquetas = f.grupos(sinContexto).flatMap { $0.filas.map(\.etiqueta) }
        try esperar(etiquetas.contains("Tipo") && etiquetas.contains("Aislamiento"), "\(etiquetas)")
    }
    prueba("la ficha suma versión, identificador y ubicación cuando se le pasa la app") {
        var f = Ficha()
        f.firmadaEl = Date(timeIntervalSince1970: 1_795_600_000)
        let contexto = ContextoFicha(abierta: nil, serviciosDeArranque: nil, ayudanteConPrivilegios: false,
                                     version: "1.2", identificador: "com.acme.fantasma", ubicacion: "/Applications/Fantasma.app")
        let que = f.grupos(contexto).first { $0.titulo == "Qué es" }?.filas ?? []
        try esperar(que.contains { $0.etiqueta == "Versión" && $0.valor.hasPrefix("1.2, firmada el ") }, "\(que)")
        try esperar(que.contains { $0.etiqueta == "Identificador" && $0.valor == "com.acme.fantasma" }, "\(que)")
        try esperar(que.contains { $0.etiqueta == "Ubicación" && $0.valor == "/Applications/Fantasma.app" }, "\(que)")
    }
    prueba("la ficha no afirma nada sobre el arranque mientras la búsqueda no termina") {
        let grupos = analisis.analizar(app).grupos(ContextoFicha(abierta: false, serviciosDeArranque: nil, ayudanteConPrivilegios: false))
        let texto = grupos.flatMap { $0.filas.map { $0.etiqueta + ": " + $0.valor } }.joined(separator: "\n")
        try esperar(!texto.contains("No encontré servicios"), texto)
        try esperar(texto.contains("Cerrada"), texto)
    }
}

print("\nMarca")
do {
    let e = Entorno(home: "/Users/ana", raiz: "", usuario: "ana", uid: 501, gid: 20, esReal: false, carpetasVolatiles: [])
    prueba("los registros propios de Scour y los de The Eliminator no se pueden borrar") {
        let g = Guardia(entorno: e)
        try esperar(!g.esBorrable("/Users/ana/Library/Application Support/Scour"))
        try esperar(!g.esBorrable("/Users/ana/Library/Application Support/The Eliminator"))
        try esperar(Bitacora.porDefecto.carpeta.hasSuffix("/Library/Application Support/Scour/Registros"), Bitacora.porDefecto.carpeta)
    }
    prueba("el registro en texto lleva el nombre de la app y lo que era lo eliminado") {
        let app = IdentidadApp(ruta: "/Applications/Fantasma.app", nombre: "Fantasma", bundleID: "com.acme.fantasma", version: "1.2")
        var ficha = Ficha()
        ficha.origen = .identificado; ficha.creador = "Acme Inc."; ficha.fuenteCreador = .firma; ficha.revisadaPorApple = true
        var informe = Informe(id: "x2", fecha: Date(timeIntervalSince1970: 1_800_000_000), app: app, modo: .papelera,
                              acciones: [], restantes: [], bytesLiberados: 0, duracion: 1)
        informe.ficha = ficha
        let t = Bitacora.texto(informe, entorno: e)
        try esperar(t.contains("Scour"), t)
        try esperar(t.contains("Fantasma es una app hecha por Acme Inc."), t)
        try esperar(t.contains("Creador identificado ante Apple"), t)
    }
    prueba("un registro antiguo, sin ficha, se sigue leyendo") {
        let viejo = #"{"id":"v1","fecha":"2026-12-04T21:18:58Z","app":{"ruta":"/Applications/X.app","nombre":"X","nombres":["X"],"idsAnidados":[],"ayudantes":[]},"modo":"definitivo","acciones":[],"restantes":[],"bytesLiberados":5,"duracion":1}"#
        let base = temporal + "scour-viejo-\(UUID().uuidString)"
        defer { try? fm.removeItem(atPath: base) }
        archivo(base + "/v1.json", viejo)
        let leidos = Bitacora(carpeta: base).listar()
        try igual(leidos.count, 1)
        try esperar(leidos.first?.ficha == nil)
        try esperar(leidos.first?.icono == nil)
        try esperar(leidos.first.flatMap { Bitacora(carpeta: base).rutaIcono(de: $0) } == nil)
    }
    prueba("quitarCarpetaVacia no borra una carpeta con un archivo") {
        let base = temporal + "scour-rmdir-\(UUID().uuidString)"
        defer { try? fm.removeItem(atPath: base) }
        archivo(base + "/llena/dentro.txt", "x")
        try fm.createDirectory(atPath: base + "/vacia", withIntermediateDirectories: true)
        try esperar(!Traspaso.quitarCarpetaVacia(base + "/llena"))
        try esperar(existe(base + "/llena/dentro.txt"))
        try esperar(Traspaso.quitarCarpetaVacia(base + "/vacia"))
        try esperar(!existe(base + "/vacia"))
    }
    prueba("el registro guarda el ícono junto al json") {
        let base = temporal + "scour-icono-\(UUID().uuidString)"
        defer { try? fm.removeItem(atPath: base) }
        let b = Bitacora(carpeta: base)
        let app = IdentidadApp(ruta: "/Applications/Fantasma.app", nombre: "Fantasma", bundleID: "com.acme.fantasma", version: "1.2")
        let informe = Informe(id: "i1", fecha: Date(timeIntervalSince1970: 1_800_000_000), app: app, modo: .papelera,
                              acciones: [], restantes: [], bytesLiberados: 0, duracion: 1)
        let ruta = try b.guardar(informe, entorno: e, icono: Data([1, 2, 3]))
        let png = (ruta as NSString).deletingPathExtension + ".png"
        try esperar(existe(png), png)
        let leido = b.listar().first
        try igual(leido?.icono, (png as NSString).lastPathComponent)
        try esperar(leido.flatMap { b.rutaIcono(de: $0) } != nil)
    }
    prueba("el ícono se busca junto al json y el nombre se valida") {
        let base = temporal + "scour-iconoval-\(UUID().uuidString)"
        defer { try? fm.removeItem(atPath: base) }
        let otra = Bitacora(carpeta: base + "/otra")
        let app = IdentidadApp(ruta: "/Applications/Fantasma.app", nombre: "Fantasma", bundleID: "com.acme.fantasma", version: "1.2")
        var informe = Informe(id: "i3", fecha: Date(timeIntervalSince1970: 1_800_000_000), app: app, modo: .papelera,
                              acciones: [], restantes: [], bytesLiberados: 0, duracion: 1)
        _ = try otra.guardar(informe, entorno: e, icono: Data([1, 2, 3]))
        let leido = otra.listar().first!
        // Otra bitácora, con otra carpeta: igual lo encuentra porque mira junto al .json.
        try esperar(Bitacora(carpeta: base + "/vacia").rutaIcono(de: leido) != nil)
        try esperar(Bitacora.nombreIconoValido("2026 X.png"))
        for malo in ["../x.png", "a/b.png", "x.jpg", "", "..png", "/etc/passwd.png"] {
            try esperar(!Bitacora.nombreIconoValido(malo), malo)
        }
        archivo(base + "/secreto.png", "x")
        informe.archivo = base + "/otra/x.json"
        informe.icono = "../secreto.png"
        try esperar(otra.rutaIcono(de: informe) == nil)
    }
    prueba("un registro sin ícono se lee igual y no tiene ruta de ícono") {
        let viejo = #"{"id":"v2","fecha":"2026-12-04T21:18:58Z","app":{"ruta":"/Applications/X.app","nombre":"X","nombres":["X"],"idsAnidados":[],"ayudantes":[]},"modo":"definitivo","acciones":[],"restantes":[],"bytesLiberados":5,"duracion":1}"#
        let base = temporal + "scour-sinicono-\(UUID().uuidString)"
        defer { try? fm.removeItem(atPath: base) }
        archivo(base + "/v2.json", viejo)
        let b = Bitacora(carpeta: base)
        let leido = b.listar().first
        try esperar(leido != nil)
        try esperar(leido?.icono == nil)
        try esperar(leido.flatMap { b.rutaIcono(de: $0) } == nil)
    }
    prueba("si el ícono no se puede escribir, el registro se guarda igual") {
        let base = temporal + "scour-iconomalo-\(UUID().uuidString)"
        defer { try? fm.removeItem(atPath: base) }
        let b = Bitacora(carpeta: base)
        let app = IdentidadApp(ruta: "/Applications/Fantasma.app", nombre: "Fantasma", bundleID: "com.acme.fantasma", version: "1.2")
        let informe = Informe(id: "i2", fecha: Date(timeIntervalSince1970: 1_800_000_000), app: app, modo: .papelera,
                              acciones: [], restantes: [], bytesLiberados: 0, duracion: 1)
        let primera = try b.guardar(informe, entorno: e)
        let sinExt = (primera as NSString).deletingPathExtension
        try fm.removeItem(atPath: primera)
        try fm.removeItem(atPath: sinExt + ".txt")
        try fm.createDirectory(atPath: sinExt + ".png", withIntermediateDirectories: true)
        let ruta = try b.guardar(informe, entorno: e, icono: Data([1, 2, 3]))
        try esperar(existe(ruta), ruta)
        let leido = b.listar().first
        try esperar(leido != nil)
        try esperar(leido?.icono == nil)
    }
    prueba("falta de contraseña: cancelada o rechazada") {
        let app = IdentidadApp(ruta: "/Applications/Fantasma.app", nombre: "Fantasma", bundleID: "com.acme.fantasma", version: "1.2")
        func informe(_ acciones: [Accion]) -> Informe {
            Informe(id: "c1", fecha: Date(), app: app, modo: .papelera, acciones: acciones, restantes: [], bytesLiberados: 0, duracion: 1)
        }
        try esperar(informe([Accion(tipo: "aviso", objetivo: "Contraseña de administrador", detalle: "Cancelada", ok: false)]).faltoContrasena)
        try esperar(informe([Accion(tipo: "aviso", objetivo: "Permisos de administrador", detalle: "Rechazados", ok: false)]).faltoContrasena)
        try esperar(!informe([Accion(tipo: "papelera", objetivo: "/Users/ana/x", detalle: "No se pudo", ok: false)]).faltoContrasena)
    }
    prueba("título del historial en singular y plural") {
        try igual(Bitacora.tituloHistorial(0), "0 apps eliminadas")
        try igual(Bitacora.tituloHistorial(1), "1 app eliminada")
        try igual(Bitacora.tituloHistorial(11), "11 apps eliminadas")
    }
    prueba("fecha relativa: hoy, ayer y otro día") {
        let cal = Calendar.current
        func f(_ a: Int, _ m: Int, _ d: Int, _ h: Int, _ mi: Int) -> Date {
            cal.date(from: DateComponents(year: a, month: m, day: d, hour: h, minute: mi))!
        }
        let ahora = f(2026, 12, 8, 20, 0)
        try igual(Formato.fechaRelativa(f(2026, 12, 8, 18, 42), ahora: ahora), "Hoy, 18:42")
        try igual(Formato.fechaRelativa(f(2026, 12, 7, 21, 10), ahora: ahora), "Ayer, 21:10")
        try igual(Formato.fechaRelativa(f(2026, 12, 5, 11, 32), ahora: ahora), "5 dic, 11:32")
        try igual(Formato.fechaRelativa(f(2025, 12, 5, 11, 32), ahora: ahora), "5 dic 2025, 11:32")
    }
}

// MARK: - Traspaso

prueba("el traspaso mueve los registros viejos a la carpeta nueva") {
    let base = temporal + "scour-traspaso-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let madre = base + "/The Eliminator"
    let vieja = madre + "/Registros", nueva = base + "/Scour/Registros"
    archivo(vieja + "/a.json", "uno")
    archivo(vieja + "/a.txt", "dos")
    try igual(try Traspaso.moverRegistros(desde: vieja, hacia: nueva), 2)
    try esperar(existe(nueva + "/a.json"))
    try esperar(existe(nueva + "/a.txt"))
    try esperar(!existe(vieja))
    try esperar(!existe(madre))
}
prueba("el traspaso no sobrescribe: el grupo que choca toma un sufijo") {
    let base = temporal + "scour-traspaso-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let vieja = base + "/The Eliminator/Registros", nueva = base + "/Scour/Registros"
    archivo(nueva + "/a.json", "nuevo")
    archivo(vieja + "/a.json", "viejo")
    archivo(vieja + "/a.txt", "texto")
    try igual(try Traspaso.moverRegistros(desde: vieja, hacia: nueva), 2)
    try igual(try String(contentsOfFile: nueva + "/a.json", encoding: .utf8), "nuevo")
    try igual(try String(contentsOfFile: nueva + "/a (2).json", encoding: .utf8), "viejo")
    try esperar(existe(nueva + "/a (2).txt"))
    try esperar(!existe(nueva + "/a.txt"))
}
prueba("el traspaso deja la carpeta vieja si le queda algo") {
    let base = temporal + "scour-traspaso-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let madre = base + "/The Eliminator"
    let vieja = madre + "/Registros", nueva = base + "/Scour/Registros"
    archivo(vieja + "/a.json")
    archivo(madre + "/config.plist")
    _ = try Traspaso.moverRegistros(desde: vieja, hacia: nueva)
    try esperar(!existe(vieja))
    try esperar(existe(madre + "/config.plist"))
}
prueba("sin carpeta vieja no hace nada") {
    let base = temporal + "scour-traspaso-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let nueva = base + "/Scour/Registros"
    try igual(try Traspaso.moverRegistros(desde: base + "/The Eliminator/Registros", hacia: nueva), 0)
    try esperar(!existe(nueva))
}
prueba("el traspaso se puede repetir sin duplicar") {
    let base = temporal + "scour-traspaso-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    let vieja = base + "/The Eliminator/Registros", nueva = base + "/Scour/Registros"
    archivo(vieja + "/a.json")
    _ = try Traspaso.moverRegistros(desde: vieja, hacia: nueva)
    archivo(vieja + "/b.json")
    try igual(try Traspaso.moverRegistros(desde: vieja, hacia: nueva), 1)
    try igual(try fm.contentsOfDirectory(atPath: nueva).sorted(), ["a.json", "b.json"])
}
prueba("traspasarAnteriores usa el home que se le pasa") {
    let base = temporal + "scour-traspaso-\(UUID().uuidString)"
    defer { try? fm.removeItem(atPath: base) }
    archivo(base + "/Library/Application Support/The Eliminator/Registros/a.json")
    try igual(Traspaso.traspasarAnteriores(home: base), 1)
    try esperar(existe(base + "/Library/Application Support/Scour/Registros/a.json"))
    try esperar(!existe(base + "/Library/Application Support/The Eliminator"))
}

print("\n\(total - fallos) de \(total) pruebas pasaron")
exit(fallos == 0 ? 0 : 1)
