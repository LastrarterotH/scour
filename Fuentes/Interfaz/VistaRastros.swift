import SwiftUI
import AppKit

struct VistaRastros: View {
    @EnvironmentObject var tienda: Tienda

    private var propios: [Rastro] { tienda.rastros.filter { $0.certeza == .propia } }
    private var dudosos: [Rastro] { tienda.rastros.filter { $0.certeza == .revisar && !$0.compartido } }
    private var compartidos: [Rastro] { tienda.rastros.filter { $0.certeza == .revisar && $0.compartido } }

    var body: some View {
        if let app = tienda.actual {
            let lista = tienda.fase == .lista && !app.esDeApple
            VStack(spacing: 0) {
                barraSuperior(app, lista: lista)
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if !tienda.accesoTotal { AvisoAcceso().padding(.bottom, 22) }
                        CabeceraApp(app: app,
                                    peso: lista ? (tienda.midiendo && tienda.bytesMarcados == 0 ? "…" : Formato.bytes(tienda.bytesMarcados)) : nil,
                                    bajoPeso: lista ? (tienda.midiendo ? "midiendo…" : "marcado para quitar") : nil)
                        if let ficha = tienda.ficha {
                            AnalisisApp(ficha: ficha).padding(.top, 20)
                        }
                        if app.esDeApple {
                            notaApple.padding(.top, 26)
                        } else if !lista {
                            HStack(spacing: 10) {
                                ProgressView().controlSize(.small)
                                Text("Buscando todo lo que dejó \(app.nombre)…")
                                    .font(Diseno.letra(13)).foregroundStyle(Diseno.gris)
                            }
                            .padding(.top, 26)
                        } else {
                            VStack(alignment: .leading, spacing: 0) {
                                Huella(partes: bytesPorCategoria(tienda.seleccion))
                                LeyendaHuella(partes: bytesPorCategoria(tienda.seleccion)).padding(.top, 9)
                            }
                            .padding(.top, 22)
                            ForEach(Categoria.allCases, id: \.self) { categoria in
                                let items = propios.filter { $0.categoria == categoria }
                                if !items.isEmpty {
                                    SeccionRastros(titulo: categoria.titulo, color: Diseno.tono(categoria), nota: nil, items: items)
                                }
                            }
                            if !dudosos.isEmpty {
                                SeccionRastros(titulo: "Para revisar", color: Diseno.tonoRevisar,
                                               nota: "No es seguro que sean de esta app. Márcalos solo si los reconoces.",
                                               items: dudosos)
                            }
                            if !compartidos.isEmpty {
                                SeccionRastros(titulo: "Compartido con otras apps", color: Diseno.tonoCompartido,
                                               nota: "Los usa el mismo fabricante para varias apps. Si los quitas, las otras pueden fallar.",
                                               items: compartidos, plegadaAlInicio: true)
                            }
                        }
                    }
                    .padding(.horizontal, 28).padding(.top, 24).padding(.bottom, 28)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if lista { barraDeAccion }
            }
        }
    }

    /// Nombre de la app y, en gris, la carpeta que la contiene; a la derecha, buscar en la web y volver a buscar.
    private func barraSuperior(_ app: IdentidadApp, lista: Bool) -> some View {
        BarraSuperior(titulo: app.nombre, dato: tienda.entorno.abreviar((app.ruta as NSString).deletingLastPathComponent)) {
            if tienda.ficha != nil {
                Button { tienda.buscarEnLaWeb() } label: {
                    HStack(spacing: 6) { Icono(glifo: .globo, tamano: 14); Text("Buscar en la web") }
                }
                .buttonStyle(BotonComun())
                .help("Abre una búsqueda con el nombre de la app y de su creador")
            }
            if lista {
                Button { tienda.volverABuscar() } label: {
                    HStack(spacing: 6) { Icono(glifo: .recargar, tamano: 14); Text("Volver a buscar") }
                }
                .buttonStyle(BotonComun())
            }
        }
    }

    private var barraDeAccion: some View {
        BarraInferior {
            VStack(alignment: .leading, spacing: 2) {
                Text(tienda.marcados.count == 1 ? "1 elemento marcado" : "\(tienda.marcados.count) elementos marcados")
                    .font(Diseno.letra(13, .semibold)).foregroundStyle(Diseno.tinta)
                if tienda.pideContrasena {
                    HStack(spacing: 5) {
                        Icono(glifo: .candado, tamano: 12)
                        Text("Pedirá tu contraseña de administrador una sola vez")
                    }
                    .font(Diseno.letra(12)).foregroundStyle(Diseno.gris)
                }
            }
            Spacer(minLength: 0)
            Button { tienda.pidiendoConfirmacion = true } label: {
                HStack(spacing: 6) {
                    Text("Eliminar…")
                    Text("↩").font(Diseno.letra(11.5)).opacity(0.6)
                }
            }
            .buttonStyle(BotonEliminar(grande: true))
            .disabled(tienda.marcados.isEmpty)
            .keyboardShortcut(.defaultAction)
        }
    }

    private var notaApple: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(Marca.nombre) no elimina las apps de Apple.")
                .font(Diseno.letra(15, .semibold)).foregroundStyle(Diseno.tinta)
            Text("Varias son parte de macOS y el sistema las protege. Las que sí se pueden quitar (como Pages o GarageBand) se eliminan desde el Finder o Launchpad.")
                .font(Diseno.letra(13)).foregroundStyle(Diseno.gris)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 520, alignment: .leading)
        }
    }
}

// MARK: - Sección y fila

struct SeccionRastros: View {
    @EnvironmentObject var tienda: Tienda
    let titulo: String
    let color: Color
    let nota: String?
    let items: [Rastro]
    var plegadaAlInicio = false

    @State private var plegada: Bool? = nil
    @State private var completa = false
    private let tope = 8

    private var estaPlegada: Bool { plegada ?? plegadaAlInicio }
    private var marcadosAqui: Int { items.filter { tienda.marcados.contains($0.id) }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Button {
                    plegada = !estaPlegada
                } label: {
                    HStack(spacing: 8) {
                        Icono(glifo: estaPlegada ? .chevDer : .chev, tamano: 12).foregroundStyle(Diseno.gris)
                        RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 3, height: 14)
                        Text(titulo).font(Diseno.letra(13, .semibold)).tracking(-0.065).foregroundStyle(Diseno.tinta)
                        Text("\(marcadosAqui) de \(items.count)")
                            .font(Diseno.letra(12).monospacedDigit()).foregroundStyle(Diseno.gris)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
                Text(Formato.bytes(Rastro.bytesTotales(de: items)))
                    .font(Diseno.letra(12).monospacedDigit()).foregroundStyle(Diseno.gris)
                Button(marcadosAqui == items.count ? "Desmarcar todo" : "Marcar todo") {
                    tienda.marcar(items, marcadosAqui != items.count)
                }
                .buttonStyle(Enlace())
                .padding(.leading, 0)
            }
            .frame(height: 24)
            .padding(.bottom, 6)
            if let nota, !estaPlegada {
                Text(nota).font(Diseno.letra(12)).foregroundStyle(Diseno.gris)
                    .padding(.leading, 31).padding(.top, -2).padding(.bottom, 8)
            }
            if !estaPlegada {
                VStack(spacing: 0) {
                    let visibles = completa ? items : Array(items.prefix(tope))
                    ForEach(visibles) { r in
                        if r.id != visibles.first?.id { Rectangle().fill(Diseno.linea).frame(height: 1) }
                        FilaRastro(rastro: r, marcado: tienda.marcados.contains(r.id))
                    }
                    if items.count > tope {
                        Rectangle().fill(Diseno.linea).frame(height: 1)
                        Button(completa ? "Mostrar menos" : "Mostrar los otros \(items.count - tope)") { completa.toggle() }
                            .buttonStyle(Enlace())
                            .padding(.vertical, 9).padding(.leading, 12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .modifier(Caja())
            }
        }
        .padding(.top, 20)
    }
}

struct FilaRastro: View {
    @EnvironmentObject var tienda: Tienda
    let rastro: Rastro
    let marcado: Bool
    @State private var encima = false

    private var titulo: String {
        switch rastro.clase {
        case .archivo: return tienda.entorno.legible(rastro.ruta)
        case .dock: return "Ícono en el Dock"
        case .llavero: return rastro.cuenta.map { "\(rastro.ruta) (\($0))" } ?? rastro.ruta
        }
    }

    private var glifo: Glifo {
        switch rastro.clase {
        case .dock: return .dock
        case .llavero: return .llave
        case .archivo:
            if rastro.etiquetaLaunchd != nil { return .rayo }
            return Disco.esCarpeta(rastro.ruta) ? .carpeta : .documento
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Toggle(isOn: Binding(get: { marcado }, set: { _ in tienda.alternar(rastro) })) { EmptyView() }
                .toggleStyle(Casilla())
                .padding(.trailing, -8)
            if rastro.clase == .archivo, rastro.ruta.hasSuffix(".app") {
                IconoApp(ruta: rastro.ruta, lado: 18).frame(width: 15)
            } else {
                Icono(glifo: glifo, tamano: 15, trazo: 1.5).foregroundStyle(Diseno.gris).frame(width: 15)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(titulo)
                    .font(Diseno.letra(13)).foregroundStyle(Diseno.tinta)
                    .lineLimit(1).truncationMode(.middle)
                    .help(rastro.clase == .archivo ? rastro.ruta : titulo)
                Text(rastro.motivo)
                    .font(Diseno.letra(11.5)).foregroundStyle(Diseno.gris)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            if rastro.requiereAdmin {
                Icono(glifo: .candado, tamano: 12).foregroundStyle(Diseno.gris2)
                    .help("Necesita contraseña de administrador")
            }
            if rastro.clase == .archivo {
                Button {
                    tienda.mostrarEnFinder(rastro.ruta)
                } label: {
                    Icono(glifo: .lupa, tamano: 14)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Diseno.gris)
                .opacity(encima ? 1 : 0)
                .help("Mostrar en el Finder")
                Text(rastro.bytes > 0 ? Formato.bytes(rastro.bytes) : (tienda.midiendo ? "…" : "0 KB"))
                    .font(Diseno.letra(12).monospacedDigit()).foregroundStyle(Diseno.gris)
                    .frame(width: 70, alignment: .trailing)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .contentShape(Rectangle())
        .onHover { encima = $0 }
    }
}

// MARK: - Confirmación

struct HojaConfirmacion: View {
    @EnvironmentObject var tienda: Tienda
    @State private var modo: Modo = .papelera

    var body: some View {
        let app = tienda.actual
        let cuantos = tienda.marcados.count
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                if let app { IconoApp(ruta: app.ruta, lado: 44) }
                VStack(alignment: .leading, spacing: 2) {
                    Text("¿Eliminar \(app?.nombre ?? "la app")?")
                        .font(Diseno.letra(20, .bold)).tracking(-0.6).foregroundStyle(Diseno.tinta)
                    Text("Se \(cuantos == 1 ? "quitará 1 elemento" : "quitarán \(cuantos) elementos") (\(Formato.bytes(tienda.bytesMarcados))).")
                        .font(Diseno.letra(13)).foregroundStyle(Diseno.gris)
                }
            }
            VStack(spacing: 8) {
                OpcionModo(titulo: "Mover a la Papelera", detalle: "Puedes recuperar todo hasta que la vacíes. El espacio se libera al vaciarla.",
                           elegida: modo == .papelera) { modo = .papelera }
                OpcionModo(titulo: "Borrar definitivamente", detalle: "Libera el espacio ahora. No se puede deshacer.",
                           elegida: modo == .definitivo) { modo = .definitivo }
            }
            .padding(.top, 18)
            VStack(alignment: .leading, spacing: 6) {
                if tienda.appAbierta { nota(.cerrarApp, "La app está abierta: se cerrará antes de quitarla.") }
                if tienda.pideContrasena { nota(.candado, "macOS pedirá tu contraseña de administrador una vez.") }
                if tienda.seleccion.contains(where: { $0.clase == .llavero }) {
                    nota(.llave, "Las llaves del llavero se eliminan directamente, sin pasar por la Papelera.")
                }
            }
            .padding(.top, 14)
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button("Cancelar") { tienda.pidiendoConfirmacion = false }
                    .buttonStyle(BotonComun(grande: true))
                    .keyboardShortcut(.cancelAction)
                Button("Eliminar") { tienda.desinstalar(modo: modo) }
                    .buttonStyle(BotonEliminar(grande: true))
            }
            .padding(.top, 20)
        }
        .padding(22)
        .frame(width: 468)
        .background(Diseno.ventana)
        .foregroundStyle(Diseno.tinta)
    }

    private func nota(_ glifo: Glifo, _ texto: String) -> some View {
        HStack(spacing: 8) {
            Icono(glifo: glifo, tamano: 13, trazo: 1.5)
            Text(texto).fixedSize(horizontal: false, vertical: true)
        }
        .font(Diseno.letra(12)).foregroundStyle(Diseno.gris)
    }
}

struct OpcionModo: View {
    let titulo: String
    let detalle: String
    let elegida: Bool
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            HStack(alignment: .top, spacing: 11) {
                Radio(elegido: elegida).padding(.top, 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo).font(Diseno.letra(13, .semibold)).foregroundStyle(Diseno.tinta)
                    Text(detalle).font(Diseno.letra(12)).foregroundStyle(Diseno.gris)
                        .lineSpacing(2.4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 13).padding(.vertical, 12)
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(elegida ? Diseno.tinta : Diseno.linea, lineWidth: elegida ? 1.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
