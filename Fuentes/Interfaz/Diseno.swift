import SwiftUI
import AppKit

/// Colores, letra y medidas de la interfaz en un solo lugar. Valores del CSS de la maqueta
/// (diseno/maquetas/scour.html) y de la sección 6.1 del diseño: 1 px de la maqueta es 1 pt.
enum Diseno {
    private static func hex(_ v: UInt32) -> Color {
        Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }

    // Colores (:root de la maqueta).
    static let tinta = hex(0x111113)
    static let gris = hex(0x6E6E73)
    static let gris2 = hex(0xA1A1A6)
    static let linea = hex(0xE5E5EA)
    static let suave = hex(0xF5F5F7)
    static let hover = hex(0xEFEFF2)
    static let elegido = hex(0xE9E9ED)
    static let lateral = hex(0xF7F7F9)
    static let ventana = hex(0xFFFFFF)
    /// Solo el botón Eliminar, el punto del logotipo y la × de una acción fallida.
    static let rojo = hex(0xE5281F)
    static let verde = hex(0x2E9E5B)
    static let ambar = hex(0xC98A1B)
    /// Solo el anillo de foco del teclado.
    static let acento = hex(0x2F6BFF)

    // Tonos de piezas puntuales.
    static let bordeCasilla = hex(0xC7C7CC)     // .casilla y .radio
    static let fondoIconoNeutro = hex(0xEDEDF0)

    /// Un tono por tipo de rastro (--c-*).
    static func tono(_ c: Categoria) -> Color {
        switch c {
        case .aplicacion: return hex(0x6B7A99)
        case .datos: return hex(0x5FAFA8)
        case .preferencias: return hex(0x9B91E3)
        case .caches: return hex(0xD2AC66)
        case .registros: return hex(0xA9B4CB)
        case .arranque: return hex(0xC98BB8)
        case .sistema: return hex(0x8FAF7A)
        case .dock: return hex(0xB9B9C0)
        case .llavero: return hex(0x6FA0D8)
        }
    }
    /// "Para revisar" usa el ámbar y "Compartido con otras apps" el gris claro.
    static let tonoRevisar = ambar
    static let tonoCompartido = gris2

    // Medidas.
    static let anchoLateral: CGFloat = 264
    static let altoBarra: CGFloat = 46
    static let altoBarraInferior: CGFloat = 62

    /// Letra del sistema (SF Pro) con el tamaño y peso del CSS.
    static func letra(_ tamano: CGFloat, _ peso: Font.Weight = .regular) -> Font {
        .system(size: tamano, weight: peso)
    }
}

/// Íconos de interfaz de la maqueta (constante `IC` y los `<svg class="ic">`), en una caja de 16 × 16.
enum Glifo {
    case chev, chevDer, lupa, mas, reloj, candado, carpeta, documento, rayo, rayoTachado, dock, llave
    case papelera, cerrarApp, recargar, globo, visto, equis, alerta, appNeutra
    /// Visto suelto (sin círculo), círculo con equis y signo de admiración suelto.
    case marca, falla, admiracion

    /// Trazos en unidades de la caja de 16.
    fileprivate func trazos(_ p: inout Path) {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) {
            p.addRoundedRect(in: CGRect(x: x, y: y, width: w, height: h), cornerSize: CGSize(width: r, height: r))
        }
        func circulo(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) {
            p.addEllipse(in: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))
        }
        func linea(_ a: CGPoint, _ b: CGPoint) { p.move(to: a); p.addLine(to: b) }
        func rayoBase() {
            p.move(to: pt(9, 1.8)); p.addLine(to: pt(3.6, 9)); p.addLine(to: pt(7.6, 9))
            p.addLine(to: pt(6.6, 14.2)); p.addLine(to: pt(12.4, 7)); p.addLine(to: pt(8.4, 7)); p.closeSubpath()
        }
        switch self {
        case .chev:
            p.move(to: pt(4.5, 6.5)); p.addLine(to: pt(8, 10)); p.addLine(to: pt(11.5, 6.5))
        case .chevDer:
            p.move(to: pt(6.5, 4.5)); p.addLine(to: pt(10, 8)); p.addLine(to: pt(6.5, 11.5))
        case .lupa:
            circulo(7, 7, 4.6)
            linea(pt(10.4, 10.4), pt(13.8, 13.8))
        case .mas:
            rect(2, 2, 12, 12, 3)
            linea(pt(8, 5.2), pt(8, 10.8)); linea(pt(5.2, 8), pt(10.8, 8))
        case .reloj:
            circulo(8, 8, 6)
            p.move(to: pt(8, 4.8)); p.addLine(to: pt(8, 8)); p.addLine(to: pt(10.2, 9.4))
        case .candado:
            rect(3.5, 7, 9, 6.5, 1.5)
            p.move(to: pt(5.5, 7)); p.addLine(to: pt(5.5, 5))
            p.addArc(center: pt(8, 5), radius: 2.5, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: pt(10.5, 7))
        case .carpeta:
            p.move(to: pt(1.8, 4.2))
            p.addCurve(to: pt(2.8, 3.2), control1: pt(1.8, 3.6), control2: pt(2.2, 3.2))
            p.addLine(to: pt(6.1, 3.2)); p.addLine(to: pt(7.5, 4.7)); p.addLine(to: pt(13.2, 4.7))
            p.addCurve(to: pt(14.2, 5.7), control1: pt(13.8, 4.7), control2: pt(14.2, 5.1))
            p.addLine(to: pt(14.2, 12.3))
            p.addCurve(to: pt(13.2, 13.3), control1: pt(14.2, 12.9), control2: pt(13.8, 13.3))
            p.addLine(to: pt(2.8, 13.3))
            p.addCurve(to: pt(1.8, 12.3), control1: pt(2.2, 13.3), control2: pt(1.8, 12.9))
            p.closeSubpath()
        case .documento:
            p.move(to: pt(4, 1.8)); p.addLine(to: pt(9, 1.8)); p.addLine(to: pt(12, 4.8)); p.addLine(to: pt(12, 14.2))
            p.addLine(to: pt(4, 14.2)); p.closeSubpath()
            p.move(to: pt(9, 1.8)); p.addLine(to: pt(9, 4.8)); p.addLine(to: pt(12, 4.8))
        case .rayo:
            rayoBase()
        case .rayoTachado:
            rayoBase()
            linea(pt(2, 2), pt(14, 14))
        case .dock:
            rect(1.8, 9.5, 12.4, 4, 1.2)
            rect(3.6, 6, 2.6, 2.6, 0.6); rect(6.7, 6, 2.6, 2.6, 0.6); rect(9.8, 6, 2.6, 2.6, 0.6)
        case .llave:
            // La maqueta no trae llave: cabeza redonda y paleta con dos dientes, en el mismo trazo.
            circulo(5, 8, 2.6)
            linea(pt(7.6, 8), pt(14, 8))
            linea(pt(11.6, 8), pt(11.6, 10.6)); linea(pt(14, 8), pt(14, 10))
        case .papelera:
            linea(pt(2.5, 4.5), pt(13.5, 4.5))
            p.move(to: pt(6, 4.5)); p.addLine(to: pt(6, 3)); p.addLine(to: pt(10, 3)); p.addLine(to: pt(10, 4.5))
            p.move(to: pt(3.8, 4.5)); p.addLine(to: pt(4.6, 13.5)); p.addLine(to: pt(11.4, 13.5)); p.addLine(to: pt(12.2, 4.5))
        case .cerrarApp:
            rect(2, 2.5, 12, 11, 2.5)
            linea(pt(6, 6.5), pt(10, 10.5)); linea(pt(10, 6.5), pt(6, 10.5))
        case .recargar:
            // "M13 8a5 5 0 1 1-1.6-3.7": arco casi completo de radio 5, de (13,8) a (11.4,4.3).
            p.addArc(center: pt(8, 8), radius: 5, startAngle: .degrees(0), endAngle: .degrees(-36.5), clockwise: false)
            p.move(to: pt(13, 2.5)); p.addLine(to: pt(13, 5.5)); p.addLine(to: pt(10, 5.5))
        case .globo:
            circulo(8, 8, 6)
            linea(pt(2, 8), pt(14, 8))
            p.move(to: pt(8, 2)); p.addCurve(to: pt(8, 14), control1: pt(10, 4), control2: pt(10, 12))
            p.move(to: pt(8, 2)); p.addCurve(to: pt(8, 14), control1: pt(6, 4), control2: pt(6, 12))
        case .visto:
            circulo(8, 8, 6.2)
            p.move(to: pt(5.3, 8.2)); p.addLine(to: pt(7.2, 10)); p.addLine(to: pt(10.7, 6.2))
        case .equis:
            linea(pt(4.5, 4.5), pt(11.5, 11.5)); linea(pt(11.5, 4.5), pt(4.5, 11.5))
        case .alerta:
            p.move(to: pt(8, 2.2)); p.addLine(to: pt(14.2, 13.2)); p.addLine(to: pt(1.8, 13.2)); p.closeSubpath()
            linea(pt(8, 6.6), pt(8, 9.6))
        case .appNeutra:
            rect(2.5, 2.5, 11, 11, 3)
        case .marca:
            p.move(to: pt(3.8, 8.4)); p.addLine(to: pt(6.6, 11.2)); p.addLine(to: pt(12.2, 5))
        case .falla:
            circulo(8, 8, 6.2)
            linea(pt(5.8, 5.8), pt(10.2, 10.2)); linea(pt(10.2, 5.8), pt(5.8, 10.2))
        case .admiracion:
            linea(pt(8, 4), pt(8, 9))
        }
    }

    /// Puntos sueltos (círculos rellenos).
    fileprivate var puntos: [(CGPoint, CGFloat)] {
        switch self {
        case .alerta: return [(CGPoint(x: 8, y: 11.4), 0.5)]
        case .admiracion: return [(CGPoint(x: 8, y: 11.8), 0.6)]
        default: return []
        }
    }
}

/// Un glifo de `tamano` pt con trazo `trazo` (en unidades de la caja de 16, como `stroke-width` del SVG).
struct Icono: View {
    var glifo: Glifo
    var tamano: CGFloat = 16
    var trazo: CGFloat = 1.6

    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 16
            ctx.scaleBy(x: k, y: k)
            var p = Path()
            glifo.trazos(&p)
            ctx.stroke(p, with: .foreground, style: StrokeStyle(lineWidth: trazo, lineCap: .round, lineJoin: .round))
            for (c, r) in glifo.puntos {
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .foreground)
            }
        }
        .frame(width: tamano, height: tamano)
        .accessibilityHidden(true)
    }
}

/// El logotipo: el nombre en negrita con el punto rojo sobre la línea base (`.logo` de la maqueta).
struct Logotipo: View {
    var tamano: CGFloat = 32

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: tamano * 0.05) {
            Text(Marca.nombre)
                .font(Diseno.letra(tamano, .bold))
                .tracking(-0.04 * tamano)
            Circle()
                .fill(Diseno.rojo)
                .frame(width: tamano * 0.19, height: tamano * 0.19)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
        }
        .foregroundStyle(Diseno.tinta)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Marca.nombre)
    }
}

/// Base de los botones de la maqueta (.btn): alto 28 (32 si es grande), esquinas 7 (8), letra 12,5 (13).
private struct BotonBase: View {
    let configuracion: ButtonStyleConfiguration
    var grande: Bool
    var fondo: Color
    var texto: Color
    var peso: Font.Weight
    var conFilo: Bool
    var relleno: CGFloat
    @Environment(\.isEnabled) private var activo
    @State private var encima = false

    var body: some View {
        let forma = RoundedRectangle(cornerRadius: grande ? 8 : 7, style: .continuous)
        configuracion.label
            .font(Diseno.letra(grande ? 13 : 12.5, peso))
            .foregroundStyle(activo ? texto : Diseno.gris2)
            .padding(.horizontal, relleno)
            .frame(height: grande ? 32 : 28)
            .background(forma.fill(activo ? (conFilo && encima ? Diseno.hover : fondo) : (conFilo ? Diseno.ventana : Diseno.linea)))
            .overlay(forma.strokeBorder(Diseno.linea, lineWidth: 1).opacity(conFilo ? 1 : 0))
            .opacity(activo && (configuracion.isPressed || (encima && !conFilo)) ? 0.88 : 1)
            .contentShape(forma)
            .onHover { encima = $0 }
    }
}

/// Botón común: fondo de ventana con filo de 1 pt.
struct BotonComun: ButtonStyle {
    var grande = false
    func makeBody(configuration: Configuration) -> some View {
        BotonBase(configuracion: configuration, grande: grande, fondo: Diseno.ventana, texto: Diseno.tinta,
                  peso: .medium, conFilo: true, relleno: 12)
    }
}

/// Botón principal: fondo de tinta y letra blanca.
struct BotonPrincipal: ButtonStyle {
    var grande = false
    func makeBody(configuration: Configuration) -> some View {
        BotonBase(configuracion: configuration, grande: grande, fondo: Diseno.tinta, texto: .white,
                  peso: .semibold, conFilo: false, relleno: 16)
    }
}

/// Botón Eliminar: rojo, el único lugar donde el rojo es un botón.
struct BotonEliminar: ButtonStyle {
    var grande = false
    func makeBody(configuration: Configuration) -> some View {
        BotonBase(configuracion: configuration, grande: grande, fondo: Diseno.rojo, texto: .white,
                  peso: .semibold, conFilo: false, relleno: 16)
    }
}

/// Enlace de texto (.enlace): tinta, y gris al pasar el puntero o presionar.
struct Enlace: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        EnlaceVista(configuracion: configuration)
    }

    private struct EnlaceVista: View {
        let configuracion: ButtonStyleConfiguration
        @State private var encima = false
        var body: some View {
            configuracion.label
                .font(Diseno.letra(12.5, .medium))
                .foregroundStyle(encima || configuracion.isPressed ? Diseno.gris : Diseno.tinta)
                .onHover { encima = $0 }
        }
    }
}

/// Casilla (.casilla): 15 × 15, esquinas 4, filo de 1,5 en #C7C7CC; marcada, fondo de tinta con visto blanco.
struct Casilla: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 8) {
                ZStack {
                    let forma = RoundedRectangle(cornerRadius: 4, style: .continuous)
                    if configuration.isOn {
                        forma.fill(Diseno.tinta)
                        Path { p in
                            p.move(to: CGPoint(x: 3.8, y: 7.6)); p.addLine(to: CGPoint(x: 6.2, y: 10)); p.addLine(to: CGPoint(x: 11.2, y: 4.8))
                        }
                        .stroke(Color.white, style: StrokeStyle(lineWidth: 1.8, lineCap: .square, lineJoin: .miter))
                    } else {
                        forma.strokeBorder(Diseno.bordeCasilla, lineWidth: 1.5)
                    }
                }
                .frame(width: 15, height: 15)
                configuration.label
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(configuration.isOn ? "Marcada" : "Sin marcar")
    }
}

/// Radio (.radio): 16 × 16 redondo; elegido, aro de 4,5 de tinta alrededor de un centro blanco.
struct Radio: View {
    var elegido: Bool
    var body: some View {
        ZStack {
            if elegido {
                Circle().strokeBorder(Diseno.tinta, lineWidth: 4.5)
            } else {
                Circle().strokeBorder(Diseno.bordeCasilla, lineWidth: 1.5)
            }
        }
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
    }
}

/// Caja (.caja): filo de 1 pt color línea y esquinas de 10.
struct Caja: ViewModifier {
    func body(content: Content) -> some View {
        content.overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Diseno.linea, lineWidth: 1))
    }
}

/// Ícono de una app sin ícono propio (registros de antes de Scour): fondo #EDEDF0 y cuadrado gris.
struct IconoNeutro: View {
    var lado: CGFloat
    var body: some View {
        RoundedRectangle(cornerRadius: lado * 0.25, style: .continuous)
            .fill(Diseno.fondoIconoNeutro)
            .overlay(RoundedRectangle(cornerRadius: lado * 0.25, style: .continuous).strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
            .overlay(Icono(glifo: .appNeutra, tamano: lado * 0.5, trazo: 1.4).foregroundStyle(Diseno.gris2))
            .frame(width: lado, height: lado)
            .accessibilityHidden(true)
    }
}
