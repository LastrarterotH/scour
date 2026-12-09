import Foundation

/// Uso desde la terminal. Sirve para revisar qué encontraría la app sin abrir la ventana.
enum Consola {
    static let ayuda = """
    \(Marca.nombre): uso desde la terminal

      --listar                         Apps instaladas.
      --analizar <nombre o ruta>       Quién hizo la app, qué es y qué hace en el Mac. Solo lee.
      --escanear <nombre o ruta>       Muestra los rastros de una app. Solo lee, no borra nada.
      --desinstalar <nombre o ruta> --confirmar [--definitivo] [--con-revisar]
                                       Desinstala sin abrir la ventana. Por defecto manda todo a la Papelera
                                       y solo toca lo que es de la app sin duda.
      --registros                      Lista las desinstalaciones anteriores.
    """

    /// Devuelve el código de salida si el argumento era un comando de consola; nil si hay que abrir la ventana.
    static func correr(_ args: [String]) -> Int32? {
        guard let comando = args.first, comando.hasPrefix("--") else { return nil }
        let entorno = Entorno.real
        let escaner = Escaner(entorno: entorno)

        func resolver(_ texto: String?) -> (IdentidadApp, [IdentidadApp])? {
            guard let texto else { print("Falta el nombre o la ruta de la app."); return nil }
            let todas = escaner.appsInstaladas(conFirma: true)
            var app = todas.first { $0.ruta == texto }
                ?? todas.first { $0.nombre.caseInsensitiveCompare(texto) == .orderedSame }
            if app == nil, texto.hasPrefix("/") { app = IdentidadApp.leer(ruta: texto) }
            guard let app else { print("No encontré la app \"\(texto)\"."); return nil }
            return (app, todas.filter { $0.ruta != app.ruta })
        }

        switch comando {
        case "--privilegiado":
            // Lo invoca la propia app al pedir la contraseña de administrador. No es para uso directo.
            return Privilegiado.principal(args)

        case "--ayuda", "--help":
            print(ayuda)
            return 0

        case "--listar":
            for a in escaner.appsInstaladas() {
                print("\(a.nombre)\t\(a.version ?? "-")\t\(a.bundleID ?? "-")\t\(a.ruta)")
            }
            return 0

        case "--analizar":
            guard let (app, otras) = resolver(args.dropFirst().first) else { return 1 }
            let ficha = Analisis(entorno: entorno).analizar(app)
            let rastros = app.esDeApple ? [] : escaner.buscar(app: app, otras: otras, medirTamanos: false)
            let contexto = ContextoFicha(abierta: !Desinstalador.procesos(en: [app.ruta]).isEmpty,
                                         serviciosDeArranque: app.esDeApple ? nil : rastros.filter { $0.certeza == .propia && $0.etiquetaLaunchd != nil }.count,
                                         ayudanteConPrivilegios: !app.ayudantes.isEmpty,
                                         version: app.version, identificador: app.bundleID, ubicacion: entorno.abreviar(app.ruta))
            print(ficha.frase(nombre: app.nombre))
            print(ficha.veredicto.texto)
            for grupo in ficha.grupos(contexto) {
                print("\n\(grupo.titulo)")
                for fila in grupo.filas {
                    print("  \(fila.etiqueta.padding(toLength: 16, withPad: " ", startingAt: 0)) \(fila.valor)")
                }
            }
            return 0

        case "--escanear":
            guard let (app, otras) = resolver(args.dropFirst().first) else { return 1 }
            let inicio = Date()
            let rastros = escaner.buscar(app: app, otras: otras)
            print("\(app.nombre) \(app.version ?? "")  [\(app.bundleID ?? "sin identificador")]  equipo: \(app.teamID ?? "-")")
            if app.esDeApple { print("(App de Apple: \(Marca.nombre) no la desinstala.)") }
            if !app.idsAnidados.isEmpty { print("Ayudantes: \(app.idsAnidados.joined(separator: ", "))") }
            var categoria: Categoria? = nil
            for r in rastros {
                if r.categoria != categoria { categoria = r.categoria; print("\n\(r.categoria.titulo)") }
                let marca = r.certeza == .propia ? "[x]" : "[ ]"
                let admin = r.requiereAdmin ? " (admin)" : ""
                let nombre = r.clase == .llavero ? "\(r.ruta)\(r.cuenta.map { " / " + $0 } ?? "")" : entorno.abreviar(r.ruta)
                print("  \(marca) \(nombre)  \(Formato.bytes(r.bytes))\(admin)")
                print("        \(r.motivo)")
            }
            let propias = rastros.filter { $0.certeza == .propia }
            print("\n\(propias.count) marcados (\(Formato.bytes(Rastro.bytesTotales(de: propias)))), \(rastros.count - propias.count) para revisar. Búsqueda: \(Formato.segundos(Date().timeIntervalSince(inicio)))")
            return 0

        case "--desinstalar":
            guard args.contains("--confirmar") else {
                print("Para desinstalar desde la terminal agrega --confirmar.")
                return 1
            }
            guard let (app, otras) = resolver(args.dropFirst().first(where: { !$0.hasPrefix("--") })) else { return 1 }
            if app.esDeApple { print("Las apps de Apple no se desinstalan con \(Marca.nombre)."); return 1 }
            let modo: Modo = args.contains("--definitivo") ? .definitivo : .papelera
            let ficha = Analisis(entorno: entorno).analizar(app)
            let rastros = escaner.buscar(app: app, otras: otras)
            let seleccion = args.contains("--con-revisar") ? rastros : rastros.filter { $0.certeza == .propia }
            let motor = Desinstalador(entorno: entorno, ejecutorAdmin: GuionAdmin.ejecutorReal)
            var informe = motor.ejecutar(app: app, otras: otras, seleccion: seleccion, modo: modo) { accion, _ in
                print("\(accion.ok ? "ok   " : "FALLÓ") \(Bitacora.nombreDeTipo(accion.tipo)): \(entorno.abreviar(accion.objetivo)) \(accion.detalle)")
            }
            informe.ficha = ficha
            informe.archivo = try? Bitacora.porDefecto.guardar(informe, entorno: entorno)
            print("\n" + Bitacora.resumen(informe))
            if let archivo = informe.archivo { print("Registro: \(entorno.abreviar(archivo))") }
            return informe.limpio ? 0 : 2

        case "--registros":
            Traspaso.traspasarAnteriores()
            for i in Bitacora.porDefecto.listar() {
                print("\(Formato.fecha(i.fecha))\t\(i.app.nombre)\t\(i.modo.titulo)\t\(Formato.bytes(i.bytesLiberados))\t\(Bitacora.resumen(i))")
            }
            return 0

        default:
            return nil
        }
    }
}
