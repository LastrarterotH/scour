import AppKit

// Dibuja el ícono de The Eliminator: la mirada de una máquina.
// Placas de acero pulido, una cuenca oscura con el ceño inclinado y, al fondo, un ojo rojo encendido.
// Uso: swift icono.swift salida.png

let lado: CGFloat = 1024
let salida = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icono.png"

func color(_ hex: UInt32, _ alfa: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alfa)
}

func degradado(_ paradas: [(CGFloat, NSColor)]) -> NSGradient {
    NSGradient(colors: paradas.map(\.1), atLocations: paradas.map(\.0), colorSpace: .sRGB)!
}

/// Polígono con las esquinas redondeadas.
func poligono(_ puntos: [NSPoint], radio: CGFloat) -> NSBezierPath {
    let camino = NSBezierPath()
    let n = puntos.count
    func medio(_ a: NSPoint, _ b: NSPoint) -> NSPoint { NSPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
    camino.move(to: medio(puntos[n - 1], puntos[0]))
    for i in 0..<n {
        camino.appendArc(from: puntos[i], to: medio(puntos[i], puntos[(i + 1) % n]), radius: radio)
    }
    camino.close()
    return camino
}

func linea(_ a: NSPoint, _ b: NSPoint, ancho: CGFloat, _ c: NSColor) {
    let camino = NSBezierPath()
    camino.move(to: a)
    camino.line(to: b)
    camino.lineWidth = ancho
    camino.lineCapStyle = .round
    c.setStroke()
    camino.stroke()
}

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(lado), pixelsHigh: Int(lado), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

// Placa base, con el margen que usan los íconos de macOS.
let margen: CGFloat = 100
let placa = NSRect(x: margen, y: margen, width: lado - margen * 2, height: lado - margen * 2)
let forma = NSBezierPath(roundedRect: placa, xRadius: 185, yRadius: 185)

ctx.saveGState()
forma.addClip()

// Acero de fondo: lo que se ve entre las placas.
degradado([(0, color(0x3A404C)), (0.5, color(0x1A1D25)), (1, color(0x0B0C10))]).draw(in: forma, angle: -90)

let ojo = NSPoint(x: 548, y: 492)

// La cuenca: hueco oscuro, con el borde de arriba cayendo hacia la derecha (el ceño).
let cuenca = poligono([NSPoint(x: 196, y: 668), NSPoint(x: 812, y: 566), NSPoint(x: 858, y: 444),
                       NSPoint(x: 640, y: 352), NSPoint(x: 262, y: 408)], radio: 46)

// Placa de la frente: acero pulido que refleja luz arriba y se oscurece hacia el ceño.
let frente = poligono([NSPoint(x: 40, y: 1000), NSPoint(x: 990, y: 1000), NSPoint(x: 990, y: 596),
                       NSPoint(x: 826, y: 590), NSPoint(x: 180, y: 698), NSPoint(x: 40, y: 722)], radio: 30)
degradado([(0, color(0xFFFFFF)), (0.18, color(0xCFD6DF)), (0.46, color(0x7A8391)), (0.76, color(0x39404C)), (1, color(0x1E2229))])
    .draw(in: frente, angle: -82)

// Placa de la mejilla: más en sombra, con el reflejo del suelo abajo.
let mejilla = poligono([NSPoint(x: 40, y: 20), NSPoint(x: 990, y: 20), NSPoint(x: 990, y: 418),
                        NSPoint(x: 872, y: 414), NSPoint(x: 640, y: 318), NSPoint(x: 250, y: 376), NSPoint(x: 40, y: 330)], radio: 30)
degradado([(0, color(0x22262E)), (0.28, color(0x444B58)), (0.6, color(0x9BA4B2)), (0.82, color(0x646C7A)), (1, color(0x2A2E37))])
    .draw(in: mejilla, angle: -98)

// Brillos de bisel: el canto inferior de la frente y el canto superior de la mejilla.
linea(NSPoint(x: 150, y: 707), NSPoint(x: 826, y: 594), ancho: 7, color(0xFFFFFF, 0.55))
linea(NSPoint(x: 826, y: 594), NSPoint(x: 990, y: 600), ancho: 7, color(0xFFFFFF, 0.3))
linea(NSPoint(x: 250, y: 372), NSPoint(x: 640, y: 314), ancho: 6, color(0xFFFFFF, 0.28))
linea(NSPoint(x: 640, y: 314), NSPoint(x: 872, y: 410), ancho: 6, color(0xFFFFFF, 0.4))

// Juntas entre placas: dos líneas finas que le dan escala de máquina.
linea(NSPoint(x: 300, y: 924), NSPoint(x: 236, y: 706), ancho: 5, color(0x0B0C10, 0.55))
linea(NSPoint(x: 306, y: 924), NSPoint(x: 242, y: 706), ancho: 2, color(0xFFFFFF, 0.35))
linea(NSPoint(x: 706, y: 100), NSPoint(x: 762, y: 364), ancho: 5, color(0x0B0C10, 0.6))
linea(NSPoint(x: 712, y: 100), NSPoint(x: 768, y: 366), ancho: 2, color(0xFFFFFF, 0.25))

// Remaches.
for punto in [NSPoint(x: 200, y: 812), NSPoint(x: 838, y: 228)] {
    let remache = NSBezierPath(ovalIn: NSRect(x: punto.x - 17, y: punto.y - 17, width: 34, height: 34))
    degradado([(0, color(0xE8ECF2)), (1, color(0x3A404C))]).draw(in: remache, angle: -70)
    let hueco = NSBezierPath(ovalIn: NSRect(x: punto.x - 8, y: punto.y - 8, width: 16, height: 16))
    color(0x14161C, 0.8).setFill()
    hueco.fill()
}

// El interior de la cuenca: negro, con la sombra del ceño arriba.
color(0x040405).setFill()
cuenca.fill()
ctx.saveGState()
cuenca.addClip()
degradado([(0, color(0x000000, 0.0)), (1, color(0x000000, 0.9))])
    .draw(in: NSRect(x: 150, y: 520, width: 760, height: 190), angle: 90)

// La luz del ojo sobre las paredes de la cuenca.
degradado([(0, color(0xFF2A36, 0.9)), (0.16, color(0xD01220, 0.5)), (0.42, color(0x7A0812, 0.24)), (1, color(0x2A0206, 0))])
    .draw(fromCenter: ojo, radius: 30, toCenter: ojo, radius: 340, options: [])

// Aro del diafragma alrededor del ojo.
for (radio, ancho, alfa) in [(118, 8, 0.55), (150, 3, 0.35)] as [(CGFloat, CGFloat, CGFloat)] {
    let aro = NSBezierPath(ovalIn: NSRect(x: ojo.x - radio, y: ojo.y - radio, width: radio * 2, height: radio * 2))
    aro.lineWidth = ancho
    color(0x050505, alfa).setStroke()
    aro.stroke()
}
ctx.restoreGState()

// Filo rojo: el borde de la cuenca recoge la luz del ojo.
ctx.saveGState()
cuenca.lineWidth = 5
color(0xFF4B55, 0.22).setStroke()
cuenca.stroke()
for radio in stride(from: 340, through: 160, by: -30) as StrideThrough<CGFloat> {
    ctx.saveGState()
    NSBezierPath(ovalIn: NSRect(x: ojo.x - radio, y: ojo.y - radio, width: radio * 2, height: radio * 2)).addClip()
    color(0xFF6A6A, 0.1).setStroke()
    cuenca.stroke()
    ctx.restoreGState()
}
ctx.restoreGState()

// El ojo: casi blanco al centro, rojo vivo alrededor.
ctx.setBlendMode(.plusLighter)
degradado([(0, color(0xFF2A36, 0.42)), (0.4, color(0xFF2A36, 0.08)), (1, color(0xFF2A36, 0))])
    .draw(fromCenter: ojo, radius: 60, toCenter: ojo, radius: 360, options: [])
ctx.setBlendMode(.normal)
degradado([(0, color(0xFFFFFF)), (0.3, color(0xFFD9C9)), (0.55, color(0xFF4A3C)), (0.8, color(0xE80F1E)), (1, color(0xE80F1E, 0))])
    .draw(fromCenter: ojo, radius: 0, toCenter: ojo, radius: 96, options: [])

// Destello horizontal y vertical, como el de una lente.
ctx.setBlendMode(.plusLighter)
degradado([(0, color(0xFF5A5A, 0)), (0.35, color(0xFF8A7A, 0.55)), (0.5, color(0xFFFFFF, 0.95)), (0.65, color(0xFF8A7A, 0.55)), (1, color(0xFF5A5A, 0))])
    .draw(in: NSRect(x: ojo.x - 400, y: ojo.y - 5, width: 800, height: 10), angle: 0)
degradado([(0, color(0xFF5A5A, 0)), (0.5, color(0xFFFFFF, 0.5)), (1, color(0xFF5A5A, 0))])
    .draw(in: NSRect(x: ojo.x - 250, y: ojo.y - 13, width: 500, height: 26), angle: 0)
degradado([(0, color(0xFF5A5A, 0)), (0.5, color(0xFFFFFF, 0.8)), (1, color(0xFF5A5A, 0))])
    .draw(in: NSRect(x: ojo.x - 4, y: ojo.y - 150, width: 8, height: 300), angle: 90)
ctx.setBlendMode(.normal)

// Viñeta: oscurece las esquinas para que la mirada mande.
degradado([(0, color(0x000000, 0)), (0.7, color(0x000000, 0.08)), (1, color(0x000000, 0.42))])
    .draw(fromCenter: NSPoint(x: 512, y: 512), radius: 250, toCenter: NSPoint(x: 512, y: 512), radius: 640, options: [])

// Filo de luz en el contorno de la placa.
let filo = NSBezierPath(roundedRect: placa.insetBy(dx: 3, dy: 3), xRadius: 182, yRadius: 182)
filo.lineWidth = 6
color(0xFFFFFF, 0.22).setStroke()
filo.stroke()
ctx.restoreGState()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: salida))
