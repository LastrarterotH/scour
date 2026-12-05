import Foundation
import Darwin

struct FalloPrivilegiado: Error {
    let mensaje: String
    /// Código de error del sistema, si lo hubo (EPERM, EACCES…).
    var codigo: Int32 = 0

    /// Mensaje a partir del último error del sistema.
    static func delSistema(_ que: String, _ codigo: Int32 = errno) -> FalloPrivilegiado {
        FalloPrivilegiado(mensaje: "\(que): \(String(cString: strerror(codigo)))", codigo: codigo)
    }
}

/// El trabajo que corre con permisos de administrador.
///
/// Un administrador que opera sobre rutas escritas como texto puede ser engañado: entre que se revisa
/// una ruta y que se actúa sobre ella, otro programa puede cambiar una carpeta por un enlace y desviar
/// el borrado hacia otra parte del disco. Por eso aquí nada se hace por ruta:
///
/// - Cada carpeta se abre pieza por pieza desde la raíz y se rechaza cualquier enlace en el camino.
/// - Borrar, mover y cambiar de dueño se hacen siempre relativos a una carpeta ya abierta.
/// - Lo que va a la Papelera no lo lleva el administrador hasta allá: lo deja en una carpeta de entrega
///   que el usuario preparó, y le entrega la propiedad. No se cambia el dueño de archivos con más de un
///   nombre (enlaces duros), que podrían ser en realidad archivos del sistema.
/// - Cada ruta vuelve a pasar por la guardia justo antes de actuar.
enum Privilegiado {
    private static let nivelMaximo = 200

    // MARK: Entrada

    /// `--privilegiado <lote en JSON>`: lo que invoca el pedido de contraseña. Con los permisos de un usuario
    /// normal hace lo mismo, limitado a lo que ese usuario puede hacer.
    static func principal(_ argumentos: [String]) -> Int32 {
        guard argumentos.count >= 2, let datos = argumentos[1].data(using: .utf8),
              let lote = try? JSONDecoder().decode(LoteAdmin.self, from: datos) else {
            print("Pedido ilegible.")
            return 64
        }
        var limite = rlimit()
        if getrlimit(RLIMIT_NOFILE, &limite) == 0, limite.rlim_cur < 4096 {
            limite.rlim_cur = min(4096, limite.rlim_max)
            setrlimit(RLIMIT_NOFILE, &limite)
        }
        print(ejecutar(lote), terminator: "")
        return 0
    }

    /// Hace cada operación del lote y devuelve, por cada una, su mensaje (si falló) y una marca `@@R <n> <código>`.
    static func ejecutar(_ lote: LoteAdmin) -> String {
        let entorno = Entorno(home: lote.home, raiz: lote.raiz, usuario: "", uid: lote.uid, gid: lote.gid,
                              esReal: lote.raiz.isEmpty, carpetasVolatiles: lote.volatiles)
        let guardia = Guardia(entorno: entorno)
        var salida = ""
        for (i, operacion) in lote.operaciones.enumerated() {
            var codigo = 0
            do {
                switch operacion {
                case .borrar(let ruta, let comoApp):
                    if let motivo = guardia.motivoRechazo(ruta, comoApp: comoApp) {
                        throw FalloPrivilegiado(mensaje: "No se toca por seguridad: \(motivo).")
                    }
                    try borrar(ruta)
                case .mover(let ruta, let carpeta, let comoApp):
                    if let motivo = guardia.motivoRechazo(ruta, comoApp: comoApp) {
                        throw FalloPrivilegiado(mensaje: "No se toca por seguridad: \(motivo).")
                    }
                    // El administrador no entra a la Papelera (macOS la protege y no se lo permite): entrega lo que
                    // mueve en una carpeta que el usuario preparó para eso, y la app lo pasa después a la Papelera.
                    guard carpeta.hasPrefix(lote.raiz + "/Users/Shared/.the-eliminator-"),
                          !carpeta.split(separator: "/").contains(where: { $0 == ".." || $0 == "." }) else {
                        throw FalloPrivilegiado(mensaje: "El destino no es la carpeta de entrega.")
                    }
                    try mover(ruta, aCarpeta: carpeta, uid: lote.uid, gid: lote.gid)
                case .descargar(let etiqueta):
                    guard GuionAdmin.etiquetaValida(etiqueta) else { throw FalloPrivilegiado(mensaje: "Etiqueta de servicio no válida.") }
                    if geteuid() == 0 { Proceso.correr("/bin/launchctl", ["bootout", "system/" + etiqueta], limite: 30) }
                case .matar(let pid, let carpeta):
                    try matar(pid, dentroDe: carpeta)
                }
            } catch let fallo as FalloPrivilegiado {
                salida += fallo.mensaje.replacingOccurrences(of: "\n", with: " ") + "\n"
                codigo = 1
            } catch {
                salida += "No se pudo completar.\n"
                codigo = 1
            }
            salida += "@@R \(i) \(codigo)\n"
        }
        return salida
    }

    // MARK: Navegación segura

    /// Abre una carpeta recorriendo la ruta pieza por pieza desde la raíz. Falla si alguna pieza es un enlace.
    /// Quien llama debe cerrar el descriptor.
    static func abrirCarpeta(_ ruta: String) throws -> Int32 {
        guard ruta.hasPrefix("/") else { throw FalloPrivilegiado(mensaje: "La ruta no es completa.") }
        var actual = open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard actual >= 0 else { throw FalloPrivilegiado.delSistema("No se pudo abrir la raíz") }
        for pieza in ruta.split(separator: "/") {
            if pieza == "." || pieza == ".." {
                close(actual)
                throw FalloPrivilegiado(mensaje: "La ruta no está normalizada.")
            }
            let siguiente = openat(actual, String(pieza), O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            let error = errno
            close(actual)
            guard siguiente >= 0 else {
                if error == ELOOP || error == ENOTDIR {
                    throw FalloPrivilegiado(mensaje: "Se llega a través de un enlace o de algo que no es una carpeta: no se toca.")
                }
                throw FalloPrivilegiado.delSistema("No se pudo abrir \"\(pieza)\"", error)
            }
            actual = siguiente
        }
        return actual
    }

    private static func partir(_ ruta: String) throws -> (carpeta: String, nombre: String) {
        let nombre = (ruta as NSString).lastPathComponent
        let carpeta = (ruta as NSString).deletingLastPathComponent
        guard !nombre.isEmpty, nombre != ".", nombre != "..", nombre != "/", !carpeta.isEmpty else {
            throw FalloPrivilegiado(mensaje: "La ruta no es válida.")
        }
        return (carpeta, nombre)
    }

    /// Nombres dentro de una carpeta ya abierta.
    private static func contenido(de carpeta: Int32) -> [String] {
        let copia = dup(carpeta)
        guard copia >= 0 else { return [] }
        guard let lista = fdopendir(copia) else { close(copia); return [] }
        defer { closedir(lista) }
        var nombres: [String] = []
        while let entrada = readdir(lista) {
            let nombre = withUnsafePointer(to: &entrada.pointee.d_name) { puntero in
                puntero.withMemoryRebound(to: CChar.self, capacity: Int(entrada.pointee.d_namlen) + 1) { String(cString: $0) }
            }
            if nombre != "." && nombre != ".." { nombres.append(nombre) }
        }
        return nombres
    }

    // MARK: Borrar

    /// Borra un archivo, un enlace o una carpeta entera. Si no existe, no es un error.
    static func borrar(_ ruta: String) throws {
        let (carpeta, nombre) = try partir(ruta)
        let padre: Int32
        do { padre = try abrirCarpeta(carpeta) } catch {
            if !Disco.existe(carpeta) { return }
            throw error
        }
        defer { close(padre) }
        if let fallo = borrarEntrada(padre, nombre, nivel: 0) { throw fallo }
    }

    /// Borra `nombre` dentro de la carpeta abierta `padre`. No sigue enlaces: un enlace se borra como enlace.
    /// Sigue con lo demás aunque algo falle y devuelve el primer fallo.
    private static func borrarEntrada(_ padre: Int32, _ nombre: String, nivel: Int) -> FalloPrivilegiado? {
        var datos = stat()
        guard fstatat(padre, nombre, &datos, AT_SYMLINK_NOFOLLOW) == 0 else {
            return errno == ENOENT ? nil : FalloPrivilegiado.delSistema("No se pudo leer \"\(nombre)\"")
        }
        guard (datos.st_mode & S_IFMT) == S_IFDIR else {
            if unlinkat(padre, nombre, 0) == 0 || errno == ENOENT { return nil }
            return FalloPrivilegiado.delSistema("No se pudo borrar \"\(nombre)\"")
        }
        guard nivel < nivelMaximo else { return FalloPrivilegiado(mensaje: "Demasiadas carpetas anidadas.") }
        let carpeta = openat(padre, nombre, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard carpeta >= 0 else { return FalloPrivilegiado.delSistema("No se pudo abrir \"\(nombre)\"") }
        var primerFallo: FalloPrivilegiado? = nil
        for hijo in contenido(de: carpeta) {
            if let fallo = borrarEntrada(carpeta, hijo, nivel: nivel + 1), primerFallo == nil { primerFallo = fallo }
        }
        close(carpeta)
        if unlinkat(padre, nombre, AT_REMOVEDIR) != 0, errno != ENOENT, primerFallo == nil {
            primerFallo = FalloPrivilegiado.delSistema("No se pudo borrar la carpeta \"\(nombre)\"")
        }
        return primerFallo
    }

    // MARK: Mover a la Papelera

    /// Mueve `ruta` a la carpeta de entrega que el usuario ya creó, y le entrega la propiedad.
    /// Devuelve cuántos archivos quedaron sin cambiar de dueño por tener enlaces duros.
    @discardableResult
    static func mover(_ ruta: String, aCarpeta destino: String, uid: UInt32, gid: UInt32) throws -> Int {
        let (carpeta, nombre) = try partir(ruta)
        let origen = try abrirCarpeta(carpeta)
        defer { close(origen) }
        let papelera = try abrirCarpeta(destino)
        defer { close(papelera) }

        var datos = stat()
        guard fstat(papelera, &datos) == 0, datos.st_uid == uid, (datos.st_mode & 0o022) == 0 else {
            throw FalloPrivilegiado(mensaje: "La carpeta de entrega no es solo del usuario: no se mueve nada.")
        }
        guard renameatx_np(origen, nombre, papelera, nombre, UInt32(RENAME_EXCL)) == 0 else {
            if errno == EXDEV {
                throw FalloPrivilegiado(mensaje: "Está en otro disco y no se puede mandar a esta Papelera. Usa el borrado definitivo.")
            }
            throw FalloPrivilegiado.delSistema("No se pudo mover \"\(nombre)\"")
        }
        var omitidos = 0
        entregar(papelera, nombre, uid: uid, gid: gid, nivel: 0, omitidos: &omitidos)
        return omitidos
    }

    /// Entrega al usuario la propiedad de lo que se movió a su Papelera, para que pueda vaciarla sin contraseña.
    /// Cada cosa se abre primero (sin seguir enlaces) y se actúa sobre lo abierto, no sobre su nombre:
    /// así no se puede cambiar un archivo por otro entre la revisión y el cambio de dueño.
    private static func entregar(_ padre: Int32, _ nombre: String, uid: UInt32, gid: UInt32, nivel: Int, omitidos: inout Int) {
        var antes = stat()
        guard fstatat(padre, nombre, &antes, AT_SYMLINK_NOFOLLOW) == 0 else { return }
        let tipo = antes.st_mode & S_IFMT
        guard tipo == S_IFDIR || tipo == S_IFREG || tipo == S_IFLNK else { return }

        let abierto = openat(padre, nombre, O_RDONLY | O_SYMLINK | O_NONBLOCK | O_CLOEXEC)
        guard abierto >= 0 else { return }
        defer { close(abierto) }
        var datos = stat()
        guard fstat(abierto, &datos) == 0 else { return }

        switch datos.st_mode & S_IFMT {
        case S_IFDIR:
            fchown(abierto, uid, gid)
            guard nivel < nivelMaximo else { return }
            for hijo in contenido(de: abierto) {
                entregar(abierto, hijo, uid: uid, gid: gid, nivel: nivel + 1, omitidos: &omitidos)
            }
        case S_IFREG:
            // Un archivo con más de un nombre puede ser, en realidad, un archivo del sistema enlazado aquí.
            if datos.st_nlink > 1 { omitidos += 1 } else { fchown(abierto, uid, gid) }
        case S_IFLNK:
            fchown(abierto, uid, gid)
        default:
            break
        }
    }

    // MARK: Procesos

    /// Cierra a la fuerza un proceso, solo si su programa sigue estando dentro de la carpeta indicada.
    /// El número de proceso se anotó antes del pedido de contraseña: para entonces puede ser otro programa.
    static func matar(_ pid: Int32, dentroDe carpeta: String) throws {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let largo = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard largo > 0 else { return }   // ya no existe
        let programa = String(cString: buffer)
        guard programa.hasPrefix(carpeta + "/") else {
            throw FalloPrivilegiado(mensaje: "El proceso \(pid) ya no es de la app: no se cierra.")
        }
        kill(pid, SIGKILL)
    }
}
