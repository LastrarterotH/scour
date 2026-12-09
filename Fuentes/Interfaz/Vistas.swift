import SwiftUI
import AppKit

struct VistaPrincipal: View {
    @EnvironmentObject var tienda: Tienda

    var body: some View {
        HStack(spacing: 0) {
            BarraLateral()
                .frame(width: 286)
            Rectangle().fill(Tema.trazo).frame(width: 1)
            contenido
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Tema.lienzo)
        }
        .background(Tema.panel)
        .tint(Tema.carmin)
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $tienda.pidiendoConfirmacion) {
            HojaConfirmacion().environmentObject(tienda).environment(\.colorScheme, .dark)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            tienda.revisarAcceso()
        }
    }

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

// MARK: - Barra lateral

struct BarraLateral: View {
    @EnvironmentObject var tienda: Tienda

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    OjoRojo(lado: 11)
                    Text("THE ELIMINATOR").font(.system(size: 12.5, weight: .heavy).width(.expanded)).tracking(1.4)
                        .foregroundStyle(Tema.cromo)
                    Spacer()
                    Menu {
                        Picker("Ordenar", selection: $tienda.ordenPorTamano) {
                            Text("Por nombre").tag(false)
                            Text("Por tamaño").tag(true)
                        }
                        .pickerStyle(.inline)
                    } label: {
                        Image(systemName: "arrow.up.arrow.down").font(.system(size: 12, weight: .medium))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("Ordenar la lista")
                }
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(Tema.tintaSuave)
                    TextField("Buscar app", text: $tienda.busqueda)
                        .textFieldStyle(.plain)
                        .font(Tema.cuerpo)
                }
                .padding(.horizontal, 9).padding(.vertical, 6)
                .background(Biselado(corte: 6).fill(Color.black.opacity(0.35)))
                .overlay(Biselado(corte: 6).strokeBorder(Tema.trazo))
            }
            .padding(.horizontal, 14).padding(.top, 16).padding(.bottom, 10)

            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(tienda.appsVisibles) { app in
                        FilaApp(app: app, elegida: tienda.panel == .apps && tienda.actual?.ruta == app.id)
                            .onTapGesture { tienda.seleccionar(app.identidad) }
                    }
                    if tienda.appsVisibles.isEmpty {
                        Text(tienda.apps.isEmpty ? "Buscando apps instaladas…" : "Ninguna app coincide con la búsqueda.")
                            .font(Tema.menor).foregroundStyle(Tema.tintaSuave)
                            .padding(.top, 24)
                    }
                }
                .padding(.horizontal, 8).padding(.bottom, 8)
            }

            Rectangle().fill(Tema.trazo).frame(height: 1)
            VStack(spacing: 2) {
                BotonLateral(icono: "plus.app", texto: "Elegir otra app…", activo: false) { tienda.elegirOtra() }
                BotonLateral(icono: "clock.arrow.circlepath",
                             texto: tienda.historial.isEmpty ? "Historial" : "Historial (\(tienda.historial.count))",
                             activo: tienda.panel == .historial) {
                    tienda.panel = tienda.panel == .historial ? .apps : .historial
                }
            }
            .padding(8)
        }
        .background(Tema.acero)
    }
}

struct BotonLateral: View {
    let icono: String
    let texto: String
    let activo: Bool
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            HStack(spacing: 8) {
                Image(systemName: icono).font(.system(size: 13)).frame(width: 18)
                Text(texto).font(Tema.cuerpo)
                Spacer()
            }
            .foregroundStyle(Tema.tinta)
            .padding(.horizontal, 8).padding(.vertical, 6)
            .background(Biselado(corte: 5).fill(activo ? Tema.seleccion : Color.clear))
            .overlay(Biselado(corte: 5).strokeBorder(activo ? Tema.carmin.opacity(0.5) : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
        HStack(spacing: 11) {
            IconoApp(ruta: app.id, lado: 30)
                .overlay { if elegida { MiraFijada().frame(width: 39, height: 39) } }
            VStack(alignment: .leading, spacing: 1) {
                Text(app.identidad.nombre)
                    .font(.system(size: 13, weight: elegida ? .semibold : .regular))
                    .foregroundStyle(elegida ? Color.white : Tema.tinta)
                    .lineLimit(1)
                Text(app.bytes.map { Formato.bytes($0) } ?? " ")
                    .font(.system(size: 10.5, design: .monospaced)).foregroundStyle(elegida ? Tema.rosa : Tema.tintaSuave)
            }
            Spacer(minLength: 0)
            if elegida {
                Text("OBJETIVO").font(Tema.rotulo(8.5)).tracking(1).foregroundStyle(Tema.carmin)
            }
        }
        .padding(.leading, 13).padding(.trailing, 9).padding(.vertical, 6)
        .background(
            elegida
                ? AnyShapeStyle(LinearGradient(colors: [Tema.carmin.opacity(0.26), Tema.carmin.opacity(0.03)], startPoint: .leading, endPoint: .trailing))
                : AnyShapeStyle(Color.white.opacity(encima ? 0.045 : 0))
        )
        .overlay(alignment: .leading) {
            if elegida { Rectangle().fill(Tema.carmin).frame(width: 3) }
        }
        .contentShape(Rectangle())
        .onHover { encima = $0 }
    }
}

/// La mira que se cierra sobre el ícono de la app elegida.
struct MiraFijada: View {
    @State private var fijada = false
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    var body: some View {
        Mira(brazo: 7).stroke(Tema.carmin, lineWidth: 1.5)
            .scaleEffect(fijada ? 1 : 1.7)
            .opacity(fijada ? 1 : 0)
            .onAppear {
                if sinMovimiento { fijada = true } else { withAnimation(.easeOut(duration: 0.28)) { fijada = true } }
            }
    }
}

// MARK: - Inicio y espera

struct AvisoAcceso: View {
    @EnvironmentObject var tienda: Tienda

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lock.shield").font(.system(size: 20)).foregroundStyle(Tema.aviso)
            VStack(alignment: .leading, spacing: 4) {
                Text("Falta el permiso \"Acceso total al disco\"")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Tema.tinta)
                Text("Sin ese permiso macOS esconde parte de los datos de otras apps y no deja quitarlos. Actívalo para \(Marca.nombre) en Privacidad y seguridad, y vuelve a esta ventana.")
                    .font(Tema.menor).foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button("Abrir Ajustes de privacidad") { tienda.abrirAjustesDePrivacidad() }
                .buttonStyle(BotonContorno())
        }
        .padding(12)
        .background(Biselado(corte: 9).fill(Tema.fondoAviso))
        .overlay(Biselado(corte: 9).strokeBorder(Tema.aviso.opacity(0.4)))
    }
}

struct VistaInicio: View {
    @EnvironmentObject var tienda: Tienda
    private let pasos = [
        "Elige la app en la lista de la izquierda.",
        "Mira su análisis: quién la hizo, de dónde viene, qué es y qué hace en tu Mac.",
        "Revisa todo lo que dejó: datos, cachés, servicios de arranque, piezas del sistema.",
        "Elimínala. Al terminar, una segunda búsqueda confirma que no quedó nada.",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            if !tienda.accesoTotal { AvisoAcceso() }
            Spacer()
            HStack(alignment: .center, spacing: 38) {
                Reticula(lado: 150)
                VStack(alignment: .leading, spacing: 14) {
                    Rotulo(texto: "Sin objetivo fijado", tamano: 11, color: Tema.carmin)
                    Text("Elige el objetivo.")
                        .font(Tema.titular(44)).textCase(.uppercase).foregroundStyle(Tema.cromo)
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(Array(pasos.enumerated()), id: \.offset) { i, paso in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text("0\(i + 1)").font(Tema.rotulo(12)).foregroundStyle(Tema.carmin)
                                Text(paso).font(.system(size: 14)).foregroundStyle(Tema.tinta.opacity(0.82))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    Text("Cada eliminación queda anotada en el Historial: qué era la app, qué se quitó y dónde estaba.")
                        .font(Tema.menor).foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 40).padding(.vertical, 24)
        .frame(maxWidth: 820, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - La huella

/// Barra que muestra de qué está hecha la huella de la app: un tramo de color por categoría.
struct Huella: View {
    let partes: [(Categoria, Int64)]
    var altura: CGFloat = 16
    /// Si se indica, la barra se mide contra ese total: lo que ya no está deja el espacio vacío.
    var total: Int64? = nil

    var body: some View {
        GeometryReader { geo in
            let total = max(1, total ?? partes.reduce(Int64(0)) { $0 + $1.1 })
            let huecos = CGFloat(max(0, partes.count - 1)) * 2
            let minimo: CGFloat = 5
            let disponible = max(0, geo.size.width - huecos - minimo * CGFloat(partes.count))
            HStack(spacing: 2) {
                ForEach(partes, id: \.0) { categoria, bytes in
                    Rectangle()
                        .fill(Tema.color(categoria))
                        .frame(width: minimo + disponible * min(1, CGFloat(bytes) / CGFloat(total)))
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: altura)
        .background(Rectangle().fill(Tema.trazo.opacity(0.55)))
        .clipShape(Biselado(corte: 5))
        .animation(.easeInOut(duration: 0.35), value: partes.map(\.1))
    }
}

struct LeyendaHuella: View {
    let partes: [(Categoria, Int64)]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 14, alignment: .leading)], alignment: .leading, spacing: 5) {
            ForEach(partes, id: \.0) { categoria, bytes in
                HStack(spacing: 6) {
                    Circle().fill(Tema.color(categoria)).frame(width: 8, height: 8)
                    Text(categoria.titulo).font(Tema.menor).foregroundStyle(Tema.tintaSuave).lineLimit(1)
                    Text(Formato.bytes(bytes)).font(Tema.menor.monospacedDigit()).foregroundStyle(Tema.tinta)
                }
            }
        }
    }
}
