import Foundation

/// Ejecuta una desinstalación: cierra la app, detiene sus servicios, quita cada rastro elegido,
/// verifica con una segunda búsqueda y deja anotado todo lo que hizo.
final class Desinstalador {
    let entorno: Entorno
    let ejecutorAdmin: EjecutorAdmin
    private let guardia: Guardia
    private let fm = FileManager.default

    init(entorno: Entorno, ejecutorAdmin: @escaping EjecutorAdmin) {
        self.entorno = entorno
        self.ejecutorAdmin = ejecutorAdmin
        self.guardia = Guardia(entorno: entorno)
    }

    func ejecutar(app: IdentidadApp, otras: [IdentidadApp], seleccion: [Rastro], modo: Modo,
                  alAvanzar: (Accion, Double) -> Void) -> Informe {
        let inicio = Date()
        var acciones: [Accion] = []
        var hechos = 0
        let pasos = Double(max(1, seleccion.count + 2))
        func anotar(_ a: Accion, cuenta: Bool = false, final: Bool = false) {
            if cuenta { hechos += 1 }
            acciones.append(a)
            alAvanzar(a, final ? 1 : min(0.98, Double(hechos) / pasos))
        }
        let patrones = Patrones(app: app, otras: otras)
        let sesion = entorno.home + "/.Trash/\(Marca.nombre) - \(Desinstalador.nombreSeguro(app.nombre)) - \(Formato.sello(inicio))"

        // 1. Nada se toca sin pasar por la guardia.
        var validos: [Rastro] = []
        for r in seleccion where r.clase == .archivo {
            let comoApp = r.ruta == app.ruta
            if let motivo = guardia.motivoRechazo(r.ruta, comoApp: comoApp) {
                anotar(Accion(tipo: "omitido", objetivo: r.ruta, detalle: "No se toca por seguridad: \(motivo).", ok: false), cuenta: true)
            } else if !comoApp, let inquilina = otras.first(where: {
                $0.ruta.hasPrefix(r.ruta + "/") && ($0.teamID == nil || $0.teamID != app.teamID)
            }) {
                anotar(Accion(tipo: "omitido", objetivo: r.ruta,
                              detalle: "No se toca: adentro está \(inquilina.nombre), otra app instalada.", ok: false), cuenta: true)
            } else if !Disco.existe(r.ruta) {
                anotar(Accion(tipo: "omitido", objetivo: r.ruta, detalle: "Ya no existía."), cuenta: true)
            } else if let motivo = guardia.motivoRechazoEnDisco(r.ruta, comoApp: comoApp) {
                anotar(Accion(tipo: "omitido", objetivo: r.ruta, detalle: "No se toca por seguridad: \(motivo).", ok: false), cuenta: true)
            } else {
                validos.append(r)
            }
        }
        // Si una carpeta va completa, lo que tiene adentro no se procesa aparte.
        let raices = Rastro.raices(de: validos)
        hechos += validos.count - raices.count

        // 2. Detener los servicios de arranque (los del sistema van en el lote de administrador).
        var etiquetasSistema: [String] = []
        for r in raices {
            guard let etiqueta = r.etiquetaLaunchd, GuionAdmin.etiquetaValida(etiqueta) else { continue }
            if r.servicioDelSistema {
                etiquetasSistema.append(etiqueta)
                continue
            }
            var detalle = "Servicio de arranque detenido."
            if entorno.esReal {
                let res = Proceso.correr("/bin/launchctl", ["bootout", "gui/\(entorno.uid)/\(etiqueta)"], limite: 20)
                if res.codigo != 0 { detalle = "No estaba en ejecución." }
            }
            anotar(Accion(tipo: "servicio", objetivo: etiqueta, detalle: detalle))
        }

        // 3. Cerrar la app y sus ayudantes.
        var ajenos: [ProcesoVivo] = []
        if entorno.esReal {
            let vivos = Desinstalador.procesos(en: raices.map(\.ruta).filter { Disco.esCarpeta($0) })
            let propios = vivos.filter { $0.uid == entorno.uid }
            ajenos = vivos.filter { $0.uid != entorno.uid }
            if !propios.isEmpty {
                Desinstalador.terminar(propios.map(\.pid))
                for p in propios {
                    anotar(Accion(tipo: "cerrar", objetivo: (p.ruta as NSString).lastPathComponent, detalle: "Proceso cerrado (\(p.pid))."))
                }
            }
        }

        // 4. Quitar lo que se puede sin contraseña.
        var pendientes: [Rastro] = []
        var errores: [String: String] = [:]
        var quitados: [Rastro] = []
        var liberados: Int64 = 0
        for r in raices {
            // Entre la revisión del principio y este momento pudo pasar tiempo (se cerraron procesos):
            // la ruta se revisa otra vez justo antes de tocarla.
            if let motivo = guardia.motivoRechazoEnDisco(r.ruta, comoApp: r.ruta == app.ruta) {
                anotar(Accion(tipo: "omitido", objetivo: r.ruta, detalle: "No se toca por seguridad: \(motivo).", ok: false), cuenta: true)
                continue
            }
            do {
                var destino: String? = nil
                var tipo = "borrar"
                var detalle = ""
                if modo == .papelera && Disco.esEnlace(r.ruta) && entorno.esReal {
                    try Privilegiado.borrar(r.ruta)
                    detalle = "Era solo un enlace: se eliminó directamente."
                } else if modo == .papelera {
                    tipo = "papelera"
                    if entorno.esReal {
                        var resultado: NSURL?
                        try fm.trashItem(at: URL(fileURLWithPath: r.ruta), resultingItemURL: &resultado)
                        destino = resultado?.path
                    } else {
                        let d = sesion + r.ruta
                        try fm.createDirectory(atPath: (d as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
                        try fm.moveItem(atPath: r.ruta, toPath: d)
                        destino = d
                    }
                } else {
                    // Borrado sin seguir enlaces: no puede desviarse hacia otra parte del disco.
                    try Privilegiado.borrar(r.ruta)
                }
                anotar(Accion(tipo: tipo, objetivo: r.ruta, detalle: detalle, bytes: r.bytes, destino: destino), cuenta: true)
                quitados.append(r)
                liberados += r.bytes
            } catch {
                if !Disco.existe(r.ruta) {
                    anotar(Accion(tipo: "borrar", objetivo: r.ruta, detalle: "", bytes: r.bytes), cuenta: true)
                    quitados.append(r)
                    liberados += r.bytes
                } else if Desinstalador.esBloqueoDeMacOS(error) {
                    anotar(Accion(tipo: modo == .papelera ? "papelera" : "borrar", objetivo: r.ruta,
                                  detalle: "macOS no lo permitió. Dale a \(Marca.nombre) \"Acceso total al disco\" y vuelve a intentarlo.",
                                  ok: false), cuenta: true)
                } else {
                    pendientes.append(r)
                    errores[r.ruta] = (error as? FalloPrivilegiado)?.mensaje ?? error.localizedDescription
                }
            }
        }

        // 5. Lo que necesita contraseña va junto, en un solo pedido.
        var ops: [OperacionAdmin] = etiquetasSistema.map { .descargar($0) } + ajenos.map { .matar($0.pid, dentroDe: $0.carpeta) }
        var seMueve: [Bool] = []
        var indiceDe: [Int?] = []
        // macOS no deja que el proceso de administrador entre a la Papelera. Por eso deja cada cosa en una carpeta
        // de entrega fuera de las zonas protegidas, que crea el usuario y solo él puede tocar; después la app,
        // ya sin privilegios, pasa lo entregado a la Papelera.
        var entrega: String? = nil
        var entregado: [Int: String] = [:]
        func carpetaDeEntrega(_ j: Int) throws -> String {
            if entrega == nil {
                let base = entorno.sis("/Users/Shared")
                if !Disco.existe(base) { try fm.createDirectory(atPath: base, withIntermediateDirectories: true) }
                let nueva = entorno.sis(Marca.prefijoEntrega) + UUID().uuidString
                try fm.createDirectory(atPath: nueva, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
                entrega = nueva
            }
            let propia = entrega! + "/\(j)"
            try fm.createDirectory(atPath: propia, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            return propia
        }
        for (j, r) in pendientes.enumerated() {
            let comoApp = r.ruta == app.ruta
            let mover = modo == .papelera && !Disco.esEnlace(r.ruta)
            seMueve.append(mover)
            if mover {
                do {
                    let carpeta = try carpetaDeEntrega(j)
                    entregado[j] = carpeta + "/" + (r.ruta as NSString).lastPathComponent
                    indiceDe.append(ops.count)
                    ops.append(.mover(r.ruta, aCarpeta: carpeta, comoApp: comoApp))
                } catch {
                    indiceDe.append(nil)
                    errores[r.ruta] = "No se pudo preparar la carpeta de entrega: \(error.localizedDescription)"
                }
            } else {
                indiceDe.append(ops.count)
                ops.append(.borrar(r.ruta, comoApp: comoApp))
            }
        }
        if !ops.isEmpty || !pendientes.isEmpty {
            let cuantos = pendientes.count
            let mensaje = cuantos > 0
                ? "\(Marca.nombre) necesita permiso de administrador para quitar \(cuantos) \(cuantos == 1 ? "elemento" : "elementos") de \(app.nombre) que están en zonas del sistema."
                : "\(Marca.nombre) necesita permiso de administrador para detener los servicios de \(app.nombre)."
            let lote = LoteAdmin(uid: entorno.uid, gid: entorno.gid, home: entorno.home, raiz: entorno.raiz,
                                 volatiles: entorno.carpetasVolatiles, operaciones: ops)
            let res = ops.isEmpty ? ResultadoAdmin(salida: "", codigo: 0, cancelado: false) : ejecutorAdmin(lote, mensaje)
            let resultados = GuionAdmin.interpretar(res.salida, total: ops.count)
            if res.cancelado {
                anotar(Accion(tipo: "aviso", objetivo: "Contraseña de administrador", detalle: "Se canceló el pedido de contraseña.", ok: false))
            } else if !ops.isEmpty, resultados.isEmpty {
                // El pedido no llegó a hacer nada: se deja anotado lo que respondió macOS para poder entenderlo.
                let respuesta = res.salida.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)
                anotar(Accion(tipo: "aviso", objetivo: "Permisos de administrador",
                              detalle: respuesta.isEmpty ? "El pedido no devolvió ninguna respuesta." : String(respuesta), ok: false))
            }
            for etiqueta in etiquetasSistema {
                anotar(Accion(tipo: "servicio", objetivo: etiqueta,
                              detalle: res.cancelado ? "Sin contraseña no se pudo detener." : "Servicio del sistema detenido.",
                              ok: !res.cancelado, conAdmin: true))
            }
            for (j, r) in pendientes.enumerated() {
                let ok = !Disco.existe(r.ruta)
                var detalle = ""
                if !ok {
                    if res.cancelado {
                        detalle = "Necesita contraseña de administrador y se canceló."
                    } else {
                        detalle = indiceDe[j].flatMap { resultados[$0]?.detalle } ?? ""
                        if detalle.isEmpty { detalle = errores[r.ruta] ?? "No se pudo quitar." }
                        if detalle.localizedCaseInsensitiveContains("not permitted") {
                            detalle += " Dale a \(Marca.nombre) \"Acceso total al disco\" y vuelve a intentarlo."
                        }
                    }
                }
                // Lo que el administrador dejó en la carpeta de entrega pasa ahora a la Papelera, sin privilegios.
                var destino: String? = nil
                if ok, seMueve[j], let recibido = entregado[j], Disco.existe(recibido) {
                    do {
                        if entorno.esReal {
                            var resultado: NSURL?
                            try fm.trashItem(at: URL(fileURLWithPath: recibido), resultingItemURL: &resultado)
                            destino = resultado?.path
                        } else {
                            let d = sesion + r.ruta
                            try fm.createDirectory(atPath: (d as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
                            try fm.moveItem(atPath: recibido, toPath: d)
                            destino = d
                        }
                    } catch {
                        destino = recibido
                        detalle = "Se quitó de su lugar, pero no se pudo pasar a la Papelera. Quedó en la carpeta de entrega."
                    }
                }
                anotar(Accion(tipo: seMueve[j] ? "papelera" : "borrar", objetivo: r.ruta, detalle: detalle, ok: ok,
                              bytes: ok ? r.bytes : 0, destino: destino, conAdmin: true), cuenta: true)
                if ok { quitados.append(r); liberados += r.bytes }
            }
            // La carpeta de entrega se retira si quedó vacía. Si algo no pudo pasar a la Papelera, se deja ahí y queda anotado.
            if let entrega {
                for j in pendientes.indices { rmdir(entrega + "/\(j)") }
                rmdir(entrega)
            }
        }

        // 6. Dock y llavero.
        if entorno.esReal {
            for r in seleccion where r.clase == .dock {
                let escaner = Escaner(entorno: entorno)
                let n = Dock.quitar(rutaApp: r.ruta, bundleID: app.bundleID, idCompartido: escaner.tieneIdCompartido(app, otras))
                anotar(Accion(tipo: "dock", objetivo: "Dock", detalle: n > 0 ? "Ícono quitado del Dock." : "El ícono ya no estaba."), cuenta: true)
            }
            for r in seleccion where r.clase == .llavero {
                let res = Llavero.borrar(servicio: r.ruta, cuenta: r.cuenta)
                let nombre = r.cuenta.map { "\(r.ruta) (\($0))" } ?? r.ruta
                anotar(Accion(tipo: "llavero", objetivo: nombre,
                              detalle: res.codigo == 0 ? "Llave eliminada del llavero." : res.salida.trimmingCharacters(in: .whitespacesAndNewlines),
                              ok: res.codigo == 0), cuenta: true)
            }
        }

        // 7. Carpetas del fabricante que quedaron vacías.
        var revisadas: Set<String> = []
        for r in quitados {
            let padre = (r.ruta as NSString).deletingLastPathComponent
            guard !revisadas.contains(padre) else { continue }
            revisadas.insert(padre)
            guard patrones.esCarpetaFabricante((padre as NSString).lastPathComponent),
                  guardia.motivoRechazoEnDisco(padre) == nil,
                  Disco.hijos(padre).allSatisfy({ $0 == ".DS_Store" }) else { continue }
            try? fm.removeItem(atPath: padre + "/.DS_Store")
            if rmdir(padre) == 0 {
                anotar(Accion(tipo: "limpieza", objetivo: padre, detalle: "Carpeta del fabricante que quedó vacía."))
            }
        }

        // 8. Que macOS olvide lo que tenía en memoria.
        if entorno.esReal {
            if quitados.contains(where: { $0.categoria == .preferencias }) {
                Proceso.correr("/usr/bin/killall", ["-u", entorno.usuario, "cfprefsd"], limite: 10)
                anotar(Accion(tipo: "limpieza", objetivo: "Memoria de preferencias", detalle: "Reiniciada para que macOS no vuelva a escribir los ajustes de la app."))
            }
            if quitados.contains(where: { $0.ruta == app.ruta }) {
                let lsregister = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
                Proceso.correr(lsregister, ["-u", app.ruta], limite: 20)
                anotar(Accion(tipo: "limpieza", objetivo: "Menús \"Abrir con\"", detalle: "Se pidió a macOS que deje de ofrecer la app."))
            }
        }

        // 9. Verificación: segunda búsqueda con la misma identidad.
        let quedan = Escaner(entorno: entorno).buscar(app: app, otras: otras).filter { $0.certeza == .propia }
        anotar(Accion(tipo: "verificar", objetivo: app.nombre,
                      detalle: quedan.isEmpty ? "Segunda búsqueda: no quedó ningún rastro propio de la app."
                                              : "Segunda búsqueda: \(quedan.count == 1 ? "queda 1 elemento" : "quedan \(quedan.count) elementos")."),
               final: true)

        return Informe(id: UUID().uuidString, fecha: inicio, app: app, modo: modo, acciones: acciones,
                       restantes: quedan, bytesLiberados: liberados, duracion: Date().timeIntervalSince(inicio))
    }

    // MARK: Auxiliares

    static func nombreSeguro(_ s: String) -> String {
        let limpio = s.map { ($0.isLetter || $0.isNumber || $0 == " " || $0 == "-" || $0 == "_" || $0 == ".") ? $0 : "_" }
        let texto = String(limpio).trimmingCharacters(in: .whitespaces)
        return texto.isEmpty ? "app" : String(texto.prefix(60))
    }

    /// macOS (privacidad o protección del sistema) rechazó la operación: la contraseña de administrador no lo arregla.
    static func esBloqueoDeMacOS(_ error: Error) -> Bool {
        if let fallo = error as? FalloPrivilegiado { return fallo.codigo == EPERM }
        var e: NSError? = error as NSError
        while let actual = e {
            if actual.domain == NSPOSIXErrorDomain { return actual.code == Int(EPERM) }
            e = actual.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        return false
    }

    struct ProcesoVivo {
        let pid: Int32
        let uid: UInt32
        let ruta: String
        /// La carpeta, de las que se van a quitar, donde vive su programa.
        let carpeta: String
    }

    /// Procesos cuyo ejecutable vive dentro de alguna de las carpetas dadas.
    static func procesos(en carpetas: [String]) -> [ProcesoVivo] {
        guard !carpetas.isEmpty else { return [] }
        let r = Proceso.correr("/bin/ps", ["-axo", "pid=,uid=,comm="], limite: 15)
        let yo = getpid()
        var lista: [ProcesoVivo] = []
        for linea in r.salida.split(separator: "\n") {
            let partes = linea.trimmingCharacters(in: .whitespaces).split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard partes.count == 3, let pid = Int32(partes[0]), let uid = UInt32(partes[1]), pid != yo else { continue }
            let ruta = partes[2].trimmingCharacters(in: .whitespaces)
            if let carpeta = carpetas.first(where: { ruta.hasPrefix($0 + "/") }) {
                lista.append(ProcesoVivo(pid: pid, uid: uid, ruta: ruta, carpeta: carpeta))
            }
        }
        return lista
    }

    /// Pide cerrar con educación y, si no responden en unos segundos, los fuerza.
    static func terminar(_ pids: [Int32]) {
        for p in pids { kill(p, SIGTERM) }
        let limite = Date().addingTimeInterval(5)
        while Date() < limite, pids.contains(where: { kill($0, 0) == 0 }) {
            Thread.sleep(forTimeInterval: 0.2)
        }
        for p in pids where kill(p, 0) == 0 { kill(p, SIGKILL) }
        Thread.sleep(forTimeInterval: 0.3)
    }
}
