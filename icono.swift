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

// Retícula de macOS, como Seer: todo se traslada 100 y se escala por 824/1024 (squircle de 824 centrado).
let ctx = NSGraphicsContext.current!.cgContext
ctx.translateBy(x: 100, y: 100)
ctx.scaleBy(x: 824.0 / 1024, y: 824.0 / 1024)

/// Rectángulo de esquinas continuas (como los íconos de macOS), igual que el de Seer. Es simétrico arriba/abajo.
func squircle(_ rect: CGRect, radio r: CGFloat) -> CGPath {
    let p = CGMutablePath()
    func esquina(_ t: (CGFloat, CGFloat) -> CGPoint) {
        p.addLine(to: t(1.52866483 * r, 0))
        p.addCurve(to: t(0.63149379 * r, 0.07491139 * r), control1: t(1.08849296 * r, 0), control2: t(0.86840694 * r, 0))
        p.addCurve(to: t(0.07491139 * r, 0.63149379 * r), control1: t(0.37282383 * r, 0.16905899 * r), control2: t(0.16905899 * r, 0.37282383 * r))
        p.addCurve(to: t(0, 1.52866483 * r), control1: t(0, 0.86840694 * r), control2: t(0, 1.08849296 * r))
    }
    p.move(to: CGPoint(x: rect.minX + 1.52866483 * r, y: rect.minY))
    esquina { CGPoint(x: rect.maxX - $0, y: rect.minY + $1) }
    esquina { CGPoint(x: rect.maxX - $1, y: rect.maxY - $0) }
    esquina { CGPoint(x: rect.minX + $0, y: rect.maxY - $1) }
    esquina { CGPoint(x: rect.minX + $1, y: rect.minY + $0) }
    p.closeSubpath()
    return p
}

// Fondo: degradé vertical de #FFFFFF (arriba) a #EEEEF1 (abajo), recortado al squircle de radio 230.
ctx.saveGState()
ctx.addPath(squircle(CGRect(x: 0, y: 0, width: lado, height: lado), radio: 230))
ctx.clip()
let degradado = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: [
    color(0xFFFFFF).cgColor, color(0xEEEEF1).cgColor] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(degradado, start: CGPoint(x: 0, y: lado), end: CGPoint(x: 0, y: 0), options: [])
ctx.restoreGState()

// Filo: 4 de ancho al 8 % de negro, a 2 del borde.
ctx.addPath(squircle(CGRect(x: 2, y: 2, width: 1020, height: 1020), radio: 228))
ctx.setStrokeColor(color(0x000000, 0.08).cgColor)
ctx.setLineWidth(4)
ctx.strokePath()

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
