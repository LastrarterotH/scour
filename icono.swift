import AppKit

// Dibuja el ícono de Scour: Barrido. Tres pasadas curvas, paralelas y escalonadas, y un punto rojo por delante.
// Es la misma geometría que barrido() y centrar() de diseno/maquetas/scour.html (sección 6.1 del diseño).
// Se calcula en coordenadas de la maqueta (y hacia abajo) y se voltea al dibujar.
// Uso: icono salida.png

let lado: CGFloat = 1024
let salida = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icono.png"

func color(_ hex: UInt32, _ alfa: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alfa)
}

typealias P = (x: Double, y: Double)

let tinta = color(0x111113)
let rojo = color(0xE5281F)

// Curva base: Bézier cúbica de la maqueta.
let p0: P = (0, 0), p1: P = (170, -10), p2: P = (330, -120), p3: P = (440, -300)
func bezier(_ f: Double) -> P {
    let g = 1 - f
    return (g * g * g * p0.x + 3 * g * g * f * p1.x + 3 * g * f * f * p2.x + f * f * f * p3.x,
            g * g * g * p0.y + 3 * g * g * f * p1.y + 3 * g * f * f * p2.y + f * f * f * p3.y)
}
let base = (0...120).map { bezier(Double($0) / 120) }

// Tres pasadas: (separación, desde, hasta). Cada una se desplaza por la normal hacia abajo a la derecha.
let trazos: [[P]] = [(0.0, 0.0, 1.0), (1, 0.1, 0.9), (2, 0.22, 0.76)].map { (k, desde, hasta) in
    var salidaTrazo: [P] = []
    for i in 1..<base.count {
        let f = Double(i) / Double(base.count - 1)
        if f < desde || f > hasta { continue }
        let a = base[i - 1], b = base[i]
        let l = hypot(b.x - a.x, b.y - a.y)
        let nx = (b.y - a.y) / l, ny = -(b.x - a.x) / l
        salidaTrazo.append((b.x - nx * k * 96, b.y - ny * k * 96))
    }
    return salidaTrazo
}

// El punto rojo, 120 unidades más allá del final de la primera pasada, en su misma dirección.
let primera = trazos[0]
let a4 = primera[primera.count - 4], b1 = primera[primera.count - 1]
let l4 = hypot(b1.x - a4.x, b1.y - a4.y)
let radioPunto = 60.0
let punto: P = (b1.x + (b1.x - a4.x) / l4 * 120, b1.y + (b1.y - a4.y) / l4 * 120)

// Centrado por contorno (incluye el punto) y un 12 % más grande.
var xs = trazos.flatMap { $0.map(\.x) } + [punto.x - radioPunto, punto.x + radioPunto]
var ys = trazos.flatMap { $0.map(\.y) } + [punto.y - radioPunto, punto.y + radioPunto]
let cx = (xs.min()! + xs.max()!) / 2, cy = (ys.min()! + ys.max()!) / 2
let k = 1.12
func X(_ x: Double) -> CGFloat { CGFloat(512 + (x - cx) * k) }
func Y(_ y: Double) -> CGFloat { lado - CGFloat(512 + (y - cy) * k) }   // voltea: AppKit tiene y hacia arriba

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(lado), pixelsHigh: Int(lado), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Fondo: squircle de radio 230 con degradé vertical de #FFFFFF a #EEEEF1.
let caja = NSRect(x: 0, y: 0, width: lado, height: lado)
let forma = NSBezierPath(roundedRect: caja, xRadius: 230, yRadius: 230)
NSGradient(colors: [color(0xFFFFFF), color(0xEEEEF1)], atLocations: [0, 1], colorSpace: .sRGB)!
    .draw(in: forma, angle: -90)

// Filo de 4 unidades al 8 % de negro, dentro del borde.
let filo = NSBezierPath(roundedRect: caja.insetBy(dx: 2, dy: 2), xRadius: 228, yRadius: 228)
filo.lineWidth = 4
color(0x000000, 0.08).setStroke()
filo.stroke()

// Las tres pasadas: trazo de 46, puntas y uniones redondas.
tinta.setStroke()
for t in trazos {
    let camino = NSBezierPath()
    camino.move(to: NSPoint(x: X(t[0].x), y: Y(t[0].y)))
    for q in t.dropFirst() { camino.line(to: NSPoint(x: X(q.x), y: Y(q.y))) }
    camino.lineWidth = 46
    camino.lineCapStyle = .round
    camino.lineJoinStyle = .round
    camino.stroke()
}

// El punto rojo.
rojo.setFill()
NSBezierPath(ovalIn: NSRect(x: X(punto.x) - 60, y: Y(punto.y) - 60, width: 120, height: 120)).fill()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: salida))
