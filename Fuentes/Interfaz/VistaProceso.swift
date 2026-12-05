import SwiftUI
import AppKit

// MARK: - Fila de una acción del registro

struct FilaAccion: View {
    let accion: Accion
    let entorno: Entorno

    private var color: Color {
        if !accion.ok { return Tema.carmin }
        switch accion.tipo {
        case "omitido", "aviso": return Tema.aviso
        case "verificar": return Tema.exito
        default: return Tema.tintaSuave
        }
    }

    private var icono: String {
        if !accion.ok { return "xmark.circle.fill" }
        switch accion.tipo {
        case "papelera": return "trash"
        case "borrar": return "minus.circle"
        case "servicio": return "bolt.slash"
        case "cerrar": return "xmark.app"
        case "dock": return "dock.rectangle"
        case "llavero": return "key"
        case "limpieza": return "sparkles"
        case "omitido": return "arrow.uturn.right"
        case "verificar": return "checkmark.seal"
        default: return "info.circle"
        }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Image(systemName: icono).font(.system(size: 11)).foregroundStyle(color).frame(width: 15)
            Text(Bitacora.nombreDeTipo(accion.tipo))
                .font(Tema.rotulo(10)).textCase(.uppercase).foregroundStyle(Tema.tintaSuave)
                .frame(width: 98, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(entorno.legible(accion.objetivo))
                    .font(Tema.menor).foregroundStyle(Tema.tinta)
                    .lineLimit(1).truncationMode(.middle)
                    .help(accion.objetivo)
                if !accion.detalle.isEmpty {
                    Text(accion.detalle).font(Tema.menor).foregroundStyle(accion.ok ? Tema.tintaSuave : Tema.carmin)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 6)
            if accion.conAdmin {
                Image(systemName: "lock.fill").font(.system(size: 9)).foregroundStyle(Tema.tintaSuave)
                    .help("Hecho con permisos de administrador")
            }
            if accion.bytes > 0 {
                Text(Formato.bytes(accion.bytes)).font(Tema.menor.monospacedDigit()).foregroundStyle(Tema.tintaSuave)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 5)
    }
}

struct ListaAcciones: View {
    let acciones: [Accion]
    let entorno: Entorno

    var body: some View {
        VStack(spacing: 0) {
            ForEach(acciones) { a in
                FilaAccion(accion: a, entorno: entorno)
                if a.id != acciones.last?.id {
                    Rectangle().fill(Tema.trazo.opacity(0.5)).frame(height: 1).padding(.leading, 36)
                }
            }
        }
        .padding(.vertical, 3)
        .background(Biselado(corte: 9).fill(Tema.tarjeta))
        .overlay(Biselado(corte: 9).strokeBorder(Tema.trazo))
    }
}

// MARK: - Progreso

struct VistaProgreso: View {
    @EnvironmentObject var tienda: Tienda

    private var pendientes: [Rastro] {
        let quitadas = tienda.rutasQuitadas
        return tienda.enDesinstalacion.filter { !quitadas.contains($0.ruta) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                if let app = tienda.actual { IconoApp(ruta: app.ruta, lado: 48) }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Eliminando \(tienda.actual?.nombre ?? "la app")…").font(Tema.titular(28)).textCase(.uppercase).foregroundStyle(Tema.cromo)
                    Text("No cierres esta ventana. Si macOS pide tu contraseña, es para lo que está en zonas del sistema.")
                        .font(Tema.menor).foregroundStyle(Tema.tintaSuave)
                }
                Spacer()
                Text("\(Int(tienda.progreso * 100)) %").font(Tema.cifra(24)).foregroundStyle(Tema.carmin)
            }
            VStack(alignment: .leading, spacing: 8) {
                Huella(partes: bytesPorCategoria(pendientes), altura: 20,
                       total: Rastro.bytesTotales(de: tienda.enDesinstalacion))
                Text("La huella se vacía a medida que se quita cada parte.")
                    .font(Tema.menor).foregroundStyle(Tema.tintaSuave)
            }
            ScrollViewReader { lector in
                ScrollView {
                    ListaAcciones(acciones: tienda.acciones, entorno: tienda.entorno)
                    Color.clear.frame(height: 1).id("fin")
                }
                .onChange(of: tienda.acciones.count) { _, _ in
                    lector.scrollTo("fin", anchor: .bottom)
                }
            }
        }
        .padding(.horizontal, 28).padding(.vertical, 22)
    }
}

// MARK: - Resultado

struct ResumenInforme: View {
    @EnvironmentObject var tienda: Tienda
    let informe: Informe
    var conIcono = true

    private var quitados: Int {
        informe.acciones.filter { $0.ok && ["borrar", "papelera", "dock", "llavero"].contains($0.tipo) }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 14) {
                if conIcono {
                    Image(systemName: informe.limpio ? "scope" : "exclamationmark.triangle.fill")
                        .font(.system(size: 40, weight: .medium))
                        .foregroundStyle(informe.limpio ? Tema.carmin : Tema.aviso)
                        .shadow(color: (informe.limpio ? Tema.carmin : Tema.aviso).opacity(0.5), radius: 10)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Rotulo(texto: informe.limpio ? "Objetivo eliminado" : "Misión incompleta", tamano: 11,
                           color: informe.limpio ? Tema.carmin : Tema.aviso)
                    Text(informe.limpio ? "Hasta la vista, \(informe.app.nombre)." : "\(informe.app.nombre): la eliminación quedó incompleta")
                        .font(Tema.titular(32)).textCase(.uppercase).foregroundStyle(Tema.cromo)
                    Text(Bitacora.detalle(informe)).font(Tema.cuerpo).foregroundStyle(Tema.tintaSuave)
                }
            }
            HStack(alignment: .top, spacing: 28) {
                Cifra(valor: "\(quitados)", nombre: quitados == 1 ? "elemento quitado" : "elementos quitados")
                Cifra(valor: Formato.bytes(informe.bytesLiberados),
                      nombre: informe.modo == .papelera ? "en la Papelera" : "liberados")
                Cifra(valor: Formato.segundos(informe.duracion), nombre: "de trabajo")
                Cifra(valor: Formato.fecha(informe.fecha), nombre: informe.modo.titulo, chica: true)
            }
            if informe.modo == .papelera && informe.bytesLiberados > 0 {
                Text("Todo quedó en la Papelera. El espacio se libera cuando la vacíes; hasta entonces puedes recuperarlo.")
                    .font(Tema.menor).foregroundStyle(Tema.tintaSuave)
            }
            if !informe.fallidas.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Rotulo(texto: "Lo que no se pudo hacer", tamano: 12)
                    ListaAcciones(acciones: informe.fallidas, entorno: tienda.entorno)
                }
            }
            let sinIntentar = informe.restantes.filter { r in !informe.fallidas.contains { $0.objetivo == r.ruta } }
            if !sinIntentar.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Rotulo(texto: "Lo que sigue en el disco", tamano: 12)
                    Text("No estaba marcado, o volvió a aparecer después de borrarlo.")
                        .font(Tema.menor).foregroundStyle(Tema.tintaSuave)
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(sinIntentar) { r in
                            HStack(spacing: 8) {
                                Circle().fill(Tema.color(r.categoria)).frame(width: 7, height: 7)
                                Text(r.clase == .archivo ? tienda.entorno.legible(r.ruta) : r.ruta)
                                    .font(Tema.menor).foregroundStyle(Tema.tinta).lineLimit(1).truncationMode(.middle)
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Biselado(corte: 9).fill(Tema.tarjeta))
                    .overlay(Biselado(corte: 9).strokeBorder(Tema.trazo))
                }
            }
        }
    }
}

struct Cifra: View {
    let valor: String
    let nombre: String
    var chica = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(valor).font(Tema.cifra(chica ? 14 : 20)).foregroundStyle(Tema.tinta)
                .frame(height: 26, alignment: .bottomLeading)
            Text(nombre).font(Tema.menor).foregroundStyle(Tema.tintaSuave)
        }
    }
}

struct VistaResultado: View {
    @EnvironmentObject var tienda: Tienda

    var body: some View {
        if let informe = tienda.informe {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if !tienda.accesoTotal && !informe.limpio { AvisoAcceso() }
                        ResumenInforme(informe: informe)
                        VStack(alignment: .leading, spacing: 6) {
                            Rotulo(texto: "Todo lo que se hizo", tamano: 12)
                            ListaAcciones(acciones: informe.acciones, entorno: tienda.entorno)
                        }
                    }
                    .padding(.horizontal, 28).padding(.vertical, 22)
                }
                Rectangle().fill(Tema.trazo).frame(height: 1)
                HStack(spacing: 10) {
                    if informe.archivo != nil {
                        Button("Abrir el registro") { tienda.abrirRegistro(informe) }.buttonStyle(BotonContorno())
                        Button("Mostrar en el Finder") { tienda.mostrarEnFinder(informe.archivo!) }.buttonStyle(BotonContorno())
                    }
                    Spacer()
                    if !informe.limpio {
                        Button("Revisar lo que quedó") { tienda.volverABuscar() }.buttonStyle(BotonContorno())
                    }
                    Button("Listo") { tienda.cerrarResultado() }
                        .buttonStyle(BotonLleno())
                        .keyboardShortcut(.defaultAction)
                }
                .padding(.horizontal, 28).padding(.vertical, 14)
            }
        }
    }
}

// MARK: - Historial

struct VistaHistorial: View {
    @EnvironmentObject var tienda: Tienda
    @State private var abierto: String? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Historial").font(Tema.titular(34)).textCase(.uppercase).foregroundStyle(Tema.cromo)
                if tienda.historial.isEmpty {
                    Text("Todavía no hay eliminaciones. Cuando quites una app, su registro aparece aquí con todo lo que se hizo.")
                        .font(Tema.cuerpo).foregroundStyle(Tema.tintaSuave)
                        .frame(maxWidth: 480, alignment: .leading)
                } else {
                    Text("Cada registro también queda guardado como archivo de texto, por si quieres revisarlo fuera de la app.")
                        .font(Tema.menor).foregroundStyle(Tema.tintaSuave)
                    ForEach(tienda.historial) { informe in
                        FilaHistorial(informe: informe, abierto: abierto == informe.id) {
                            abierto = abierto == informe.id ? nil : informe.id
                        }
                    }
                }
            }
            .padding(.horizontal, 28).padding(.vertical, 22)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct FilaHistorial: View {
    @EnvironmentObject var tienda: Tienda
    let informe: Informe
    let abierto: Bool
    let alternar: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: alternar) {
                HStack(spacing: 10) {
                    Image(systemName: abierto ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .semibold)).foregroundStyle(Tema.tintaSuave).frame(width: 10)
                    Image(systemName: informe.limpio ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 13)).foregroundStyle(informe.limpio ? Tema.exito : Tema.aviso)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(informe.app.nombre).font(.system(size: 13, weight: .semibold)).foregroundStyle(Tema.tinta)
                        Text(Formato.fecha(informe.fecha)).font(Tema.menor).foregroundStyle(Tema.tintaSuave)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(Formato.bytes(informe.bytesLiberados)).font(Tema.menor.monospacedDigit()).foregroundStyle(Tema.tinta)
                        Text(informe.modo.titulo).font(Tema.menor).foregroundStyle(Tema.tintaSuave)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if abierto {
                Rectangle().fill(Tema.trazo).frame(height: 1)
                VStack(alignment: .leading, spacing: 12) {
                    if let ficha = informe.ficha {
                        Text(ficha.frase(nombre: informe.app.nombre) + " " + ficha.veredicto.texto)
                            .font(Tema.cuerpo).foregroundStyle(Tema.tinta)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(Bitacora.resumen(informe)).font(Tema.cuerpo).foregroundStyle(Tema.tintaSuave)
                    ListaAcciones(acciones: informe.acciones, entorno: tienda.entorno)
                    if informe.archivo != nil {
                        HStack(spacing: 10) {
                            Button("Abrir el registro") { tienda.abrirRegistro(informe) }.buttonStyle(BotonContorno())
                            Button("Mostrar en el Finder") { tienda.mostrarEnFinder(informe.archivo!) }.buttonStyle(BotonContorno())
                        }
                    }
                }
                .padding(12)
            }
        }
        .background(Biselado(corte: 9).fill(Tema.tarjeta))
        .overlay(Biselado(corte: 9).strokeBorder(Tema.trazo))
    }
}
