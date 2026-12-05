import SwiftUI
import AppKit

/// Colores del visor. Es siempre oscuro y rojo, como la vista de una máquina,
/// sea cual sea el tema del Mac: es el único lugar de la ventana que no sigue el modo claro.
enum Visor {
    static let fondoA = Color(nsColor: NSColor(hex: 0x1B0709))
    static let fondoB = Color(nsColor: NSColor(hex: 0x360A11))
    static let trazo = Color(nsColor: NSColor(hex: 0x6E1D27))
    static let texto = Color(nsColor: NSColor(hex: 0xFFEDE9))
    static let etiqueta = Color(nsColor: NSColor(hex: 0xF2959B))
    static let rojo = Color(nsColor: NSColor(hex: 0xFF3B47))
    static let confiable = Color(nsColor: NSColor(hex: 0x6EE7A8))
    static let atencion = Color(nsColor: NSColor(hex: 0xFFC65C))
    static let alerta = Color(nsColor: NSColor(hex: 0xFF7A83))

    static func rotulo(_ tamano: CGFloat) -> Font { .system(size: tamano, weight: .semibold, design: .monospaced) }

    static func color(_ nivel: NivelConfianza) -> Color {
        switch nivel {
        case .confiable: return confiable
        case .atencion: return atencion
        case .alerta: return alerta
        }
    }
}

/// El ojo encendido: la marca de la app.
struct OjoRojo: View {
    var lado: CGFloat = 12

    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [.white, Visor.rojo, Color(nsColor: NSColor(hex: 0xB00D1A))],
                                 center: .center, startRadius: 0, endRadius: lado * 0.55))
            .frame(width: lado, height: lado)
            .shadow(color: Visor.rojo.opacity(0.75), radius: lado * 0.4)
    }
}

/// Marcas de esquina, como las de un visor que encuadra su objetivo.
private struct Esquinas: Shape {
    var brazo: CGFloat = 13

    func path(in r: CGRect) -> Path {
        var p = Path()
        let m = r.insetBy(dx: 5, dy: 5)
        // Solo en las dos esquinas rectas: las otras dos del panel van cortadas en diagonal.
        for (x, y, dx, dy) in [(m.maxX, m.minY, -1.0, 1.0), (m.minX, m.maxY, 1.0, -1.0)] {
            p.move(to: CGPoint(x: x + dx * brazo, y: y))
            p.addLine(to: CGPoint(x: x, y: y))
            p.addLine(to: CGPoint(x: x, y: y + dy * brazo))
        }
        return p
    }
}

/// El encabezado de la app elegida y todo lo que se averiguó de ella:
/// quién la hizo, qué es, qué hace en el Mac y su historia.
struct VisorFicha: View {
    @EnvironmentObject var tienda: Tienda
    let app: IdentidadApp
    var cifra: String? = nil
    var bajoCifra: String? = nil
    @AppStorage("visorPlegado") private var plegado = false
    @State private var revelado = false
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    /// "Una app de música hecha por Spotify (Suecia)."
    private func queEs(_ ficha: Ficha) -> String {
        let completa = ficha.frase(nombre: app.nombre)
        let inicio = app.nombre + " es "
        guard completa.hasPrefix(inicio) else { return completa }
        let resto = completa.dropFirst(inicio.count)
        return resto.prefix(1).uppercased() + resto.dropFirst()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                IconoApp(ruta: app.ruta, lado: 58)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 7) {
                        OjoRojo(lado: 8)
                        Text("ANÁLISIS DEL OBJETIVO").font(Visor.rotulo(10.5)).tracking(1.4).foregroundStyle(Visor.etiqueta)
                    }
                    Text(app.nombre).font(Tema.titular(31)).foregroundStyle(Visor.texto).lineLimit(1)
                    if let ficha = tienda.ficha {
                        Text(queEs(ficha))
                            .font(.system(size: 14, weight: .medium)).foregroundStyle(Visor.texto)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Circle().fill(Visor.color(ficha.veredicto.nivel)).frame(width: 7, height: 7)
                                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                            Text(ficha.veredicto.texto)
                                .font(.system(size: 12.5)).foregroundStyle(Visor.color(ficha.veredicto.nivel))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        Text("Leyendo la firma y lo que la app declara…")
                            .font(.system(size: 13)).foregroundStyle(Visor.texto.opacity(0.7))
                    }
                }
                Spacer(minLength: 12)
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 6) {
                        Button("Buscar en la web") { tienda.buscarEnLaWeb() }
                            .buttonStyle(BotonTexto(color: Visor.etiqueta))
                            .help("Abre una búsqueda con el nombre de la app y de su creador")
                        Button {
                            plegado.toggle()
                        } label: {
                            Image(systemName: plegado ? "chevron.down" : "chevron.up")
                                .font(.system(size: 10, weight: .bold)).foregroundStyle(Visor.etiqueta)
                                .frame(width: 22, height: 18).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(plegado ? "Mostrar el análisis completo" : "Dejar solo el resumen")
                    }
                    if let cifra {
                        Text(cifra).font(Tema.cifra(24)).foregroundStyle(Visor.texto).padding(.top, 8)
                        if let bajoCifra { Text(bajoCifra).font(Tema.menor).foregroundStyle(Visor.etiqueta) }
                    }
                }
                .fixedSize()
            }
            if let ficha = tienda.ficha, !plegado {
                Rectangle().fill(Visor.trazo).frame(height: 1)
                columnas(ficha.grupos(tienda.contextoFicha))
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Biselado(corte: 13)
                .fill(LinearGradient(colors: [Visor.fondoA, Visor.fondoB], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(barrido.clipShape(Biselado(corte: 13)).allowsHitTesting(false))
        .overlay(Biselado(corte: 13).strokeBorder(Visor.trazo))
        .overlay(Esquinas().stroke(Visor.rojo.opacity(0.85), lineWidth: 1.5).allowsHitTesting(false))
        .task(id: tienda.ficha) {
            guard tienda.ficha != nil else { revelado = false; return }
            if sinMovimiento { revelado = true; return }
            revelado = false
            try? await Task.sleep(nanoseconds: 40_000_000)
            revelado = true
        }
    }

    /// Líneas de barrido muy tenues, como las de una pantalla.
    private var barrido: some View {
        Canvas { contexto, tamano in
            var y: CGFloat = 0
            while y < tamano.height {
                contexto.fill(Path(CGRect(x: 0, y: y, width: tamano.width, height: 1)), with: .color(.white.opacity(0.03)))
                y += 3
            }
        }
    }

    /// Dos columnas independientes: a la izquierda quién la hizo y qué hace; a la derecha qué es y su historia.
    private func columnas(_ grupos: [GrupoFicha]) -> some View {
        func grupo(_ titulo: String) -> [GrupoFicha] { grupos.filter { $0.titulo == titulo } }
        let izquierda = grupo("Quién la hizo") + grupo("Qué hace en tu Mac")
        let derecha = grupo("Qué es") + grupo("Historia")
        var orden: [FilaFicha: Int] = [:]
        for (i, fila) in (izquierda + derecha).flatMap(\.filas).enumerated() { orden[fila] = i }
        return HStack(alignment: .top, spacing: 28) {
            columna(izquierda, orden)
            columna(derecha, orden)
        }
    }

    private func columna(_ grupos: [GrupoFicha], _ orden: [FilaFicha: Int]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(grupos, id: \.titulo) { grupo in
                VStack(alignment: .leading, spacing: 4) {
                    Text(grupo.titulo.uppercased()).font(Visor.rotulo(10.5)).tracking(1.1).foregroundStyle(Visor.rojo)
                        .padding(.bottom, 2)
                    ForEach(grupo.filas, id: \.self) { fila in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(fila.etiqueta).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(Visor.etiqueta)
                                .frame(width: 112, alignment: .leading)
                            Text(fila.valor).font(.system(size: 12.5)).foregroundStyle(Visor.texto)
                                .lineLimit(4)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                        }
                        .opacity(revelado ? 1 : 0)
                        .animation(sinMovimiento ? nil : .easeOut(duration: 0.22).delay(Double(min(orden[fila] ?? 0, 18)) * 0.025), value: revelado)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
