import SwiftUI
import AppKit

@main
enum Principal {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        if let codigo = Consola.correr(args) { exit(codigo) }
        if args.first == "--foto", args.count >= 2 {
            exit(Foto.tomar(carpeta: args[1], app: args.count >= 3 ? args[2] : nil))
        }
        ScourApp.main()
    }
}

struct ScourApp: App {
    @StateObject private var tienda = Tienda()

    var body: some Scene {
        Window(Marca.nombre, id: "principal") {
            VistaPrincipal()
                .environmentObject(tienda)
                .frame(minWidth: 940, minHeight: 620)
                .onAppear {
                    // La ventana, su barra de título y los cuadros de diálogo son siempre claros.
                    NSApp.appearance = NSAppearance(named: .aqua)
                    Traspaso.traspasarAnteriores()
                    tienda.revisarAcceso()
                    tienda.cargarApps()
                    tienda.cargarHistorial()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1160, height: 768)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .toolbar) {
                Button("Volver a cargar las apps") { tienda.cargarApps() }
                    .keyboardShortcut("r", modifiers: .command)
            }
        }
    }
}

/// Dibuja las pantallas fuera de la vista y las guarda como PNG, para revisar el diseño
/// sin capturar la pantalla del usuario. No desinstala nada.
enum Foto {
    static func tomar(carpeta: String, app nombre: String?) -> Int32 {
        let aplicacion = NSApplication.shared
        aplicacion.setActivationPolicy(.prohibited)
        try? FileManager.default.createDirectory(atPath: carpeta, withIntermediateDirectories: true)
        let tienda = Tienda()
        tienda.revisarAcceso()
        tienda.cargarApps()
        esperar(25) { !tienda.apps.isEmpty && tienda.apps.allSatisfy { $0.bytes != nil } }

        tienda.cerrarResultado()
        guardar(tienda, carpeta + "/1-inicio.png")

        let elegida = tienda.apps.first { $0.identidad.nombre.caseInsensitiveCompare(nombre ?? "") == .orderedSame } ?? tienda.apps.first
        guard let elegida else { return 0 }
        tienda.seleccionar(elegida.identidad)
        esperar(40) { tienda.fase == .lista && !tienda.midiendo && tienda.ficha != nil }
        guardar(tienda, carpeta + "/2-rastros.png")

        // Búsqueda en curso: la ficha ya está y los rastros todavía no (se congela el estado para la foto).
        let rastrosListos = tienda.rastros
        let marcadosListos = tienda.marcados
        tienda.rastros = []
        tienda.marcados = []
        tienda.fase = .buscando
        tienda.midiendo = true
        guardar(tienda, carpeta + "/0-buscando.png")
        tienda.midiendo = false
        tienda.fase = .lista
        tienda.rastros = rastrosListos
        tienda.marcados = marcadosListos
        guardar(AnyView(HojaConfirmacion().environmentObject(tienda).environment(\.colorScheme, .light)),
                NSSize(width: 468, height: 360), carpeta + "/7-confirmacion.png")

        // Pantallas de progreso y resultado con datos de muestra (no se borra nada).
        let seleccion = tienda.seleccion
        let muestra = Array(seleccion.prefix(9))
        var acciones: [Accion] = [Accion(tipo: "cerrar", objetivo: elegida.identidad.nombre, detalle: "Proceso cerrado (4312).")]
        for r in muestra.prefix(5) {
            acciones.append(Accion(tipo: "papelera", objetivo: r.ruta, bytes: r.bytes, conAdmin: r.requiereAdmin))
        }
        tienda.enDesinstalacion = seleccion
        tienda.acciones = acciones
        tienda.progreso = 0.45
        tienda.fase = .desinstalando
        guardar(tienda, carpeta + "/3-progreso.png")

        for r in muestra.dropFirst(5) { acciones.append(Accion(tipo: "papelera", objetivo: r.ruta, bytes: r.bytes)) }
        acciones.append(Accion(tipo: "limpieza", objetivo: "Memoria de preferencias", detalle: "Reiniciada para que macOS no vuelva a escribir los ajustes de la app."))
        acciones.append(Accion(tipo: "verificar", objetivo: elegida.identidad.nombre, detalle: "Segunda búsqueda: no quedó ningún rastro propio de la app."))
        tienda.informe = Informe(id: "muestra", fecha: Date(), app: elegida.identidad, modo: .papelera, acciones: acciones,
                                 restantes: [], bytesLiberados: Rastro.bytesTotales(de: seleccion), duracion: 3.4)
        tienda.fase = .terminado
        guardar(tienda, carpeta + "/4-resultado.png")

        var fallida = acciones
        fallida.insert(Accion(tipo: "borrar", objetivo: "/Library/LaunchDaemons/com.ejemplo.servicio.plist",
                              detalle: "Necesita contraseña de administrador y se canceló.", ok: false, conAdmin: true), at: 3)
        fallida.insert(Accion(tipo: "aviso", objetivo: "Contraseña de administrador",
                              detalle: "Necesita contraseña de administrador y se canceló.", ok: false), at: 4)
        tienda.informe = Informe(id: "muestra2", fecha: Date(), app: elegida.identidad, modo: .definitivo, acciones: fallida,
                                 restantes: Array(seleccion.suffix(2)), bytesLiberados: Rastro.bytesTotales(de: seleccion), duracion: 5.1)
        guardar(tienda, carpeta + "/5-incompleta.png")

        tienda.historial = [tienda.informe!, Informe(id: "muestra3", fecha: Date().addingTimeInterval(-86400 * 3), app: elegida.identidad,
                                                     modo: .papelera, acciones: acciones, restantes: [], bytesLiberados: 734_003_200, duracion: 2.2)]
        tienda.panel = .historial
        guardar(tienda, carpeta + "/6-historial.png")
        if let primero = tienda.historial.first {
            guardar(AnyView(VistaHistorial(abiertoAlInicio: primero.id).environmentObject(tienda)),
                    NSSize(width: 900, height: alto), carpeta + "/6b-historial-abierto.png")
        }
        tienda.panel = .apps
        tienda.historial = []

        // FOTO_REINTENTO=1: prueba "Intentar de nuevo" con una ruta que ya no existe y con una que sí.
        if ProcessInfo.processInfo.environment["FOTO_REINTENTO"] == "1" {
            for (nombre, ruta) in [("ruta inexistente", "/Library/NoExiste/servicio.plist"), ("ruta existente", seleccion.first?.ruta ?? "")] {
                tienda.pidiendoConfirmacion = false
                tienda.informe = Informe(id: "reintento", fecha: Date(), app: elegida.identidad, modo: .definitivo,
                                         acciones: [Accion(tipo: "borrar", objetivo: ruta, detalle: "Se canceló.", ok: false)],
                                         restantes: [], bytesLiberados: 0, duracion: 1)
                tienda.fase = .terminado
                tienda.reintentarConContrasena()
                esperar(40) { tienda.fase == .lista && !tienda.midiendo }
                print("reintento con \(nombre): hoja abierta = \(tienda.pidiendoConfirmacion), marcados = \(tienda.marcados.count)")
            }
            tienda.pidiendoConfirmacion = false
        }

        // Historial con el ícono guardado junto al registro (en una carpeta temporal, no en la bitácora real).
        let temporal = NSTemporaryDirectory() + "scour-foto-" + UUID().uuidString
        let rutaMuestra = FileManager.default.fileExists(atPath: "/System/Applications/Calculator.app")
            ? "/System/Applications/Calculator.app" : "/System/Applications/Notes.app"
        try? FileManager.default.createDirectory(atPath: temporal, withIntermediateDirectories: true)
        let bitacora = Bitacora(carpeta: temporal)
        let conIcono = Informe(id: "icono", fecha: Date().addingTimeInterval(-3600), app: elegida.identidad, modo: .papelera,
                               acciones: [Accion(tipo: "papelera", objetivo: seleccion.first?.ruta ?? "", bytes: 1_200_000)],
                               restantes: [], bytesLiberados: 1_200_000, duracion: 2.0)
        if let datos = IconoApp.png(ruta: rutaMuestra, lado: 128), (try? bitacora.guardar(conIcono, entorno: tienda.entorno, icono: datos)) != nil {
            Bitacora.carpetaDePrueba = temporal
            tienda.historial = bitacora.listar()
            tienda.panel = .historial
            guardar(AnyView(VistaHistorial(abiertoAlInicio: tienda.historial.first?.id).environmentObject(tienda)),
                    NSSize(width: 900, height: alto), carpeta + "/9-historial-con-icono.png")
            Bitacora.carpetaDePrueba = nil
        } else {
            print("no se pudo generar el ícono de muestra")
        }
        try? FileManager.default.removeItem(atPath: temporal)
        tienda.panel = .apps
        tienda.historial = []

        // Una app de Apple: Scour no la elimina.
        if let apple = tienda.apps.first(where: { $0.identidad.nombre == "Safari" })?.identidad
            ?? IdentidadApp.leer(ruta: "/System/Cryptexes/App/System/Applications/Safari.app", conFirma: true) {
            tienda.seleccionar(apple)
            esperar(10) { tienda.ficha != nil }
            guardar(tienda, carpeta + "/8-apple.png")
        }

        // Nombre muy largo y ruta de rastro de más de 120 caracteres.
        tienda.seleccionar(elegida.identidad)
        esperar(40) { tienda.fase == .lista && !tienda.midiendo && tienda.ficha != nil }
        var falsa = elegida.identidad
        falsa.nombre = "Asistente de Sincronización de Proyectos Educativos Avanzados Pro"
        falsa.nombres = [falsa.nombre]
        tienda.actual = falsa
        let larga = NSHomeDirectory() + "/Library/Application Support/Asistente de Sincronización de Proyectos Educativos Avanzados Pro/Datos de sesión/Cachés intermedias/Proyectos sincronizados/borrador-final.sqlite"
        let rastroLargo = Rastro(ruta: larga, categoria: .datos, certeza: .propia, motivo: "Carpeta de datos con el nombre de la app", bytes: 48_000_000)
        tienda.rastros = [rastroLargo] + tienda.rastros
        tienda.marcados.insert(rastroLargo.id)
        guardar(tienda, carpeta + "/10-nombre-largo.png")
        return 0
    }

    private static func esperar(_ segundos: TimeInterval, hasta condicion: () -> Bool) {
        let limite = Date().addingTimeInterval(segundos)
        while Date() < limite, !condicion() {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
    }

    /// Alto de la ventana dibujada. Con FOTO_ALTO se puede pedir una más alta para ver lo que queda bajo el pliegue.
    private static let alto: CGFloat = ProcessInfo.processInfo.environment["FOTO_ALTO"].flatMap { Double($0) }.map { CGFloat($0) } ?? 768

    private static func guardar(_ tienda: Tienda, _ ruta: String) {
        guardar(AnyView(VistaPrincipal().environmentObject(tienda)), NSSize(width: 1160, height: alto), ruta)
    }

    private static func guardar(_ contenido: AnyView, _ tamano: NSSize, _ ruta: String) {
        let vista = NSHostingView(rootView: contenido.frame(width: tamano.width, height: tamano.height))
        let ventana = NSWindow(contentRect: NSRect(origin: .zero, size: tamano), styleMask: [.titled], backing: .buffered, defer: false)
        ventana.appearance = NSAppearance(named: .aqua)
        ventana.contentView = vista
        vista.frame = NSRect(origin: .zero, size: tamano)
        vista.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(1.3))
        vista.layoutSubtreeIfNeeded()
        guard let rep = vista.bitmapImageRepForCachingDisplay(in: vista.bounds) else { return }
        vista.cacheDisplay(in: vista.bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: ruta))
        }
    }
}
