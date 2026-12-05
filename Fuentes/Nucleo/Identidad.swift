import Foundation
import Security

extension IdentidadApp {
    /// Lee quién es una app a partir de su paquete. Devuelve nil si la ruta no es una app.
    static func leer(ruta: String, conFirma: Bool = true) -> IdentidadApp? {
        guard ruta.hasSuffix(".app"), Disco.esCarpeta(ruta) else { return nil }
        let nombre = ((ruta as NSString).lastPathComponent as NSString).deletingPathExtension
        var info = NSDictionary(contentsOfFile: ruta + "/Contents/Info.plist") as? [String: Any]
        if info == nil { info = Bundle(path: ruta)?.infoDictionary }
        var app = IdentidadApp(ruta: ruta, nombre: nombre)
        guard let info else { return app }

        app.bundleID = (info["CFBundleIdentifier"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        var nombres = [nombre]
        for clave in ["CFBundleName", "CFBundleDisplayName", "CFBundleExecutable"] {
            if let v = info[clave] as? String, !v.isEmpty,
               !nombres.contains(where: { $0.caseInsensitiveCompare(v) == .orderedSame }) {
                nombres.append(v)
            }
        }
        app.nombres = nombres
        app.version = (info["CFBundleShortVersionString"] as? String) ?? (info["CFBundleVersion"] as? String)
        if let ayudantes = info["SMPrivilegedExecutables"] as? [String: Any], let principal = app.bundleID {
            // La app puede declarar lo que quiera: solo se aceptan ayudantes de su mismo fabricante.
            app.ayudantes = ayudantes.keys.filter { esDelMismoFabricante($0, principal: principal) }.sorted()
        }
        if conFirma { app.teamID = equipo(de: ruta) }
        app.idsAnidados = idsAnidados(en: ruta, principal: app.bundleID, equipo: app.teamID, conFirma: conFirma)
        return app
    }

    /// Identificador del equipo desarrollador según la firma, solo si esa firma es de fiar.
    ///
    /// Cualquiera puede escribir el equipo que quiera en una firma hecha en su propio Mac. Por eso el dato
    /// solo se acepta si el certificado lo emitió Apple y, cuando es el de un desarrollador, si pertenece
    /// a ese mismo equipo. Además la firma tiene que coincidir con el programa.
    static func equipo(de ruta: String) -> String? {
        var codigo: SecStaticCode?
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: ruta) as CFURL, [], &codigo) == errSecSuccess,
              let codigo else { return nil }
        var datos: CFDictionary?
        guard SecCodeCopySigningInformation(codigo, SecCSFlags(rawValue: kSecCSSigningInformation), &datos) == errSecSuccess,
              let dic = datos as? [String: Any],
              let equipo = dic[kSecCodeInfoTeamIdentifier as String] as? String,
              !equipo.isEmpty, equipo.count <= 16,
              equipo.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }

        var nombreHoja: CFString?
        if let hoja = (dic[kSecCodeInfoCertificates as String] as? [SecCertificate])?.first {
            SecCertificateCopyCommonName(hoja, &nombreHoja)
        }
        // En las apps del App Store el certificado es de Apple y no lleva el equipo del desarrollador.
        let deTienda = ((nombreHoja as String?) ?? "").hasPrefix("Apple Mac OS Application Signing")
        let requisito = deTienda ? "anchor apple generic"
                                 : "anchor apple generic and certificate leaf[subject.OU] = \"\(equipo)\""
        var exigido: SecRequirement?
        guard SecRequirementCreateWithString(requisito as CFString, [], &exigido) == errSecSuccess, let exigido,
              SecStaticCodeCheckValidity(codigo, SecCSFlags(rawValue: kSecCSDoNotValidateResources), exigido) == errSecSuccess
        else { return nil }
        return equipo
    }

    /// Un identificador que la app declara como suyo solo se acepta si extiende el identificador principal
    /// o comparte su fabricante. Nunca si es de Apple o si son solo dos piezas ("com.microsoft").
    static func esDelMismoFabricante(_ id: String, principal: String) -> Bool {
        let i = id.lowercased(), p = principal.lowercased()
        guard i != p, !Guardia.llevaIdentificadorDeApple(i), !Guardia.llevaIdentificadorDeApple(p) else { return false }
        if i.hasPrefix(p + ".") || i.hasPrefix(p + "-") || i.hasPrefix(p + "_") { return true }
        guard i.split(separator: ".").count >= 3, let fabricante = Fabricante.de(bundleID: p) else { return false }
        return i.hasPrefix(fabricante.prefijo)
    }

    /// Identificadores de los ayudantes que viven dentro del paquete (login items, XPC, extensiones)
    /// y que comparten fabricante con la app. Recorrido acotado para no leer paquetes gigantes enteros.
    ///
    /// Cuando se leyó la firma, cada ayudante tiene que estar firmado por el mismo desarrollador que la app
    /// (así no vale agregarle ayudantes a una app ajena). Si la app no tiene desarrollador identificado,
    /// solo cuentan los que extienden su propio identificador.
    private static func idsAnidados(en ruta: String, principal: String?, equipo: String?, conFirma: Bool) -> [String] {
        guard let principal else { return [] }
        func aceptar(_ id: String, _ paquete: String) -> Bool {
            guard esDelMismoFabricante(id, principal: principal) else { return false }
            guard conFirma else { return true }
            if let equipo { return self.equipo(de: paquete) == equipo }
            let i = id.lowercased(), p = principal.lowercased()
            return i.hasPrefix(p + ".") || i.hasPrefix(p + "-") || i.hasPrefix(p + "_")
        }
        var encontrados: [String] = []
        var cola: [(String, Int)] = [(ruta + "/Contents", 0)]
        var visitadas = 0
        let fm = FileManager.default
        while !cola.isEmpty, visitadas < 3000 {
            let (carpeta, nivel) = cola.removeFirst()
            visitadas += 1
            guard let hijos = try? fm.contentsOfDirectory(atPath: carpeta) else { continue }
            for h in hijos {
                let completo = carpeta + "/" + h
                let ext = (h as NSString).pathExtension.lowercased()
                if ["app", "xpc", "appex"].contains(ext) {
                    let plist = NSDictionary(contentsOfFile: completo + "/Contents/Info.plist")
                        ?? NSDictionary(contentsOfFile: completo + "/Info.plist")
                    if let id = plist?["CFBundleIdentifier"] as? String, !id.isEmpty,
                       !encontrados.contains(id), aceptar(id, completo) {
                        encontrados.append(id)
                    }
                    if nivel < 5, Disco.esCarpeta(completo) { cola.append((completo + "/Contents", nivel + 2)) }
                    continue
                }
                if nivel >= 5 || ext == "lproj" || h == "_CodeSignature" || h == "Resources" && nivel > 1 { continue }
                if Disco.esCarpeta(completo) { cola.append((completo, nivel + 1)) }
            }
        }
        return encontrados.sorted()
    }
}

extension Fabricante {
    /// Segundos componentes que no identifican a un fabricante (servicios de alojamiento, plantillas).
    private static let genericos: Set<String> = [
        "github", "gitlab", "bitbucket", "sourceforge", "apple", "example", "yourcompany", "company", "electron",
        "app", "apps", "mac", "macos", "developer", "dev", "user", "me", "local", "home", "private", "personal", "test",
    ]

    static func de(bundleID: String?) -> Fabricante? {
        guard let id = bundleID?.lowercased() else { return nil }
        let partes = id.split(separator: ".").map(String.init)
        guard partes.count >= 3, partes[1].count >= 3, !genericos.contains(partes[1]) else { return nil }
        return Fabricante(prefijo: partes[0] + "." + partes[1] + ".", nombre: partes[1])
    }
}
