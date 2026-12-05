import Foundation

/// Busca en el disco todo lo que una app dejó. Solo lee: nunca modifica nada.
struct Escaner {
    let entorno: Entorno
    var conDock = true
    var conLlavero = true

    init(entorno: Entorno) { self.entorno = entorno }

    // MARK: Apps instaladas

    func carpetasDeApps() -> [String] { [entorno.sis("/Applications"), entorno.home + "/Applications"] }

    /// Rutas de las apps instaladas (hasta tres subcarpetas dentro de las carpetas de Aplicaciones;
    /// Adobe, por ejemplo, guarda Creative Cloud en Utilities/Adobe Creative Cloud/ACC).
    func rutasDeApps() -> [String] {
        var rutas: [String] = []
        func mirar(_ carpeta: String, nivel: Int) {
            for h in Disco.hijos(carpeta).sorted() where !h.hasPrefix(".") {
                let completo = carpeta + "/" + h
                if h.hasSuffix(".app") {
                    if Disco.esCarpeta(completo) || Disco.esEnlace(completo) { rutas.append(completo) }
                } else if nivel < 3, Disco.esCarpeta(completo) {
                    mirar(completo, nivel: nivel + 1)
                }
            }
        }
        for c in carpetasDeApps() { mirar(c, nivel: 0) }
        return rutas
    }

    func appsInstaladas(conFirma: Bool = false) -> [IdentidadApp] {
        rutasDeApps().compactMap { IdentidadApp.leer(ruta: $0, conFirma: conFirma) }
    }

    // MARK: Rastros

    func buscar(app: IdentidadApp, otras: [IdentidadApp], medirTamanos: Bool = true) -> [Rastro] {
        let patrones = Patrones(app: app, otras: otras)
        let guardia = Guardia(entorno: entorno)
        let rutasAjenas = otras.map(\.ruta)
        var porRuta: [String: Rastro] = [:]
        var orden: [String] = []

        func agregar(_ r: Rastro) {
            if let previo = porRuta[r.id] {
                // Si dos reglas encuentran lo mismo, gana la más segura (propia) y se conserva la etiqueta de arranque.
                var mejor = previo.certeza == .propia ? previo : r
                mejor.etiquetaLaunchd = previo.etiquetaLaunchd ?? r.etiquetaLaunchd
                mejor.servicioDelSistema = previo.servicioDelSistema || r.servicioDelSistema
                porRuta[r.id] = mejor
            } else {
                porRuta[r.id] = r
                orden.append(r.id)
            }
        }

        // La app misma.
        if Disco.existe(app.ruta) {
            agregar(Rastro(ruta: app.ruta, categoria: .aplicacion, certeza: .propia, motivo: "La aplicación."))
        }

        for lugar in Lugares.todos(entorno) {
            let hijos = Disco.hijos(lugar.ruta)
            if hijos.isEmpty { continue }
            for h in hijos {
                let completo = lugar.ruta + "/" + h

                if lugar.soloEnlaces {
                    guard Disco.esEnlace(completo), let destino = destinoDeEnlace(completo) else { continue }
                    if destino == app.ruta || destino.hasPrefix(app.ruta + "/") {
                        agregar(Rastro(ruta: completo, categoria: lugar.categoria, certeza: .propia,
                                       motivo: "Enlace que apunta dentro de la app."))
                    }
                    continue
                }
                if lugar.deApps {
                    // Accesos directos a la app (enlaces), sueltos o dentro de una subcarpeta.
                    var candidatos = [completo]
                    if !h.hasSuffix(".app"), Disco.esCarpeta(completo) {
                        candidatos += Disco.hijos(completo).map { completo + "/" + $0 }
                    }
                    for c in candidatos where Disco.esEnlace(c) {
                        guard let destino = destinoDeEnlace(c), destino == app.ruta || destino.hasPrefix(app.ruta + "/") else { continue }
                        agregar(Rastro(ruta: c, categoria: .aplicacion, certeza: .propia, motivo: "Acceso directo que apunta a la app."))
                    }
                    if h.hasSuffix(".app") { continue }
                }

                var nombre = h
                if lugar.soloOcultos {
                    guard h.hasPrefix("."), h.count > 1 else { continue }
                    nombre = String(h.dropFirst())
                }

                var coincidencia = patrones.evaluar(nombre, prefijoFuerte: lugar.prefijoFuerte)
                var etiqueta: String? = nil
                var servicio: Servicio? = nil
                var arrancaLaApp = false

                if lugar.arranque != nil, h.lowercased().hasSuffix(".plist") {
                    servicio = leerServicio(completo)
                    if let servicio, servicio.programas.contains(where: { $0 == app.ruta || $0.hasPrefix(app.ruta + "/") }) {
                        arrancaLaApp = true
                    }
                    if coincidencia?.certeza != .propia, let servicio {
                        if arrancaLaApp {
                            coincidencia = Coincidencia(certeza: .propia, motivo: "Arranca un programa que está dentro de la app.")
                        } else if let porEtiqueta = ([servicio.etiqueta].compactMap { $0 } + servicio.asociados)
                                    .compactMap({ patrones.evaluar($0) }).first(where: { $0.certeza == .propia }) {
                            coincidencia = Coincidencia(certeza: .propia, motivo: "Servicio de arranque de la app. " + porEtiqueta.motivo)
                        }
                    }
                    if coincidencia != nil {
                        etiqueta = servicio?.etiqueta ?? (h as NSString).deletingPathExtension
                    }
                }

                // Lo que corre para todo el Mac se quita como administrador: el nombre no basta, hace falta la firma.
                if lugar.verificarFirma, let c = coincidencia, c.certeza == .propia, !arrancaLaApp,
                   !firmadoPorElMismoDesarrollador(completo, servicio: servicio, app: app) {
                    coincidencia = Coincidencia(certeza: .revisar, motivo: c.motivo + " No pude comprobar con su firma que sea de esta app.")
                }

                let esFabricante = lugar.descender && patrones.esCarpetaFabricante(nombre) && Disco.esCarpeta(completo)
                if esFabricante {
                    for nieto in Disco.hijos(completo) {
                        guard let c = patrones.evaluar(nieto, prefijoFuerte: lugar.prefijoFuerte) else { continue }
                        agregar(Rastro(ruta: completo + "/" + nieto, categoria: lugar.categoria, certeza: c.certeza,
                                       motivo: c.motivo, compartido: c.compartido))
                    }
                }

                guard var c = coincidencia else { continue }
                if lugar.soloRevisar {
                    c = Coincidencia(certeza: .revisar, motivo: "Configuración en tu carpeta personal. Revísala antes de borrarla.")
                }
                var r = Rastro(ruta: completo, categoria: lugar.categoria, certeza: c.certeza, motivo: c.motivo, compartido: c.compartido)
                r.etiquetaLaunchd = etiqueta
                r.servicioDelSistema = etiqueta != nil && lugar.arranque == .sistema
                r.carpetaFabricante = esFabricante
                agregar(r)
            }
        }

        // La guardia tiene la última palabra sobre qué se puede proponer.
        var resultado: [Rastro] = []
        for id in orden {
            guard var r = porRuta[id] else { continue }
            guard guardia.esBorrable(r.ruta, comoApp: r.ruta == app.ruta) else { continue }
            // Una carpeta que guarda otra app instalada no es un rastro de esta: no se propone.
            // Si todas las que guarda son del mismo desarrollador comprobado, se muestra sin marcar.
            if r.ruta != app.ruta, rutasAjenas.contains(where: { $0.hasPrefix(r.ruta + "/") }) {
                let inquilinas = otras.filter { $0.ruta.hasPrefix(r.ruta + "/") }
                guard let equipo = app.teamID, inquilinas.allSatisfy({ $0.teamID == equipo }) else { continue }
                r.certeza = .revisar
                r.compartido = false
                r.motivo = "Adentro también está \(inquilinas.map(\.nombre).prefix(3).joined(separator: ", ")), del mismo desarrollador. Márcala solo si quieres quitar todo."
            }
            if medirTamanos { r.bytes = Disco.tamano(r.ruta) }
            r.requiereAdmin = Escaner.requiereAdmin(r.ruta)
            resultado.append(r)
        }

        if entorno.esReal {
            if conDock, Dock.contiene(rutaApp: app.ruta, bundleID: app.bundleID, idCompartido: tieneIdCompartido(app, otras)) {
                resultado.append(Rastro(clase: .dock, ruta: app.ruta, categoria: .dock, certeza: .propia,
                                        motivo: "Ícono de la app en el Dock."))
            }
            if conLlavero {
                resultado.append(contentsOf: Llavero.rastros(de: Llavero.listar(), patrones: patrones))
            }
        }

        let ordenCategorias = Categoria.allCases
        return resultado.sorted {
            let a = ordenCategorias.firstIndex(of: $0.categoria)!, b = ordenCategorias.firstIndex(of: $1.categoria)!
            if a != b { return a < b }
            return $0.ruta.localizedStandardCompare($1.ruta) == .orderedAscending
        }
    }

    func tieneIdCompartido(_ app: IdentidadApp, _ otras: [IdentidadApp]) -> Bool {
        guard let id = app.bundleID?.lowercased() else { return false }
        return otras.contains { $0.bundleID?.lowercased() == id }
    }

    // MARK: Auxiliares

    /// Estimación para avisar en pantalla: no se puede quitar sin contraseña de administrador.
    static func requiereAdmin(_ ruta: String) -> Bool {
        let fm = FileManager.default
        if !fm.isDeletableFile(atPath: ruta) { return true }
        guard Disco.esCarpeta(ruta), let dueno = (try? fm.attributesOfItem(atPath: ruta))?[.ownerAccountID] as? NSNumber else { return false }
        return dueno.uint32Value != getuid()
    }

    /// Desarrollador que firmó un archivo. En las pruebas sale de lo que declara el entorno.
    private func equipo(de ruta: String) -> String? {
        entorno.esReal ? IdentidadApp.equipo(de: ruta) : entorno.firmasDePrueba[ruta]
    }

    /// El archivo (o, si es un servicio de arranque, el programa que lanza) está firmado por el desarrollador de la app.
    private func firmadoPorElMismoDesarrollador(_ ruta: String, servicio: Servicio?, app: IdentidadApp) -> Bool {
        guard let equipoApp = app.teamID, !equipoApp.isEmpty else { return false }
        var candidatos = [ruta]
        if ruta.lowercased().hasSuffix(".plist") {
            // Un servicio de arranque no tiene firma propia: se mira la del programa que lanza.
            // Si el servicio no se deja leer (muchos son solo del administrador), se mira su ayudante habitual.
            candidatos = (servicio?.programas ?? []).filter { $0.hasPrefix("/") }
            let nombre = ((ruta as NSString).lastPathComponent as NSString).deletingPathExtension
            candidatos.append(entorno.sis("/Library/PrivilegedHelperTools/" + nombre))
        }
        return candidatos.contains { Disco.existe($0) && equipo(de: $0) == equipoApp }
    }

    private func destinoDeEnlace(_ ruta: String) -> String? {
        guard let destino = try? FileManager.default.destinationOfSymbolicLink(atPath: ruta) else { return nil }
        if destino.hasPrefix("/") { return Disco.normalizar(destino) }
        let base = (ruta as NSString).deletingLastPathComponent
        return Disco.normalizar(base + "/" + destino)
    }

    struct Servicio {
        var etiqueta: String?
        var programas: [String]
        var asociados: [String]
    }

    private func leerServicio(_ ruta: String) -> Servicio? {
        guard let dic = NSDictionary(contentsOfFile: ruta) as? [String: Any] else { return nil }
        var programas: [String] = []
        if let p = dic["Program"] as? String { programas.append(p) }
        if let p = dic["BundleProgram"] as? String { programas.append(p) }
        if let args = dic["ProgramArguments"] as? [Any] { programas.append(contentsOf: args.compactMap { $0 as? String }) }
        var asociados: [String] = []
        if let a = dic["AssociatedBundleIdentifiers"] as? String { asociados.append(a) }
        if let a = dic["AssociatedBundleIdentifiers"] as? [Any] { asociados.append(contentsOf: a.compactMap { $0 as? String }) }
        return Servicio(etiqueta: dic["Label"] as? String, programas: programas, asociados: asociados)
    }
}
