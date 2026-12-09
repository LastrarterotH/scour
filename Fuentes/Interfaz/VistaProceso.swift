import SwiftUI
import AppKit

// MARK: - Cosas que comparten las tres pantallas

private extension Informe {
    /// Elementos que de verdad se quitaron (sin contar cierres, avisos ni verificaciones).
    var elementosQuitados: Int {
        acciones.filter { $0.ok && ["borrar", "papelera", "dock", "llavero"].contains($0.tipo) }.count
    }

    /// Lo que de verdad no se pudo hacer: las fallidas que no son avisos de contraseña o permisos.
    var noHechas: [Accion] { fallidas.filter { $0.tipo != "aviso" } }

    /// Restantes que no tuvieron una acción fallida propia.
    var sinIntentar: [Rastro] {
        restantes.filter { r in !fallidas.contains { $0.objetivo == r.ruta } }
    }
}

private func plural(_ n: Int, _ uno: String, _ varios: String) -> String { n == 1 ? uno : varios }

/// Rótulo de sección (.rotulo): 12 semibold gris, 22 pt arriba y 7 abajo.
private struct RotuloSeccion: View {
    let texto: String
    var body: some View {
        Text(texto).font(Diseno.letra(12, .semibold)).foregroundStyle(Diseno.gris)
            .padding(.top, 22).padding(.bottom, 7)
    }
}

// MARK: - Fila de una acción del registro

/// Fila de la lista de acciones (.accion): ícono, tipo en gris, objetivo con su detalle y, a la derecha, el peso.
struct FilaAccion: View {
    let accion: Accion
    let entorno: Entorno
    var enCurso = false
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento
    @State private var atenuado = false

    private var glifo: Glifo {
        if !accion.ok { return .falla }
        switch accion.tipo {
        case "papelera", "borrar": return .papelera
        case "servicio": return .rayoTachado
        case "cerrar": return .cerrarApp
        case "dock": return .dock
        case "llavero": return .llave
        case "limpieza": return .recargar
        case "verificar": return .visto
        default: return .alerta
        }
    }

    private var color: Color {
        if !accion.ok { return Diseno.rojo }
        switch accion.tipo {
        case "verificar": return Diseno.verde
        case "omitido", "aviso": return Diseno.ambar
        default: return Diseno.gris
        }
    }

    private var etiqueta: String {
        if !accion.ok { return "Falló" }
        return accion.tipo == "servicio" ? "Servicio detenido" : Bitacora.nombreDeTipo(accion.tipo)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Group {
                if enCurso {
                    Circle().fill(Diseno.tinta).frame(width: 7, height: 7)
                        .opacity(atenuado ? 0.25 : 1)
                        .offset(y: -1)
                        .onAppear {
                            guard !sinMovimiento else { return }
                            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) { atenuado = true }
                        }
                } else {
                    Icono(glifo: glifo, tamano: 13).foregroundStyle(color).offset(y: 2)
                }
            }
            .frame(width: 18, alignment: .leading)
            Text(etiqueta)
                .font(Diseno.letra(12, enCurso ? .medium : .regular))
                .foregroundStyle(enCurso ? Diseno.tinta : Diseno.gris)
                .lineLimit(1)
                .frame(width: 104, alignment: .leading)
            VStack(alignment: .leading, spacing: 0) {
                Text(entorno.legible(accion.objetivo))
                    .font(Diseno.letra(12.5)).foregroundStyle(Diseno.tinta)
                    .lineLimit(1).truncationMode(.middle)
                    .help(accion.objetivo)
                if !accion.detalle.isEmpty {
                    Text(accion.detalle).font(Diseno.letra(11.5)).foregroundStyle(Diseno.gris)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            if accion.bytes > 0 {
                Text(Formato.bytes(accion.bytes)).font(Diseno.letra(12).monospacedDigit()).foregroundStyle(Diseno.gris)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
    }
}

/// Lista de acciones dentro de una caja (.caja con .accion), con una línea entre filas.
struct ListaAcciones: View {
    let acciones: [Accion]
    let entorno: Entorno
    /// La última fila es la que está en curso.
    var ultimaEnCurso = false

    var body: some View {
        VStack(spacing: 0) {
            ForEach(acciones) { a in
                FilaAccion(accion: a, entorno: entorno, enCurso: ultimaEnCurso && a.id == acciones.last?.id)
                    .overlay(alignment: .top) {
                        if a.id != acciones.first?.id { Rectangle().fill(Diseno.linea).frame(height: 1) }
                    }
            }
        }
        .modifier(Caja())
    }
}

// MARK: - Progreso

struct VistaProgreso: View {
    @EnvironmentObject var tienda: Tienda

    private var pendientes: [Rastro] {
        let quitadas = tienda.rutasQuitadas
        return tienda.enDesinstalacion.filter { !quitadas.contains($0.ruta) }
    }

    /// Bytes ya quitados sobre el total marcado, igual que la barra; sin total, el avance por acciones.
    private var porcentaje: Int {
        let total = Rastro.bytesTotales(de: tienda.enDesinstalacion)
        guard total > 0 else { return Int(tienda.progreso * 100) }
        let faltan = bytesPorCategoria(pendientes).reduce(Int64(0)) { $0 + $1.1 }
        return Int(max(0, min(100, Double(total - faltan) / Double(total) * 100)))
    }

    var body: some View {
        VStack(spacing: 0) {
            BarraSuperior(titulo: tienda.actual?.nombre ?? "", dato: "Eliminando")
            ScrollViewReader { lector in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 14) {
                            if let app = tienda.actual { IconoApp(ruta: app.ruta, lado: 52) }
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Eliminando \(tienda.actual?.nombre ?? "la app")…")
                                    .font(Diseno.letra(26, .bold)).tracking(-0.91)
                                    .foregroundStyle(Diseno.tinta).lineLimit(1)
                                Text("No cierres esta ventana. Si macOS pide tu contraseña, es para lo que está en zonas del sistema.")
                                    .font(Diseno.letra(12.5)).foregroundStyle(Diseno.gris)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 14)
                            (Text("\(porcentaje)").foregroundColor(Diseno.tinta)
                             + Text(" %").foregroundColor(Diseno.gris2))
                                .font(Diseno.letra(44, .semibold).monospacedDigit()).tracking(-1.98)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Huella(partes: bytesPorCategoria(pendientes),
                                   total: Rastro.bytesTotales(de: tienda.enDesinstalacion))
                            Text("La barra se vacía a medida que se quita cada parte.")
                                .font(Diseno.letra(12)).foregroundStyle(Diseno.gris)
                        }
                        .padding(.top, 22)
                        ListaAcciones(acciones: tienda.acciones, entorno: tienda.entorno, ultimaEnCurso: true)
                            .padding(.top, 18)
                        Color.clear.frame(height: 1).id("fin")
                    }
                    .padding(.horizontal, 28).padding(.top, 24).padding(.bottom, 28)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: tienda.acciones.count) { _, _ in
                    lector.scrollTo("fin", anchor: .bottom)
                }
            }
        }
    }
}

// MARK: - Resultado

/// Una cifra de la franja (.cifras): número de 24 y su nombre en gris, con línea a la izquierda salvo la primera.
private struct CifraFranja: View {
    let valor: String
    let nombre: String
    let primera: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(valor).font(Diseno.letra(24, .semibold).monospacedDigit()).tracking(-0.84)
                .foregroundStyle(Diseno.tinta).lineLimit(1).minimumScaleFactor(0.7)
            Text(nombre).font(Diseno.letra(12)).foregroundStyle(Diseno.gris).lineLimit(1)
        }
        .padding(.leading, primera ? 0 : 18).padding(.top, 14).padding(.bottom, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .leading) {
            if !primera { Rectangle().fill(Diseno.linea).frame(width: 1) }
        }
    }
}

struct VistaResultado: View {
    @EnvironmentObject var tienda: Tienda

    var body: some View {
        if let informe = tienda.informe {
            VStack(spacing: 0) {
                BarraSuperior(titulo: informe.app.nombre,
                              dato: (informe.limpio ? "Eliminada " : "Eliminada en parte, ") + Formato.fechaRelativa(informe.fecha).lowercased())
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if !tienda.accesoTotal && !informe.limpio { AvisoAcceso().padding(.bottom, 22) }
                        encabezado(informe)
                        if !informe.noHechas.isEmpty || informe.faltoContrasena { tarjetaInvertida(informe).padding(.top, 20) }
                        cifras(informe).padding(.top, (informe.noHechas.isEmpty && !informe.faltoContrasena) ? 22 : 20)
                        if informe.modo == .papelera && informe.bytesLiberados > 0 {
                            HStack(spacing: 7) {
                                Icono(glifo: .papelera, tamano: 13)
                                Text("Todo quedó en la Papelera. El espacio se libera cuando la vacíes; hasta entonces puedes recuperarlo.")
                            }
                            .font(Diseno.letra(12)).foregroundStyle(Diseno.gris)
                            .padding(.top, 10)
                        }
                        if !informe.sinIntentar.isEmpty { sigueEnElDisco(informe.sinIntentar) }
                        RotuloSeccion(texto: "Todo lo que se hizo")
                        ListaAcciones(acciones: informe.acciones, entorno: tienda.entorno)
                    }
                    .padding(.horizontal, 28).padding(.top, 24).padding(.bottom, 28)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                barraInferior(informe)
            }
        }
    }

    private func encabezado(_ informe: Informe) -> some View {
        let nombre = informe.app.nombre
        let faltan = informe.noHechas.count + informe.sinIntentar.count
        let titulo = informe.limpio ? "\(nombre) ya no está en tu Mac."
            : faltan == 0 ? "No se pudo terminar de eliminar \(nombre)."
            : "\(plural(faltan, "Quedó", "Quedaron")) \(faltan) \(plural(faltan, "cosa", "cosas")) de \(nombre)."
        let quitados = informe.elementosQuitados
        let bajada = informe.limpio
            ? "Una segunda búsqueda confirmó que no quedó ningún rastro propio de la app."
            : "Se \(plural(quitados, "quitó", "quitaron")) \(quitados) \(plural(quitados, "elemento", "elementos")). "
                + (informe.faltoContrasena ? "Lo que falta necesita tu contraseña de administrador."
                                           : "Revisa lo que quedó para volver a intentarlo.")
        return HStack(alignment: .top, spacing: 14) {
            Circle().fill(informe.limpio ? Diseno.tinta : Diseno.ambar).frame(width: 40, height: 40)
                .overlay(Icono(glifo: informe.limpio ? .marca : .admiracion, tamano: 20, trazo: 2).foregroundStyle(.white))
            VStack(alignment: .leading, spacing: 5) {
                Text(titulo).font(Diseno.letra(30, .bold)).tracking(-1.2)
                    .foregroundStyle(Diseno.tinta).fixedSize(horizontal: false, vertical: true)
                Text(bajada).font(Diseno.letra(13.5)).foregroundStyle(Diseno.gris)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Tarjeta invertida (.invertida) con lo que no se pudo hacer y, si faltó la contraseña, cómo reintentarlo.
    private func tarjetaInvertida(_ informe: Informe) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Icono(glifo: .equis, tamano: 14)
                Text("No se pudo hacer").font(Diseno.letra(13, .semibold))
                Spacer(minLength: 8)
                if informe.faltoContrasena {
                    Button("Intentar de nuevo con contraseña") { tienda.reintentarConContrasena() }
                        .buttonStyle(BotonSobreTinta())
                }
            }
            .frame(height: 28)
            ForEach(informe.noHechas) { a in
                VStack(alignment: .leading, spacing: 2) {
                    Text(tienda.entorno.legible(a.objetivo)).font(Diseno.letra(12.5)).lineLimit(2).truncationMode(.middle)
                    if !a.detalle.isEmpty {
                        Text(a.detalle).font(Diseno.letra(12)).foregroundStyle(Color.white.opacity(0.62))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10)
                .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.14)).frame(height: 1) }
                .padding(.top, 10)
            }
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Diseno.tinta))
    }

    private func cifras(_ informe: Informe) -> some View {
        let quitados = informe.elementosQuitados
        let partes = Formato.fechaRelativa(informe.fecha).components(separatedBy: ", ")
        let hora = partes.last ?? ""
        let dia = partes.dropLast().joined(separator: ", ")
        let modo = informe.modo == .papelera ? "a la Papelera" : "definitivo"
        return HStack(spacing: 0) {
            CifraFranja(valor: "\(quitados)", nombre: plural(quitados, "elemento quitado", "elementos quitados"), primera: true)
            CifraFranja(valor: Formato.bytes(informe.bytesLiberados),
                        nombre: informe.modo == .papelera ? "en la Papelera" : "borrados para siempre", primera: false)
            CifraFranja(valor: Formato.segundos(informe.duracion), nombre: "de trabajo", primera: false)
            CifraFranja(valor: hora, nombre: "\(dia), \(modo)", primera: false)
        }
        .overlay(alignment: .top) { Rectangle().fill(Diseno.linea).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(Diseno.linea).frame(height: 1) }
    }

    private func sigueEnElDisco(_ lista: [Rastro]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            RotuloSeccion(texto: "Lo que sigue en el disco")
            Text("No estaba marcado, o volvió a aparecer después de borrarlo.")
                .font(Diseno.letra(12)).foregroundStyle(Diseno.gris).padding(.bottom, 8)
            VStack(spacing: 0) {
                ForEach(lista) { r in
                    HStack(spacing: 8) {
                        Circle().fill(Diseno.tono(r.categoria)).frame(width: 7, height: 7)
                        Text(r.clase == .archivo ? tienda.entorno.legible(r.ruta) : r.ruta)
                            .font(Diseno.letra(12.5)).foregroundStyle(Diseno.tinta)
                            .lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .overlay(alignment: .top) {
                        if r.id != lista.first?.id { Rectangle().fill(Diseno.linea).frame(height: 1) }
                    }
                }
            }
            .modifier(Caja())
        }
    }

    private func barraInferior(_ informe: Informe) -> some View {
        BarraInferior {
            if informe.archivo != nil {
                Button("Abrir el registro") { tienda.abrirRegistro(informe) }.buttonStyle(BotonComun())
                Button("Mostrar en el Finder") { tienda.mostrarEnFinder(informe.archivo!) }.buttonStyle(BotonComun())
            }
            Spacer(minLength: 0)
            if informe.limpio {
                Button { tienda.cerrarResultado() } label: {
                    HStack(spacing: 6) { Text("Listo"); Text("↩").font(Diseno.letra(11.5)).opacity(0.6) }
                }
                .buttonStyle(BotonPrincipal(grande: true))
                .keyboardShortcut(.defaultAction)
            } else {
                Button("Listo") { tienda.cerrarResultado() }.buttonStyle(BotonComun(grande: true))
                Button("Revisar lo que quedó") { tienda.volverABuscar() }
                    .buttonStyle(BotonPrincipal(grande: true))
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}

/// Botón blanco sobre la tarjeta invertida (.invertida .btn): fondo blanco, letra de tinta, semibold.
private struct BotonSobreTinta: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Diseno.letra(12.5, .semibold))
            .foregroundStyle(Diseno.tinta)
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.white))
            .opacity(configuration.isPressed ? 0.88 : 1)
            .contentShape(Rectangle())
    }
}

// MARK: - Historial

struct VistaHistorial: View {
    @EnvironmentObject var tienda: Tienda
    @State private var abierto: String?

    init(abiertoAlInicio: String? = nil) {
        _abierto = State(initialValue: abiertoAlInicio)
    }

    var body: some View {
        VStack(spacing: 0) {
            BarraSuperior(titulo: "Historial")
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if tienda.historial.isEmpty {
                        Text("Todavía no hay eliminaciones.")
                            .font(Diseno.letra(30, .bold)).tracking(-1.2).foregroundStyle(Diseno.tinta)
                        Text("Cuando quites una app, su registro aparece aquí con todo lo que se hizo.")
                            .font(Diseno.letra(13)).foregroundStyle(Diseno.gris).padding(.top, 4)
                    } else {
                        let total = tienda.historial.reduce(Int64(0)) { $0 + $1.bytesLiberados }
                        let masAntiguo = tienda.historial.map(\.fecha).min() ?? Date()
                        Text(Bitacora.tituloHistorial(tienda.historial.count))
                            .font(Diseno.letra(30, .bold)).tracking(-1.2).foregroundStyle(Diseno.tinta)
                        Text("\(Formato.bytes(total)) quitados desde el \(Formato.dia(masAntiguo)). Cada registro también queda guardado como archivo de texto.")
                            .font(Diseno.letra(13)).foregroundStyle(Diseno.gris).padding(.top, 4)
                        VStack(spacing: 0) {
                            ForEach(tienda.historial) { informe in
                                FilaHistorial(informe: informe, abierto: abierto == informe.id, primera: informe.id == tienda.historial.first?.id) {
                                    abierto = abierto == informe.id ? nil : informe.id
                                }
                            }
                        }
                        .modifier(Caja())
                        .padding(.top, 18)
                    }
                }
                .padding(.horizontal, 28).padding(.top, 24).padding(.bottom, 28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct FilaHistorial: View {
    @EnvironmentObject var tienda: Tienda
    let informe: Informe
    let abierto: Bool
    let primera: Bool
    let alternar: () -> Void

    private var icono: NSImage? {
        Bitacora.porDefecto.rutaIcono(de: informe).flatMap { NSImage(contentsOfFile: $0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: alternar) {
                HStack(spacing: 12) {
                    Icono(glifo: abierto ? .chev : .chevDer, tamano: 12).foregroundStyle(Diseno.gris).frame(width: 14)
                    Group {
                        if let icono {
                            Image(nsImage: icono).resizable().interpolation(.high)
                                .frame(width: 32, height: 32)
                        } else {
                            IconoNeutro(lado: 32)
                        }
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(informe.app.nombre).font(Diseno.letra(13, .semibold)).foregroundStyle(Diseno.tinta).lineLimit(1)
                        Text(Formato.fechaRelativa(informe.fecha)).font(Diseno.letra(12).monospacedDigit()).foregroundStyle(Diseno.gris)
                    }
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(Formato.bytes(informe.bytesLiberados)).font(Diseno.letra(12.5).monospacedDigit()).foregroundStyle(Diseno.tinta)
                        Text(informe.modo == .papelera ? "A la Papelera" : "Definitivo")
                            .font(Diseno.letra(12)).foregroundStyle(Diseno.gris)
                    }
                    Icono(glifo: informe.limpio ? .visto : .alerta, tamano: 16)
                        .foregroundStyle(informe.limpio ? Diseno.verde : Diseno.ambar)
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if abierto { detalle }
        }
        .overlay(alignment: .top) {
            if !primera { Rectangle().fill(Diseno.linea).frame(height: 1) }
        }
    }

    private var detalle: some View {
        let quitados = informe.acciones.filter { $0.ok && ["borrar", "papelera", "dock", "llavero"].contains($0.tipo) }.count
        let destino = informe.modo == .papelera ? "a la Papelera" : "borrados"
        let nota = "\(quitados) \(plural(quitados, "elemento", "elementos")) \(destino), \(Formato.bytes(informe.bytesLiberados)), en \(Formato.segundos(informe.duracion)). "
            + (informe.limpio ? "La segunda búsqueda no encontró nada." : Bitacora.detalle(informe))
        return VStack(alignment: .leading, spacing: 0) {
            if let ficha = informe.ficha {
                Text(ficha.frase(nombre: informe.app.nombre) + " " + ficha.veredicto.texto)
                    .font(Diseno.letra(12.5)).lineSpacing(3).foregroundStyle(Diseno.tinta)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(nota).font(Diseno.letra(12.5)).lineSpacing(3).foregroundStyle(Diseno.gris)
                .fixedSize(horizontal: false, vertical: true).padding(.top, ficha4 ? 4 : 0)
            ListaAcciones(acciones: informe.acciones, entorno: tienda.entorno).padding(.top, 10)
            if informe.archivo != nil {
                HStack(spacing: 8) {
                    Button("Abrir el registro") { tienda.abrirRegistro(informe) }.buttonStyle(BotonComun())
                    Button("Mostrar en el Finder") { tienda.mostrarEnFinder(informe.archivo!) }.buttonStyle(BotonComun())
                }
                .padding(.top, 10)
            }
        }
        .padding(.leading, 72).padding(.trailing, 14).padding(.top, 4).padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var ficha4: Bool { informe.ficha != nil }
}
