import SwiftUI
import AppKit

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    init(hex: UInt32) { self.init(nsColor: NSColor(hex: hex)) }
}

/// Paleta y tipografía de The Eliminator: acero oscuro, rojo de visor y letras de consola.
/// La ventana es siempre oscura, como la vista de una máquina; no sigue el modo claro del Mac.
enum Tema {
    static let lienzo = Color(hex: 0x0B0C10)
    static let panel = Color(hex: 0x101217)
    static let tarjeta = Color(hex: 0x15171D)
    static let tinta = Color(hex: 0xF1ECE8)
    static let tintaSuave = Color(hex: 0x949BA8)
    static let trazo = Color(hex: 0x2A2E38)
    static let seleccion = Color(hex: 0x2E0B11)
    /// Rojo de visor: la acción principal y todo lo que está en la mira.
    static let carmin = Color(hex: 0xFF3B47)
    static let brasa = Color(hex: 0xB5121F)
    /// Rojo apagado para texto secundario sobre fondo oscuro.
    static let rosa = Color(hex: 0xF2959B)
    static let exito = Color(hex: 0x5BE3A0)
    static let aviso = Color(hex: 0xFFC65C)
    static let fondoAviso = Color(hex: 0x261D08)

    /// Acero pulido para los títulos.
    static let cromo = LinearGradient(colors: [Color(hex: 0xFFFFFF), Color(hex: 0xC6CED9), Color(hex: 0x808998)],
                                      startPoint: .top, endPoint: .bottom)
    static let acero = LinearGradient(colors: [Color(hex: 0x171A20), Color(hex: 0x0C0D11)], startPoint: .top, endPoint: .bottom)

    /// Cada categoría de rastro tiene su color, en escala térmica: del rojo vivo al acero frío.
    /// Es el mismo que usan la barra de la huella, los encabezados y el registro.
    static func color(_ c: Categoria) -> Color {
        switch c {
        case .aplicacion: return Color(hex: 0xFF3B47)
        case .datos: return Color(hex: 0xFF7A2F)
        case .preferencias: return Color(hex: 0xFFB627)
        case .caches: return Color(hex: 0xFFE39A)
        case .registros: return Color(hex: 0x8D96A6)
        case .arranque: return Color(hex: 0xFF5C8D)
        case .sistema: return Color(hex: 0xD3DAE4)
        case .dock: return Color(hex: 0xD98C6A)
        case .llavero: return Color(hex: 0xE8C16B)
        }
    }

    /// Títulos: letra angosta y pesada, de cartel.
    static func titular(_ tamano: CGFloat) -> Font { .system(size: tamano, weight: .heavy).width(.condensed) }
    /// Rótulos: letra de consola, pensada para ir en mayúsculas y con aire entre letras.
    static func rotulo(_ tamano: CGFloat) -> Font { .system(size: tamano, weight: .semibold, design: .monospaced) }
    static func cifra(_ tamano: CGFloat) -> Font { .system(size: tamano, weight: .bold, design: .monospaced) }
    static let cuerpo = Font.system(size: 13)
    static let menor = Font.system(size: 11.5)
}

/// Rectángulo con dos esquinas cortadas en diagonal, como una placa de metal.
struct Biselado: InsettableShape {
    var corte: CGFloat = 9
    var margen: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: margen, dy: margen)
        let c = max(0, min(corte, min(r.width, r.height) / 2))
        var p = Path()
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        p.closeSubpath()
        return p
    }

    func inset(by cantidad: CGFloat) -> Biselado {
        var copia = self
        copia.margen += cantidad
        return copia
    }
}

/// Cuatro esquinas que encuadran algo: la mira sobre el objetivo.
struct Mira: Shape {
    var brazo: CGFloat = 7

    func path(in r: CGRect) -> Path {
        var p = Path()
        for (x, y, dx, dy) in [(r.minX, r.minY, 1.0, 1.0), (r.maxX, r.minY, -1.0, 1.0),
                               (r.minX, r.maxY, 1.0, -1.0), (r.maxX, r.maxY, -1.0, -1.0)] {
            p.move(to: CGPoint(x: x + dx * brazo, y: y))
            p.addLine(to: CGPoint(x: x, y: y))
            p.addLine(to: CGPoint(x: x, y: y + dy * brazo))
        }
        return p
    }
}

/// Retícula de puntería: aros partidos que giran despacio alrededor de una cruz.
struct Reticula: View {
    var lado: CGFloat = 180
    @State private var giro = false
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    var body: some View {
        ZStack {
            // Aro exterior, partido en cuatro, que gira.
            ZStack {
                ForEach(0..<4, id: \.self) { i in
                    Circle().trim(from: CGFloat(i) * 0.25 + 0.03, to: CGFloat(i) * 0.25 + 0.22)
                        .stroke(Tema.carmin.opacity(0.9), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }
            .rotationEffect(.degrees(giro ? 360 : 0))
            // Aro medio, fino, que gira al revés.
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Circle().trim(from: CGFloat(i) / 3 + 0.02, to: CGFloat(i) / 3 + 0.27)
                        .stroke(Tema.carmin.opacity(0.45), lineWidth: 1)
                }
            }
            .padding(lado * 0.14)
            .rotationEffect(.degrees(giro ? -360 : 0))
            // Cruz con el centro despejado.
            Path { p in
                let m = lado / 2
                for (dx, dy) in [(1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0)] {
                    p.move(to: CGPoint(x: m + dx * lado * 0.1, y: m + dy * lado * 0.1))
                    p.addLine(to: CGPoint(x: m + dx * lado * 0.58, y: m + dy * lado * 0.58))
                }
            }
            .stroke(Tema.carmin.opacity(0.7), lineWidth: 1.5)
            OjoRojo(lado: lado * 0.085)
        }
        .frame(width: lado, height: lado)
        .shadow(color: Tema.carmin.opacity(0.45), radius: 10)
        .onAppear {
            guard !sinMovimiento else { return }
            withAnimation(.linear(duration: 40).repeatForever(autoreverses: false)) { giro = true }
        }
    }
}

/// Texto de botón: mayúsculas de consola.
private struct LetraDeBoton: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
            .textCase(.uppercase)
            .tracking(0.9)
    }
}

/// Botón principal: placa roja encendida.
struct BotonLleno: ButtonStyle {
    var color: Color = Tema.carmin
    @Environment(\.isEnabled) private var activo

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(LetraDeBoton())
            .foregroundStyle(activo ? Color.white : Tema.tintaSuave)
            .padding(.horizontal, 18).padding(.vertical, 10)
            .background(
                Biselado(corte: 7).fill(activo
                    ? LinearGradient(colors: [color, Tema.brasa], startPoint: .top, endPoint: .bottom)
                    : LinearGradient(colors: [Tema.trazo, Tema.trazo], startPoint: .top, endPoint: .bottom))
            )
            .overlay(Biselado(corte: 7).strokeBorder(Color.white.opacity(activo ? 0.22 : 0.05)))
            .shadow(color: activo ? color.opacity(0.45) : .clear, radius: 9)
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

/// Botón secundario: placa de acero con filo.
struct BotonContorno: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(LetraDeBoton())
            .foregroundStyle(Tema.tinta)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(Biselado(corte: 7).fill(Tema.tarjeta))
            .overlay(Biselado(corte: 7).strokeBorder(Color(hex: 0x4A515E)))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Enlace de texto dentro de la interfaz.
struct BotonTexto: ButtonStyle {
    var color: Color = Tema.rosa
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(color)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Casilla: un cuadro que se enciende en rojo cuando el elemento está marcado para quitar.
struct CasillaRoja: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 2).fill(configuration.isOn ? Tema.carmin : Color.clear)
                RoundedRectangle(cornerRadius: 2).strokeBorder(configuration.isOn ? Tema.carmin : Color(hex: 0x5A6170), lineWidth: 1.5)
                if configuration.isOn {
                    Image(systemName: "checkmark").font(.system(size: 9, weight: .black)).foregroundStyle(.white)
                }
            }
            .frame(width: 15, height: 15)
            .padding(4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(-4)
    }
}

/// Rótulo de sección: mayúsculas de consola con aire entre letras.
struct Rotulo: View {
    let texto: String
    var tamano: CGFloat = 11.5
    var color: Color = Tema.tinta

    var body: some View {
        Text(texto.uppercased()).font(Tema.rotulo(tamano)).tracking(1.2).foregroundStyle(color)
    }
}
