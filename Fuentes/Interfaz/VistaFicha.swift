import SwiftUI
import AppKit

/// Cabecera de la app elegida (.ficha de la maqueta): ícono de 60 pt, nombre, qué es, veredicto y,
/// a la derecha, el peso marcado en cifras grandes.
struct CabeceraApp: View {
    @EnvironmentObject var tienda: Tienda
    let app: IdentidadApp
    var peso: String? = nil
    var bajoPeso: String? = nil

    /// "Una app de música hecha por Spotify (Suecia)."
    private func queEs(_ ficha: Ficha) -> String {
        let completa = ficha.frase(nombre: app.nombre)
        let inicio = app.nombre + " es "
        guard completa.hasPrefix(inicio) else { return completa }
        let resto = completa.dropFirst(inicio.count)
        return resto.prefix(1).uppercased() + resto.dropFirst()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            IconoApp(ruta: app.ruta, lado: 60)
            VStack(alignment: .leading, spacing: 0) {
                Text(app.nombre)
                    .font(Diseno.letra(28, .bold)).tracking(-0.98)
                    .foregroundStyle(Diseno.tinta).lineLimit(1)
                if let ficha = tienda.ficha {
                    Text(queEs(ficha))
                        .font(Diseno.letra(14)).tracking(-0.07)
                        .foregroundStyle(Diseno.tinta)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .padding(.top, 4)
                    veredicto(ficha.veredicto).padding(.top, 6)
                } else {
                    Text("Leyendo la firma y lo que la app declara…")
                        .font(Diseno.letra(12.5)).foregroundStyle(Diseno.gris)
                        .padding(.top, 8)
                }
            }
            Spacer(minLength: 12)
            if let peso {
                VStack(alignment: .trailing, spacing: 4) {
                    cifra(peso)
                    if let bajoPeso { Text(bajoPeso).font(Diseno.letra(12)).foregroundStyle(Diseno.gris) }
                }
                .fixedSize()
            }
        }
    }

    /// El número en tinta y la unidad en gris claro.
    private func cifra(_ texto: String) -> some View {
        let partes = texto.split(separator: " ", maxSplits: 1).map(String.init)
        return HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(partes.first ?? texto).foregroundStyle(Diseno.tinta)
            if partes.count > 1 { Text(" " + partes[1]).foregroundStyle(Diseno.gris2) }
        }
        .font(Diseno.letra(34, .semibold).monospacedDigit()).tracking(-1.36)
    }

    /// Punto verde si es confiable, punto ámbar si pide atención, triángulo ámbar y semibold si es alerta.
    private func veredicto(_ v: Veredicto) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            switch v.nivel {
            case .confiable:
                Circle().fill(Diseno.verde).frame(width: 7, height: 7)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
            case .atencion:
                Circle().fill(Diseno.ambar).frame(width: 7, height: 7)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
            case .alerta:
                Icono(glifo: .alerta, tamano: 13, trazo: 1.7).foregroundStyle(Diseno.ambar)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
            }
            Text(v.texto)
                .font(Diseno.letra(12.5, v.nivel == .alerta ? .semibold : .regular))
                .foregroundStyle(v.nivel == .alerta ? Diseno.tinta : Diseno.gris)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// El análisis en dos columnas (.analisis): quién la hizo y qué hace a la izquierda; qué es y su historia a la derecha.
/// La línea que lo separa de la cabecera lleva a su derecha el botón para plegarlo.
struct AnalisisApp: View {
    @EnvironmentObject var tienda: Tienda
    let ficha: Ficha
    @AppStorage("visorPlegado") private var plegado = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                Rectangle().fill(Diseno.linea).frame(height: 1)
                Button(plegado ? "Ver análisis completo" : "Ocultar análisis") { plegado.toggle() }
                    .buttonStyle(Enlace())
                    .help(plegado ? "Mostrar el análisis completo" : "Dejar solo el resumen")
            }
            if !plegado {
                let grupos = ficha.grupos(tienda.contextoFicha)
                let izquierda = grupo("Quién la hizo", grupos) + grupo("Qué hace en tu Mac", grupos)
                let derecha = grupo("Qué es", grupos) + grupo("Historia", grupos)
                HStack(alignment: .top, spacing: 36) {
                    columna(izquierda)
                    columna(derecha)
                }
                .padding(.top, 8)
            }
        }
    }

    private func grupo(_ titulo: String, _ grupos: [GrupoFicha]) -> [GrupoFicha] { grupos.filter { $0.titulo == titulo } }

    private func columna(_ grupos: [GrupoFicha]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(grupos, id: \.titulo) { grupo in
                VStack(alignment: .leading, spacing: 0) {
                    Text(grupo.titulo).font(Diseno.letra(12, .semibold)).foregroundStyle(Diseno.gris)
                        .padding(.bottom, 6)
                    ForEach(grupo.filas, id: \.self) { fila in
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text(fila.etiqueta).font(Diseno.letra(12.5)).foregroundStyle(Diseno.gris)
                                .frame(width: 112, alignment: .leading)
                            Text(fila.valor).font(Diseno.letra(12.5)).foregroundStyle(Diseno.tinta)
                                .lineSpacing(3.5).lineLimit(4)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: 18.75, alignment: .top)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
