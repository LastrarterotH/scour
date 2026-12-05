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
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if !tienda.accesoTotal { AvisoAcceso() }
                        if lista {
                            VisorFicha(app: app,
                                       cifra: tienda.midiendo && tienda.bytesMarcados == 0 ? "…" : Formato.bytes(tienda.bytesMarcados),
                                       bajoCifra: tienda.midiendo ? "midiendo…" : "marcado para quitar")
                        } else {
                            VisorFicha(app: app)
                        }
                        if app.esDeApple {
                            notaApple
                        } else if !lista {
                            HStack(spacing: 10) {
                                ProgressView().controlSize(.small)
                                Text("Buscando todo lo que dejó \(app.nombre)…")
                                    .font(.system(size: 14)).foregroundStyle(Tema.tintaSuave)
                            }
                            .padding(.top, 4)
                        } else {
                            VStack(alignment: .leading, spacing: 8) {
                                Huella(partes: bytesPorCategoria(tienda.seleccion))
                                LeyendaHuella(partes: bytesPorCategoria(tienda.seleccion))
                            }
                            ForEach(Categoria.allCases, id: \.self) { categoria in
                                let items = propios.filter { $0.categoria == categoria }
                                if !items.isEmpty {
                                    SeccionRastros(titulo: categoria.titulo, color: Tema.color(categoria), nota: nil, items: items)
                                }
                            }
                            if !dudosos.isEmpty {
                                SeccionRastros(titulo: "Para revisar", color: Tema.aviso,
                                               nota: "No es seguro que sean de esta app. Márcalos solo si los reconoces.",
                                               items: dudosos)
                            }
                            if !compartidos.isEmpty {
                                SeccionRastros(titulo: "Compartido con otras apps", color: Tema.tintaSuave,
                                               nota: "Los usa el mismo fabricante para varias apps. Si los quitas, las otras pueden fallar.",
                                               items: compartidos, plegadaAlInicio: true)
                            }
                        }
                    }
                    .padding(.horizontal, 28).padding(.vertical, 22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if lista {
                    Rectangle().fill(Tema.trazo).frame(height: 1)
                    barraDeAccion(app)
                }
            }
        }
    }

    private func barraDeAccion(_ app: IdentidadApp) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tienda.marcados.count == 1 ? "1 elemento marcado" : "\(tienda.marcados.count) elementos marcados")
                    .font(Tema.rotulo(11.5)).textCase(.uppercase).tracking(1).foregroundStyle(Tema.tinta)
                if tienda.pideContrasena {
                    Label("Pedirá tu contraseña de administrador una sola vez", systemImage: "lock")
                        .font(Tema.menor).foregroundStyle(Tema.tintaSuave)
                }
            }
            Spacer()
            Button("Volver a buscar") { tienda.volverABuscar() }
                .buttonStyle(BotonContorno())
            Button("Eliminar…") { tienda.pidiendoConfirmacion = true }
                .buttonStyle(BotonLleno())
                .disabled(tienda.marcados.isEmpty)
                .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 28).padding(.vertical, 14)
        .background(Tema.panel)
    }

    private var notaApple: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(Marca.nombre) no elimina las apps de Apple.")
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(Tema.tinta)
            Text("Varias son parte de macOS y el sistema las protege. Las que sí se pueden quitar (como Pages o GarageBand) se eliminan desde el Finder o Launchpad.")
                .font(Tema.cuerpo).foregroundStyle(Tema.tintaSuave)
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
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Button {
                    plegada = !estaPlegada
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: estaPlegada ? "chevron.right" : "chevron.down")
                            .font(.system(size: 10, weight: .semibold)).foregroundStyle(Tema.tintaSuave).frame(width: 10)
                        Rectangle().fill(color).frame(width: 4, height: 14)
                        Rotulo(texto: titulo, tamano: 12)
                        Text("\(marcadosAqui) de \(items.count)")
                            .font(Tema.menor.monospacedDigit()).foregroundStyle(Tema.tintaSuave)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
                Text(Formato.bytes(Rastro.bytesTotales(de: items)))
                    .font(Tema.menor.monospacedDigit()).foregroundStyle(Tema.tintaSuave)
                Button(marcadosAqui == items.count ? "Desmarcar todo" : "Marcar todo") {
                    tienda.marcar(items, marcadosAqui != items.count)
                }
                .buttonStyle(BotonTexto())
            }
            if let nota, !estaPlegada {
                Text(nota).font(Tema.menor).foregroundStyle(Tema.tintaSuave).padding(.leading, 30)
            }
            if !estaPlegada {
                VStack(spacing: 0) {
                    let visibles = completa ? items : Array(items.prefix(tope))
                    ForEach(visibles) { r in
                        FilaRastro(rastro: r, marcado: tienda.marcados.contains(r.id))
                        if r.id != visibles.last?.id {
                            Rectangle().fill(Tema.trazo.opacity(0.6)).frame(height: 1).padding(.leading, 38)
                        }
                    }
                    if items.count > tope {
                        Rectangle().fill(Tema.trazo.opacity(0.6)).frame(height: 1)
                        Button(completa ? "Mostrar menos" : "Mostrar los otros \(items.count - tope)") { completa.toggle() }
                            .buttonStyle(BotonTexto())
                            .padding(.vertical, 8)
                    }
                }
                .background(Biselado(corte: 9).fill(Tema.tarjeta))
                .overlay(Biselado(corte: 9).strokeBorder(Tema.trazo))
            }
        }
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

    private var icono: String {
        switch rastro.clase {
        case .dock: return "dock.rectangle"
        case .llavero: return "key"
        case .archivo:
            if rastro.etiquetaLaunchd != nil { return "bolt" }
            return Disco.esCarpeta(rastro.ruta) ? "folder" : "doc"
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Toggle("", isOn: Binding(get: { marcado }, set: { _ in tienda.alternar(rastro) }))
                .toggleStyle(CasillaRoja())
                .labelsHidden()
            if rastro.clase == .archivo, rastro.ruta.hasSuffix(".app") {
                IconoApp(ruta: rastro.ruta, lado: 18).frame(width: 16)
            } else {
                Image(systemName: icono).font(.system(size: 12)).foregroundStyle(Tema.tintaSuave).frame(width: 16)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo)
                    .font(Tema.cuerpo).foregroundStyle(Tema.tinta)
                    .lineLimit(1).truncationMode(.middle)
                    .help(rastro.clase == .archivo ? rastro.ruta : titulo)
                Text(rastro.motivo)
                    .font(Tema.menor).foregroundStyle(Tema.tintaSuave)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            if rastro.requiereAdmin {
                Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(Tema.tintaSuave)
                    .help("Necesita contraseña de administrador")
            }
            if rastro.clase == .archivo {
                Button {
                    tienda.mostrarEnFinder(rastro.ruta)
                } label: {
                    Image(systemName: "magnifyingglass").font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Tema.tintaSuave)
                .opacity(encima ? 1 : 0)
                .help("Mostrar en el Finder")
                Text(rastro.bytes > 0 ? Formato.bytes(rastro.bytes) : (tienda.midiendo ? "…" : "0 KB"))
                    .font(Tema.menor.monospacedDigit()).foregroundStyle(Tema.tintaSuave)
                    .frame(width: 74, alignment: .trailing)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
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
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                if let app { IconoApp(ruta: app.ruta, lado: 44) }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Eliminar \(app?.nombre ?? "la app")").font(Tema.titular(24)).textCase(.uppercase).foregroundStyle(Tema.cromo)
                    Text("Se \(cuantos == 1 ? "quitará 1 elemento" : "quitarán \(cuantos) elementos") (\(Formato.bytes(tienda.bytesMarcados))).")
                        .font(Tema.cuerpo).foregroundStyle(Tema.tintaSuave)
                }
            }
            VStack(spacing: 8) {
                OpcionModo(titulo: "Mover a la Papelera", detalle: "Puedes recuperar todo hasta que la vacíes. El espacio se libera al vaciarla.",
                           elegida: modo == .papelera) { modo = .papelera }
                OpcionModo(titulo: "Borrar definitivamente", detalle: "Libera el espacio ahora. No se puede deshacer.",
                           elegida: modo == .definitivo) { modo = .definitivo }
            }
            VStack(alignment: .leading, spacing: 4) {
                if tienda.appAbierta {
                    Label("La app está abierta: se cerrará antes de quitarla.", systemImage: "xmark.app")
                }
                if tienda.pideContrasena {
                    Label("macOS pedirá tu contraseña de administrador una vez.", systemImage: "lock")
                }
                if tienda.seleccion.contains(where: { $0.clase == .llavero }) {
                    Label("Las llaves del llavero se eliminan directamente, sin pasar por la Papelera.", systemImage: "key")
                }
            }
            .font(Tema.menor).foregroundStyle(Tema.tintaSuave)
            HStack {
                Spacer()
                Button("Cancelar") { tienda.pidiendoConfirmacion = false }
                    .buttonStyle(BotonContorno())
                    .keyboardShortcut(.cancelAction)
                Button("Eliminar") { tienda.desinstalar(modo: modo) }
                    .buttonStyle(BotonLleno())
            }
        }
        .padding(22)
        .frame(width: 460)
        .background(Tema.panel)
    }
}

struct OpcionModo: View {
    let titulo: String
    let detalle: String
    let elegida: Bool
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: elegida ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 15))
                    .foregroundStyle(elegida ? Tema.carmin : Tema.tintaSuave)
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo).font(.system(size: 13, weight: .semibold)).foregroundStyle(Tema.tinta)
                    Text(detalle).font(Tema.menor).foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(11)
            .background(Biselado(corte: 9).fill(Tema.tarjeta))
            .overlay(Biselado(corte: 9).strokeBorder(elegida ? Tema.carmin : Tema.trazo, lineWidth: elegida ? 1.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
