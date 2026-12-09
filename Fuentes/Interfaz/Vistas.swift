import SwiftUI
import AppKit

struct VistaPrincipal: View {
    @EnvironmentObject var tienda: Tienda

    var body: some View {
        HStack(spacing: 0) {
            BarraLateral()
                .frame(width: Diseno.anchoLateral)
            Rectangle().fill(Diseno.linea).frame(width: 1)
            contenido
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(vieja ? Tema.lienzo : Diseno.ventana)
        }
        .background(Diseno.ventana)
        .ignoresSafeArea()
        .tint(Diseno.tinta)
        .foregroundStyle(Diseno.tinta)
        .environment(\.colorScheme, vieja ? .dark : .light)
        .sheet(isPresented: $tienda.pidiendoConfirmacion) {
            HojaConfirmacion().environmentObject(tienda).environment(\.colorScheme, .light)
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard let app = urls.first(where: { $0.isFileURL && $0.pathExtension.lowercased() == "app" }) else { return false }
            tienda.elegir(ruta: app.path)
            return true
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            tienda.revisarAcceso()
        }
    }

    /// Las pantallas que aún no se rehacen siguen con el tema oscuro hasta sus tareas.
    private var vieja: Bool { tienda.panel == .historial || tienda.fase == .desinstalando || tienda.fase == .terminado }

    @ViewBuilder private var contenido: some View {
        if tienda.panel == .historial {
            VistaHistorial()
        } else {
            switch tienda.fase {
            case .inicio: VistaInicio()
            case .buscando, .lista: VistaRastros()
            case .desinstalando: VistaProgreso()
            case .terminado: VistaResultado()
            }
        }
    }
}

// MARK: - Barras

/// Barra superior del contenido (.barra-sup): 46 pt con línea abajo, título a la izquierda y acciones a la derecha.
struct BarraSuperior<Acciones: View>: View {
    let titulo: String
    var dato: String? = nil
    @ViewBuilder var acciones: Acciones

    var body: some View {
        HStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(titulo).font(Diseno.letra(13, .semibold)).tracking(-0.065).foregroundStyle(Diseno.tinta)
                if let dato { Text(dato).font(Diseno.letra(13)).foregroundStyle(Diseno.gris) }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            acciones
        }
        .padding(.leading, 28).padding(.trailing, 16)
        .frame(height: Diseno.altoBarra)
        .overlay(alignment: .bottom) { Rectangle().fill(Diseno.linea).frame(height: 1) }
    }
}

extension BarraSuperior where Acciones == EmptyView {
    init(titulo: String, dato: String? = nil) {
        self.init(titulo: titulo, dato: dato) { EmptyView() }
    }
}

/// Barra inferior (.barra-inf): 62 pt con línea arriba, información a la izquierda y botones a la derecha.
struct BarraInferior<Contenido: View>: View {
    @ViewBuilder var contenido: Contenido

    var body: some View {
        HStack(spacing: 10) { contenido }
            .padding(.leading, 28).padding(.trailing, 16)
            .frame(height: Diseno.altoBarraInferior)
            .background(Diseno.ventana)
            .overlay(alignment: .top) { Rectangle().fill(Diseno.linea).frame(height: 1) }
    }
}

// MARK: - Barra lateral

struct BarraLateral: View {
    @EnvironmentObject var tienda: Tienda

    var body: some View {
        VStack(spacing: 0) {
            // Aquí queda el semáforo de la ventana (46 pt).
            Color.clear.frame(height: Diseno.altoBarra)

            HStack(alignment: .lastTextBaseline) {
                Logotipo(tamano: 32)
                Spacer(minLength: 0)
                HStack(spacing: 3) {
                    Text(tienda.ordenPorTamano ? "Tamaño" : "Nombre").font(Diseno.letra(12, .medium))
                    Icono(glifo: .chev, tamano: 12)
                }
                .foregroundStyle(Diseno.gris)
                .overlay {
                    Menu {
                        Picker("Ordenar", selection: $tienda.ordenPorTamano) {
                            Text("Nombre").tag(false)
                            Text("Tamaño").tag(true)
                        }
                        .pickerStyle(.inline)
                    } label: {
                        Color.white.opacity(0.001)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .help("Ordenar la lista")
                }
            }
            .padding(.horizontal, 18).padding(.top, 6).padding(.bottom, 14)

            HStack(spacing: 7) {
                Icono(glifo: .lupa, tamano: 14).foregroundStyle(Diseno.gris2)
                TextField("", text: $tienda.busqueda, prompt: Text("Buscar app").foregroundColor(Diseno.gris2))
                    .textFieldStyle(.plain)
                    .font(Diseno.letra(13))
                    .foregroundStyle(Diseno.tinta)
            }
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Diseno.ventana))
            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Diseno.linea, lineWidth: 1))
            .padding(.horizontal, 14).padding(.bottom, 10)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(tienda.appsVisibles) { app in
                        FilaApp(app: app, elegida: tienda.panel == .apps && tienda.actual?.ruta == app.id)
                            .onTapGesture { tienda.seleccionar(app.identidad) }
                    }
                    if tienda.appsVisibles.isEmpty {
                        Text(tienda.apps.isEmpty ? "Buscando apps instaladas…" : "Ninguna app coincide con la búsqueda.")
                            .font(Diseno.letra(12)).foregroundStyle(Diseno.gris)
                            .padding(.top, 24)
                    }
                }
                .padding(.horizontal, 8).padding(.vertical, 2)
            }

            VStack(spacing: 0) {
                BotonLateral(glifo: .mas, texto: "Elegir otra app…", dato: nil, activo: false) { tienda.elegirOtra() }
                BotonLateral(glifo: .reloj, texto: "Historial", dato: "\(tienda.historial.count)", activo: tienda.panel == .historial) {
                    tienda.panel = tienda.panel == .historial ? .apps : .historial
                }
            }
            .padding(8)
            .overlay(alignment: .top) { Rectangle().fill(Diseno.linea).frame(height: 1) }
        }
        .background(Diseno.lateral)
    }
}

/// Botón del pie de la barra lateral (.pie-lat button): 32 pt, esquinas 7, resaltado si está abierto.
private struct BotonLateral: View {
    let glifo: Glifo
    let texto: String
    let dato: String?
    let activo: Bool
    let accion: () -> Void
    @State private var encima = false

    var body: some View {
        Button(action: accion) {
            HStack(spacing: 9) {
                Icono(glifo: glifo, tamano: 16)
                Text(texto).font(Diseno.letra(13, activo ? .semibold : .medium))
                Spacer(minLength: 0)
                if let dato {
                    Text(dato).font(Diseno.letra(13).monospacedDigit()).foregroundStyle(Diseno.gris)
                }
            }
            .foregroundStyle(Diseno.tinta)
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(activo ? Diseno.elegido : (encima ? Diseno.hover : Color.clear)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { encima = $0 }
    }
}

struct IconoApp: View {
    let ruta: String
    let lado: CGFloat

    var body: some View {
        Image(nsImage: NSWorkspace.shared.icon(forFile: ruta))
            .resizable()
            .interpolation(.high)
            .frame(width: lado, height: lado)
    }

    /// El ícono de la app como PNG de `lado` x `lado` píxeles.
    static func png(ruta: String, lado: Int = 128) -> Data? {
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: lado, pixelsHigh: lado, bitsPerSample: 8,
                                            samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let contexto = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = contexto
        contexto.imageInterpolation = .high
        NSWorkspace.shared.icon(forFile: ruta).draw(in: NSRect(x: 0, y: 0, width: lado, height: lado),
                                                    from: .zero, operation: .sourceOver, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.representation(using: .png, properties: [:])
    }
}

struct FilaApp: View {
    let app: AppListada
    let elegida: Bool
    @State private var encima = false

    var body: some View {
        HStack(spacing: 6) {
            IconoApp(ruta: app.id, lado: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(app.identidad.nombre)
                    .font(Diseno.letra(13, elegida ? .semibold : .medium))
                    .tracking(-0.065)
                    .foregroundStyle(Diseno.tinta)
                    .lineLimit(1)
                Text(app.bytes.map { Formato.bytes($0) } ?? " ")
                    .font(Diseno.letra(11.5).monospacedDigit()).foregroundStyle(Diseno.gris)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(height: 44)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(elegida ? Diseno.elegido : (encima ? Diseno.hover : Color.clear)))
        .contentShape(Rectangle())
        .onHover { encima = $0 }
    }
}

// MARK: - Inicio

/// Tarjeta de aviso cuando falta "Acceso total al disco" (.aviso).
struct AvisoAcceso: View {
    @EnvironmentObject var tienda: Tienda

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Icono(glifo: .alerta, tamano: 16).foregroundStyle(Diseno.ambar).padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text("Falta el permiso \"Acceso total al disco\"")
                    .font(Diseno.letra(13, .semibold)).foregroundStyle(Diseno.tinta)
                Text("Sin él, macOS esconde parte de lo que dejan otras apps y no deja quitarlo. Actívalo para \(Marca.nombre) en Privacidad y seguridad, y vuelve a esta ventana.")
                    .font(Diseno.letra(12)).foregroundStyle(Diseno.gris)
                    .lineSpacing(3)
                    .frame(maxWidth: 520, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button("Abrir Ajustes") { tienda.abrirAjustesDePrivacidad() }
                .buttonStyle(BotonComun())
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .modifier(Caja())
    }
}

struct VistaInicio: View {
    @EnvironmentObject var tienda: Tienda
    private let pasos: [(String, String)] = [
        ("Elígela en la lista", "O arrastra una app a esta ventana."),
        ("Mira quién la hizo y qué hace", "Su creador sale de la firma: lo comprobado se distingue de lo que la app dice de sí misma."),
        ("Revisa lo que dejó", "Datos, cachés, servicios que arrancan solos y piezas del sistema, cada cosa con su motivo."),
        ("Elimínala", "Al terminar, una segunda búsqueda confirma que no quedó nada."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            BarraSuperior(titulo: "Todas las apps", dato: "\(tienda.cantidadApps) instaladas")
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if !tienda.accesoTotal { AvisoAcceso().padding(.bottom, 26) }
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Elige una app.")
                            .font(Diseno.letra(44, .bold)).tracking(-1.98)
                            .foregroundStyle(Diseno.tinta)
                        Text("Scour la analiza, encuentra todo lo que dejó en tu Mac y la quita sin dejar rastro.")
                            .font(Diseno.letra(16)).tracking(-0.16)
                            .foregroundStyle(Diseno.gris)
                            .lineSpacing(2.4)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 12)
                        VStack(spacing: 0) {
                            ForEach(Array(pasos.enumerated()), id: \.offset) { i, paso in
                                HStack(alignment: .firstTextBaseline, spacing: 0) {
                                    Text("\(i + 1)").font(Diseno.letra(13, .semibold).monospacedDigit())
                                        .foregroundStyle(Diseno.gris2).frame(width: 34, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(paso.0).font(Diseno.letra(14, .semibold)).tracking(-0.14).foregroundStyle(Diseno.tinta)
                                        Text(paso.1).font(Diseno.letra(12.5)).foregroundStyle(Diseno.gris)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.vertical, 14)
                                .overlay(alignment: .bottom) { Rectangle().fill(Diseno.linea).frame(height: 1) }
                            }
                        }
                        .overlay(alignment: .top) { Rectangle().fill(Diseno.linea).frame(height: 1) }
                        .padding(.top, 34)
                        HStack(spacing: 7) {
                            Icono(glifo: .reloj, tamano: 14)
                            Text("Cada eliminación queda anotada en el Historial.").font(Diseno.letra(12))
                        }
                        .foregroundStyle(Diseno.gris)
                        .padding(.top, 16)
                    }
                    .frame(maxWidth: 620, alignment: .leading)
                    .padding(.top, 54).padding(.leading, 12)
                }
                .padding(.horizontal, 28).padding(.top, 24).padding(.bottom, 28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: - La huella

/// Barra de colores (.barra-h): 10 pt de alto, esquinas de 5, un tramo por categoría separados por 2 pt.
struct Huella: View {
    let partes: [(Categoria, Int64)]
    /// Si se indica, la barra se mide contra ese total: lo que ya no está deja el espacio vacío.
    var total: Int64? = nil

    var body: some View {
        GeometryReader { geo in
            let total = max(1, total ?? partes.reduce(Int64(0)) { $0 + $1.1 })
            let huecos = CGFloat(max(0, partes.count - 1)) * 2
            let minimo: CGFloat = 3
            let disponible = max(0, geo.size.width - huecos - minimo * CGFloat(partes.count))
            HStack(spacing: 2) {
                ForEach(partes, id: \.0) { categoria, bytes in
                    Rectangle()
                        .fill(Diseno.tono(categoria))
                        .frame(width: minimo + disponible * min(1, CGFloat(bytes) / CGFloat(total)))
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: 10)
        .background(Diseno.suave)
        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        .animation(.easeInOut(duration: 0.4), value: partes.map(\.1))
    }
}

/// Distribución en renglones que se envuelven (display:flex; flex-wrap).
private struct Envuelto: Layout {
    var horizontal: CGFloat
    var vertical: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        colocar(proposal.width ?? .infinity, subviews).tamano
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (_, puntos) = colocar(bounds.width, subviews)
        for (i, p) in puntos.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .unspecified)
        }
    }

    private func colocar(_ ancho: CGFloat, _ subviews: Subviews) -> (tamano: CGSize, puntos: [CGPoint]) {
        var puntos: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, alto: CGFloat = 0, maxX: CGFloat = 0
        for sub in subviews {
            let t = sub.sizeThatFits(.unspecified)
            if x > 0, x + t.width > ancho { x = 0; y += alto + vertical; alto = 0 }
            puntos.append(CGPoint(x: x, y: y))
            x += t.width + horizontal; maxX = max(maxX, x - horizontal); alto = max(alto, t.height)
        }
        return (CGSize(width: maxX, height: y + alto), puntos)
    }
}

/// Leyenda de la barra (.leyenda): punto de 8 pt, nombre en gris y peso en tinta.
struct LeyendaHuella: View {
    let partes: [(Categoria, Int64)]

    var body: some View {
        Envuelto(horizontal: 18, vertical: 6) {
            ForEach(partes, id: \.0) { categoria, bytes in
                HStack(spacing: 6) {
                    Circle().fill(Diseno.tono(categoria)).frame(width: 8, height: 8)
                    Text(categoria.titulo).foregroundStyle(Diseno.gris).lineLimit(1)
                    Text(Formato.bytes(bytes)).font(Diseno.letra(12, .medium).monospacedDigit()).foregroundStyle(Diseno.tinta)
                }
                .font(Diseno.letra(12))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
