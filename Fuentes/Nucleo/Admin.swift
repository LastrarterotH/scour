import Foundation

/// Consulta al núcleo de macOS sobre la firma de un proceso. Con la operación 5 devuelve la identidad
/// exacta (cdhash) del código que ese proceso está ejecutando.
@_silgen_name("csops")
private func csops(_ pid: pid_t, _ operacion: UInt32, _ destino: UnsafeMutableRawPointer?, _ largo: Int) -> Int32

/// Arma el único pedido de contraseña de administrador: la app se llama a sí misma con `--privilegiado`
/// y le pasa el lote completo. El trabajo lo hace `Privilegiado`, que informa el resultado de cada operación.
enum GuionAdmin {
    static func comillas(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// Identidad exacta del código que este proceso está ejecutando, según el núcleo de macOS (no según el disco).
    /// Sirve para que el administrador compruebe que ejecuta exactamente este programa y no uno puesto en su lugar.
    static let cdhashPropio: String? = {
        var bytes = [UInt8](repeating: 0, count: 20)
        guard csops(getpid(), 5, &bytes, bytes.count) == 0, bytes.contains(where: { $0 != 0 }) else { return nil }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }()

    /// La orden de shell que corre como administrador: una sola línea.
    ///
    /// El programa de la app vive en una carpeta que el usuario puede modificar, así que el administrador
    /// no lo ejecuta desde ahí: lo copia a una carpeta que solo él puede tocar, comprueba que la copia tenga
    /// la misma identidad que el código que hizo el pedido y recién entonces la ejecuta, sin heredar variables
    /// de entorno. macOS no deja correr páginas de código que no correspondan a esa identidad.
    static func orden(_ lote: LoteAdmin, ejecutable: String, cdhash: String, carpetaSegura: String = "/private/var/root") -> String {
        let codificador = JSONEncoder()
        codificador.outputFormatting = [.withoutEscapingSlashes]
        let json = (try? codificador.encode(lote)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let molde = comillas(carpetaSegura + "/." + Marca.prefijoInterno + ".XXXXXXXX")
        let aviso = comillas("El programa cambió desde que se abrió la app: no se ejecuta como administrador.")
        let programa = comillas(ejecutable)
        return "d=$(/usr/bin/mktemp -d \(molde)) || exit 71; "
            + "[ -f \(programa) ] && [ ! -L \(programa) ] && /bin/cp \(programa) \"$d/e\" && "
            + "{ [ \"$(/usr/bin/codesign -dvvv \"$d/e\" 2>&1 | /usr/bin/sed -n 's/^CDHash=//p')\" = \(comillas(cdhash)) ] || { echo \(aviso); false; }; } && "
            + "/usr/bin/env -i \"$d/e\" --privilegiado \(comillas(json)); r=$?; /bin/rm -rf \"$d\"; exit $r"
    }

    /// Lee la salida del pedido: por cada operación, si resultó y qué mensaje dejó.
    static func interpretar(_ salida: String, total: Int) -> [Int: (ok: Bool, detalle: String)] {
        var resultados: [Int: (ok: Bool, detalle: String)] = [:]
        var pendiente: [String] = []
        for linea in salida.split(whereSeparator: { $0 == "\n" || $0 == "\r" }) {
            let l = String(linea)
            if l.hasPrefix("@@R ") {
                let campos = l.split(separator: " ")
                if campos.count == 3, let i = Int(campos[1]), let codigo = Int(campos[2]), i >= 0, i < total {
                    resultados[i] = (codigo == 0, pendiente.joined(separator: " ").trimmingCharacters(in: .whitespaces))
                }
                pendiente = []
            } else {
                pendiente.append(l)
            }
        }
        return resultados
    }

    static func appleScript(guion: String, mensaje: String, conPrivilegios: Bool = true) -> String {
        func esc(_ s: String) -> String {
            s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        }
        var s = "do shell script \"\(esc(guion))\""
        if conPrivilegios { s += " with prompt \"\(esc(mensaje))\" with administrator privileges" }
        return s
    }

    /// Ejecutor real: muestra el cuadro de contraseña de macOS.
    static let ejecutorReal: EjecutorAdmin = { lote, mensaje in
        guard let ejecutable = Bundle.main.executablePath, let cdhash = cdhashPropio else {
            return ResultadoAdmin(salida: "No se encontró el programa para pedir permisos.", codigo: 1, cancelado: false)
        }
        let guion = orden(lote, ejecutable: ejecutable, cdhash: cdhash)
        let r = Proceso.correr("/usr/bin/osascript", ["-e", appleScript(guion: guion, mensaje: mensaje)], limite: 900)
        let cancelado = r.codigo != 0 && (r.salida.contains("-128") || r.salida.localizedCaseInsensitiveContains("cancel"))
        return ResultadoAdmin(salida: r.salida, codigo: r.codigo, cancelado: cancelado)
    }

    /// Hace el mismo trabajo dentro de este proceso, con los permisos que ya tiene. Lo usan las pruebas.
    static let ejecutorLocal: EjecutorAdmin = { lote, _ in
        ResultadoAdmin(salida: Privilegiado.ejecutar(lote), codigo: 0, cancelado: false)
    }

    /// Una etiqueta de launchd segura para pasar a launchctl.
    static func etiquetaValida(_ s: String) -> Bool {
        !s.isEmpty && s.count < 200 && s.unicodeScalars.allSatisfy {
            CharacterSet.alphanumerics.contains($0) || "._-".unicodeScalars.contains($0)
        }
    }
}
