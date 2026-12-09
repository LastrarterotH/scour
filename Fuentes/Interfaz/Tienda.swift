import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct AppListada: Identifiable, Hashable {
    var identidad: IdentidadApp
    var bytes: Int64? = nil
    var id: String { identidad.ruta }
}

enum Fase: Equatable { case inicio, buscando, lista, desinstalando, terminado }
enum Panel: Equatable { case apps, historial }

/// Estado de la ventana. Todo el trabajo pesado corre fuera del hilo principal
/// y vuelve a él solo para publicar resultados.
final class Tienda: ObservableObject {
    static let idPropio = Marca.identificador

    @Published var apps: [AppListada] = []
    @Published var busqueda = ""
    @Published var ordenPorTamano = false
    @Published var actual: IdentidadApp? = nil
    @Published var fase: Fase = .inicio
    @Published var panel: Panel = .apps
    @Published var rastros: [Rastro] = []
    /// Lo que se averiguó de la app elegida: quién la hizo y qué es.
    @Published var ficha: Ficha? = nil
    @Published var marcados: Set<String> = []
    @Published var midiendo = false
    @Published var pidiendoConfirmacion = false
    @Published var enDesinstalacion: [Rastro] = []
    @Published var acciones: [Accion] = []
    @Published var progreso: Double = 0
    @Published var informe: Informe? = nil
    @Published var historial: [Informe] = []
    @Published var accesoTotal = true

    let entorno = Entorno.real
    private var generacion = 0
    private var firmadas: [IdentidadApp] = []
    private var otras: [IdentidadApp] = []

    // MARK: Apps

    var cantidadApps: Int { apps.count }

    var appsVisibles: [AppListada] {
        let texto = busqueda.trimmingCharacters(in: .whitespaces)
        var lista = apps
        if !texto.isEmpty {
            lista = lista.filter { $0.identidad.nombre.localizedCaseInsensitiveContains(texto) }
        }
        if ordenPorTamano {
            lista.sort { ($0.bytes ?? -1) > ($1.bytes ?? -1) }
        } else {
            lista.sort { $0.identidad.nombre.localizedStandardCompare($1.identidad.nombre) == .orderedAscending }
        }
        return lista
    }

    /// Carga la lista de apps instaladas. Con `soloNuevas`, no vuelve a medir las que ya tenían tamaño.
    func cargarApps(soloNuevas: Bool = false) {
        let escaner = Escaner(entorno: entorno)
        let medidas = soloNuevas ? Set(apps.filter { $0.bytes != nil }.map(\.id)) : []
        DispatchQueue.global(qos: .userInitiated).async {
            let rapidas = escaner.appsInstaladas(conFirma: false).filter { $0.bundleID != Tienda.idPropio }
            DispatchQueue.main.async {
                let previos = Dictionary(self.apps.map { ($0.id, $0.bytes) }, uniquingKeysWith: { a, _ in a })
                self.apps = rapidas.map { AppListada(identidad: $0, bytes: previos[$0.ruta] ?? nil) }
            }
            let firmadas = escaner.appsInstaladas(conFirma: true)
            DispatchQueue.main.async { self.firmadas = firmadas }
            for a in rapidas where !medidas.contains(a.ruta) {
                let b = Disco.tamano(a.ruta)
                DispatchQueue.main.async {
                    if let i = self.apps.firstIndex(where: { $0.id == a.ruta }) { self.apps[i].bytes = b }
                }
            }
        }
    }

    /// Al volver a la ventana: si se instaló o se quitó una app fuera de Scour, recarga la lista.
    /// Leer las carpetas de Aplicaciones es liviano; medir tamaños no, por eso solo se miden las nuevas.
    func refrescarSiCambio() {
        guard !apps.isEmpty, fase != .desinstalando else { return }
        let escaner = Escaner(entorno: entorno)
        DispatchQueue.global(qos: .utility).async {
            let rutas = Set(escaner.appsInstaladas(conFirma: false)
                .filter { $0.bundleID != Tienda.idPropio }.map(\.ruta))
            DispatchQueue.main.async {
                guard self.fase != .desinstalando, rutas != Set(self.apps.map(\.id)) else { return }
                self.cargarApps(soloNuevas: true)
            }
        }
    }

    func elegirOtra() {
        let panelAbrir = NSOpenPanel()
        panelAbrir.title = "Elegir una app"
        panelAbrir.prompt = "Elegir"
        panelAbrir.allowedContentTypes = [.applicationBundle]
        panelAbrir.directoryURL = URL(fileURLWithPath: "/Applications")
        panelAbrir.allowsMultipleSelection = false
        guard panelAbrir.runModal() == .OK, let url = panelAbrir.url else { return }
        elegir(ruta: url.path)
    }

    /// Elige una app por su ruta (el panel de "Elegir otra app…" y soltar una app sobre la ventana).
    func elegir(ruta: String) {
        guard let app = IdentidadApp.leer(ruta: ruta, conFirma: false) else { return }
        if app.bundleID == Tienda.idPropio { return }
        seleccionar(app)
    }

    // MARK: Búsqueda de rastros

    func seleccionar(_ app: IdentidadApp) {
        guard fase != .desinstalando else { return }
        if reintento?.app != app.ruta { reintento = nil }
        generacion += 1
        let g = generacion
        actual = app
        panel = .apps
        informe = nil
        rastros = []
        marcados = []
        acciones = []
        midiendo = false
        ficha = nil
        let analisis = Analisis(entorno: entorno)
        if app.esDeApple {
            fase = .lista
            DispatchQueue.global(qos: .userInitiated).async {
                let ficha = analisis.analizar(app)
                DispatchQueue.main.async {
                    guard g == self.generacion else { return }
                    self.ficha = ficha
                }
            }
            return
        }
        fase = .buscando
        let escaner = Escaner(entorno: entorno)
        let conocidas = firmadas
        DispatchQueue.global(qos: .userInitiated).async {
            // El análisis es rápido y va primero: la ficha aparece mientras sigue la búsqueda de rastros.
            let ficha = analisis.analizar(app)
            DispatchQueue.main.async {
                guard g == self.generacion else { return }
                self.ficha = ficha
            }
            let todas = conocidas.isEmpty ? escaner.appsInstaladas(conFirma: true) : conocidas
            var completa = todas.first { $0.ruta == app.ruta } ?? IdentidadApp.leer(ruta: app.ruta) ?? app
            if completa.teamID == nil { completa.teamID = app.teamID }
            let otras = todas.filter { $0.ruta != app.ruta }
            let encontrados = escaner.buscar(app: completa, otras: otras, medirTamanos: false)
            DispatchQueue.main.async {
                guard g == self.generacion else { return }
                self.actual = completa
                self.otras = otras
                self.rastros = encontrados
                self.marcados = Set(encontrados.filter { $0.certeza == .propia }.map(\.id))
                self.fase = .lista
                self.midiendo = true
            }
            // Los tamaños llegan después, en tandas, para no frenar la lista.
            var tanda: [(String, Int64)] = []
            var ultimo = Date()
            func publicar(_ final: Bool) {
                let envio = tanda
                tanda = []
                ultimo = Date()
                DispatchQueue.main.async {
                    guard g == self.generacion else { return }
                    var copia = self.rastros
                    for (id, bytes) in envio {
                        if let i = copia.firstIndex(where: { $0.id == id }) { copia[i].bytes = bytes }
                    }
                    self.rastros = copia
                    if final {
                        self.midiendo = false
                        self.aplicarReintento(de: app.ruta)
                    }
                }
            }
            for r in encontrados where r.clase == .archivo {
                tanda.append((r.id, Disco.tamano(r.ruta)))
                if Date().timeIntervalSince(ultimo) > 0.25 { publicar(false) }
            }
            publicar(true)
        }
    }

    func volverABuscar() {
        guard let app = actual else { return }
        fase = .inicio
        seleccionar(app)
    }

    /// Lo que falló o quedó sin intentar, para volver a ofrecerlo cuando termine la nueva búsqueda.
    private var reintento: (app: String, rutas: Set<String>)? = nil

    /// "Intentar de nuevo con contraseña": busca otra vez y, al terminar, marca solo lo que faltó y abre la confirmación.
    func reintentarConContrasena() {
        guard let informe, let app = actual else { return }
        let rutas = Set(informe.fallidas.map(\.objetivo) + informe.restantes.map(\.ruta))
        reintento = (app.ruta, rutas)
        volverABuscar()
    }

    /// Se llama al terminar la búsqueda (con los tamaños ya publicados). Sin coincidencias no abre la hoja.
    private func aplicarReintento(de ruta: String) {
        guard let pendiente = reintento else { return }
        reintento = nil
        guard fase == .lista, panel == .apps, pendiente.app == ruta else { return }
        let ids = Set(rastros.filter { pendiente.rutas.contains($0.ruta) }.map(\.id))
        guard !ids.isEmpty else { return }
        marcados = ids
        pidiendoConfirmacion = true
    }

    // MARK: Selección

    var seleccion: [Rastro] { rastros.filter { marcados.contains($0.id) } }
    var bytesMarcados: Int64 { Rastro.bytesTotales(de: seleccion) }
    var pideContrasena: Bool { seleccion.contains { $0.requiereAdmin } }

    func alternar(_ r: Rastro) {
        if marcados.contains(r.id) { marcados.remove(r.id) } else { marcados.insert(r.id) }
    }

    func marcar(_ lista: [Rastro], _ valor: Bool) {
        for r in lista {
            if valor { marcados.insert(r.id) } else { marcados.remove(r.id) }
        }
    }

    var appAbierta: Bool {
        guard let app = actual else { return false }
        return NSWorkspace.shared.runningApplications.contains {
            $0.bundleURL?.path == app.ruta
        }
    }

    // MARK: Ficha

    /// Lo que la ficha necesita saber del momento: si la app está abierta y qué servicios de arranque tiene.
    var contextoFicha: ContextoFicha {
        guard let app = actual else {
            return ContextoFicha(abierta: nil, serviciosDeArranque: nil, ayudanteConPrivilegios: false)
        }
        let buscado = fase == .lista && !app.esDeApple
        return ContextoFicha(abierta: appAbierta,
                             serviciosDeArranque: buscado ? rastros.filter { $0.certeza == .propia && $0.etiquetaLaunchd != nil }.count : nil,
                             ayudanteConPrivilegios: !app.ayudantes.isEmpty,
                             version: app.version, identificador: app.bundleID, ubicacion: entorno.abreviar(app.ruta))
    }

    /// Abre en el navegador una búsqueda con el nombre de la app y de su creador.
    func buscarEnLaWeb() {
        guard let app = actual else { return }
        var terminos = [app.nombre]
        if let creador = ficha?.creador, !app.nombre.localizedCaseInsensitiveContains(creador) { terminos.append(creador) }
        terminos.append("app Mac")
        var partes = URLComponents(string: "https://www.google.com/search")
        partes?.queryItems = [URLQueryItem(name: "q", value: terminos.joined(separator: " "))]
        if let url = partes?.url { NSWorkspace.shared.open(url) }
    }

    // MARK: Desinstalación

    func desinstalar(modo: Modo) {
        guard let app = actual, fase == .lista else { return }
        let elegidos = seleccion
        guard !elegidos.isEmpty else { return }
        pidiendoConfirmacion = false
        enDesinstalacion = elegidos
        acciones = []
        progreso = 0
        fase = .desinstalando
        let otras = self.otras
        let entorno = self.entorno
        let ficha = self.ficha
        let png = IconoApp.png(ruta: app.ruta)
        let motor = Desinstalador(entorno: entorno, ejecutorAdmin: GuionAdmin.ejecutorReal)
        DispatchQueue.global(qos: .userInitiated).async {
            var informe = motor.ejecutar(app: app, otras: otras, seleccion: elegidos, modo: modo) { accion, fraccion in
                DispatchQueue.main.async {
                    self.acciones.append(accion)
                    self.progreso = fraccion
                }
            }
            informe.ficha = ficha
            informe.archivo = try? Bitacora.porDefecto.guardar(informe, entorno: entorno, icono: png)
            DispatchQueue.main.async {
                self.informe = informe
                self.fase = .terminado
                self.cargarApps()
                self.cargarHistorial()
                self.revisarAcceso()
            }
        }
    }

    func cerrarResultado() {
        generacion += 1
        actual = nil
        informe = nil
        ficha = nil
        rastros = []
        marcados = []
        acciones = []
        fase = .inicio
    }

    /// Rutas ya quitadas durante la desinstalación en curso (para vaciar la huella en vivo).
    var rutasQuitadas: Set<String> {
        Set(acciones.filter { $0.ok && ($0.tipo == "borrar" || $0.tipo == "papelera") }.map(\.objetivo))
    }

    // MARK: Historial y permisos

    func cargarHistorial() {
        DispatchQueue.global(qos: .utility).async {
            let lista = Bitacora.porDefecto.listar()
            DispatchQueue.main.async { self.historial = lista }
        }
    }

    func revisarAcceso() {
        accesoTotal = Tienda.tieneAccesoTotal()
    }

    /// macOS solo deja leer esta base de datos a las apps con "Acceso total al disco".
    static func tieneAccesoTotal() -> Bool {
        let ruta = NSHomeDirectory() + "/Library/Application Support/com.apple.TCC/TCC.db"
        guard let lector = FileHandle(forReadingAtPath: ruta) else { return false }
        try? lector.close()
        return true
    }

    func abrirAjustesDePrivacidad() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    func mostrarEnFinder(_ ruta: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: ruta)])
    }

    func abrirRegistro(_ informe: Informe) {
        guard let json = informe.archivo else { return }
        let texto = (json as NSString).deletingPathExtension + ".txt"
        NSWorkspace.shared.open(URL(fileURLWithPath: Disco.existe(texto) ? texto : json))
    }
}

/// Bytes por categoría, en el orden fijo de las categorías, sin contar dos veces lo anidado.
func bytesPorCategoria(_ lista: [Rastro]) -> [(Categoria, Int64)] {
    var suma: [Categoria: Int64] = [:]
    for r in Rastro.raices(de: lista) where r.clase == .archivo {
        suma[r.categoria, default: 0] += r.bytes
    }
    return Categoria.allCases.compactMap { c in
        guard let b = suma[c], b > 0 else { return nil }
        return (c, b)
    }
}
