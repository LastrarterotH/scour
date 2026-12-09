# Scour: plan de construcción

> **Para agentes:** SUB-HABILIDAD REQUERIDA: usar superpowers:subagent-driven-development (recomendado) o superpowers:executing-plans para ejecutar este plan tarea por tarea. Los pasos usan casillas (`- [ ]`) para el seguimiento.

**Meta:** convertir The Eliminator en Scour, con el estilo de Seer, sin cambiar lo que encuentra ni cómo borra.

**Arquitectura:** el núcleo (`Fuentes/Nucleo`, sin interfaz, con pruebas en `Pruebas/main.swift`) recibe el nombre nuevo, el traspaso de registros, el ícono guardado y dos ayudas de texto. La interfaz (`Fuentes/Interfaz`, SwiftUI) se rehace pantalla por pantalla sobre un `Diseno` nuevo, con la maqueta como referencia. Lo irreversible (instalar, traspaso real, renombrar en GitHub, mover la carpeta) va al final.

**Herramientas:** Swift en modo 5 con `swiftc` y Command Line Tools (SDK 26.5, sin Xcode), SwiftUI y AppKit, `iconutil`, `gh`.

**Diseño:** `diseno/2026-12-08-scour-design.md` (manda en lo escrito) y la maqueta `diseno/maquetas/scour.html` con sus capturas en `diseno/maquetas/capturas/` (manda en lo visible). Leer los dos antes de cada tarea de interfaz.

## Restricciones globales

- Rama `scour`. Commits con `git -c user.name="Claude Opus 5.5" -c user.email="noreply@anthropic.com" commit`, mensaje en español y última línea `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Nada de este plan, del código ni de los commits nombra a la persona que pidió la app.
- `./probar.sh` termina con "N de N pruebas pasaron" en cada tarea (hoy N = 125).
- La interfaz se compila con `./build.sh --local`. **Solo la tarea 11 instala.**
- Para mirar pantallas se usa `.build/Scour.app/Contents/MacOS/Scour --foto <carpeta> <app>`, nunca capturas de la pantalla del usuario.
- Copy: español latino neutro con tú, sin raya (—), comillas normales "…" (nunca «»).
- Colores, medidas y tonos: exactamente los de la sección 6.1 del diseño.
- El rojo `#E5281F` solo va en el botón Eliminar, en la × de una acción fallida y en el punto del logotipo.
- Ventana siempre clara: `NSApp.appearance = NSAppearance(named: .aqua)`.
- No se modifica nada en `~/Code/grabadora-pantalla`.

## Puntos a vigilar

Casos que el diseño implica pero que ninguna prueba obvia cubre. Cada línea tiene su prueba en la tarea indicada.

1. **El traspaso se corta a mitad** (la app se cierra o falla un movimiento): en el siguiente arranque continúa sin duplicar ni perder nada. Prueba en la tarea 2: "el traspaso se puede repetir sin duplicar".
2. **Guardar el ícono falla:** el registro igual se guarda, sin ícono. Prueba en la tarea 3: "si el ícono no se puede escribir, el registro se guarda igual".
3. **Singular y plural en el Historial** (1 app, 0 apps) y fechas de hoy, ayer o de otro año. Pruebas en la tarea 7: "título del historial en singular y plural" y "fecha relativa: hoy, ayer y otro día".
4. **Reintentar cuando no queda nada que quitar:** no abre la confirmación vacía. Revisión manual en la tarea 7, paso de `--foto`.
5. **Nombres y rutas muy largos** en la cabecera, la lista y las filas: se cortan al medio en una línea, sin romper la ventana. Revisión con `--foto` en la tarea 9, usando el nombre falso largo que agrega esa tarea.

---

### Tarea 1: nombre nuevo en el núcleo y en las carpetas temporales (código de seguridad)

**Archivos:**
- Modificar: `Fuentes/Nucleo/Modelos.swift:5-9` (enum `Marca`)
- Modificar: `Fuentes/Nucleo/Admin.swift:33`, `Fuentes/Nucleo/Desinstalador.swift:151`, `Fuentes/Nucleo/Privilegiado.swift:70`, `Fuentes/Nucleo/Utilidades.swift:23`, `Fuentes/Nucleo/Guardia.swift:85`
- Modificar: `build.sh` (todos los nombres e Info.plist), `Fuentes/Interfaz/Principal.swift` (`EliminatorApp` pasa a `ScourApp`)
- Probar: `Pruebas/main.swift`

**Interfaces que produce:**
```swift
enum Marca {
    static let nombre = "Scour"
    static let identificador = "local.scour"
    static let nombresAnteriores = ["The Eliminator"]
    static let prefijoInterno = "scour"
    /// "/Users/Shared/.scour-": la carpeta de entrega empieza así (sin raíz).
    static var prefijoEntrega: String { "/Users/Shared/." + prefijoInterno + "-" }
}
```

- [ ] **Paso 1: actualizar las pruebas al nombre nuevo.**
  - En `Pruebas/main.swift`, cambiar cada `"/Users/Shared/.the-eliminator-…"` por `Marca.prefijoEntrega + "…"` (también el filtro `".the-eliminator-"` de la línea 844), cada carpeta temporal `"eliminator-…"` por `"scour-…"`, y los textos de ejemplo de las líneas 378 y 380 (`/Applications/Scour.app/Contents/MacOS/Scour` y "Scour necesita…").
  - En la sección "Marca":
    - la prueba de la Guardia pasa a `"los registros propios de Scour y los de The Eliminator no se pueden borrar"`, con `!g.esBorrable("/Users/ana/Library/Application Support/Scour")` y `!g.esBorrable("/Users/ana/Library/Application Support/The Eliminator")`;
    - el sufijo esperado de `Bitacora.porDefecto.carpeta` es `"/Library/Application Support/Scour/Registros"`;
    - el texto del registro contiene `"Scour"`.
- [ ] **Paso 2: agregar la prueba del prefijo viejo** en "Administrador a prueba de trampas":
  ```swift
  prueba("ya no entrega en una carpeta con el prefijo viejo") {
      archivo(e.lib("Caches/com.acme.sexto/x"))
      let vieja = e.sis("/Users/Shared/.the-eliminator-prueba")
      carpeta(vieja + "/0")
      let res = GuionAdmin.interpretar(Privilegiado.ejecutar(lote(e, [.mover(e.lib("Caches/com.acme.sexto"), aCarpeta: vieja + "/0", comoApp: false)])), total: 1)
      try igual(res[0]?.ok, false)
      try esperar(res[0]?.detalle.contains("El destino no es la carpeta de entrega.") == true)
      try esperar(existe(e.lib("Caches/com.acme.sexto/x")))
  }
  ```
- [ ] **Paso 3: correr `./probar.sh`.** Esperado: fallan las pruebas de Marca, la nueva y las de entrega (todavía usan el prefijo viejo).
- [ ] **Paso 4: implementar.**
  - Escribir `Marca` como en Interfaces.
  - Molde de `mktemp`: `carpetaSegura + "/." + Marca.prefijoInterno + ".XXXXXXXX"`.
  - Carpeta de entrega: `entorno.sis(Marca.prefijoEntrega) + UUID().uuidString`, manteniendo la creación de `/Users/Shared` y los permisos 0o700.
  - Comprobación del ayudante: `carpeta.hasPrefix(lote.raiz + Marca.prefijoEntrega)`, sin tocar el resto del `guard`.
  - Etiqueta de cola: `Marca.prefijoInterno + ".proceso"`.
  - Guardia: proteger `e.lib("Application Support/" + n)` para cada `n` en `[Marca.nombre] + Marca.nombresAnteriores`.
  - Cambio mecánico: no se reescribe ninguna otra lógica.
- [ ] **Paso 5: cambiar `build.sh`.**
  - Nombres: `.build/Scour.app`, ejecutable `Scour`, `CFBundleName` y `CFBundleDisplayName` `Scour`, `CFBundleIdentifier` `local.scour`, versión `3.0` y build `3`.
  - `NSAppleEventsUsageDescription`: "Scour pide la contraseña de administrador para quitar lo que las apps dejan en zonas del sistema.".
  - Al instalar: `pkill -x "Scour"`, `pkill -x "The Eliminator"`, borrar `"${destino:?}/Scour.app"` y `"${destino:?}/The Eliminator.app"`, copiar y avisar `Instalada en $destino/Scour.app`.
  - Primera línea del comentario: "Compila Scour y la instala en /Applications.".
  - Renombrar `EliminatorApp` a `ScourApp`.
- [ ] **Paso 6: correr `./probar.sh` y `./build.sh --local`.** Esperado: "126 de 126 pruebas pasaron" y "Lista: .build/Scour.app".
- [ ] **Paso 7: revisión de seguridad independiente.**
  - Un agente opus en solo lectura revisa `git diff main -- Fuentes/Nucleo/Admin.swift Fuentes/Nucleo/Desinstalador.swift Fuentes/Nucleo/Privilegiado.swift Fuentes/Nucleo/Guardia.swift`, con `REVISION.md` como contexto. Se le pide que busque rutas que el ayudante aceptaría y antes rechazaba, y al revés.
  - Esperado: "nada grave". Si encuentra algo, se corrige y se repite.
  - El resultado se guarda para la tarea 10.
- [ ] **Paso 8: commit** "Scour en el núcleo: nombre, identificador y prefijo interno, con revisión de seguridad".

### Tarea 2: traspaso de los registros

**Archivos:**
- Crear: `Fuentes/Nucleo/Traspaso.swift`
- Modificar: `Fuentes/Nucleo/Consola.swift` (`--registros`)
- Probar: `Pruebas/main.swift`, en una sección nueva "Traspaso"

**Interfaces que produce:**
```swift
enum Traspaso {
    /// Mueve todo lo que hay en `vieja` a `nueva` sin sobrescribir; devuelve cuántos archivos movió.
    static func moverRegistros(desde vieja: String, hacia nueva: String) throws -> Int
    /// Traspasa los registros de cada nombre anterior a `Bitacora.porDefecto.carpeta`.
    /// Nunca se llama desde `--privilegiado`.
    @discardableResult static func traspasarAnteriores(home: String = NSHomeDirectory()) -> Int
}
```

Comportamiento:
- Si `vieja` no existe, devuelve 0 y no crea `nueva`.
- Los archivos se agrupan por nombre sin extensión (un registro son su `.json`, su `.txt` y su `.png`). Si cualquier archivo del grupo choca con uno de `nueva`, todo el grupo toma el primer sufijo libre `" (n)"`, desde n = 2, antes de la extensión.
- Después se quita `vieja` si quedó vacía, y luego su carpeta madre (la de soporte vieja) si también quedó vacía.
- Nada se borra.

- [ ] **Paso 1: escribir las pruebas.**
  - `"el traspaso mueve los registros viejos a la carpeta nueva"`: vieja con `a.json` y `a.txt`. Esperado: devuelve 2, los dos están en nueva y la carpeta vieja y su madre ya no existen.
  - `"el traspaso no sobrescribe: el grupo que choca toma un sufijo"`: nueva con `a.json` ("nuevo"); vieja con `a.json` ("viejo") y `a.txt`. Esperado: `nueva/a.json` dice "nuevo", `nueva/a (2).json` dice "viejo" y existe `nueva/a (2).txt`.
  - `"el traspaso deja la carpeta vieja si le queda algo"`: la madre vieja tiene además `config.plist`. Esperado: `Registros` ya no existe y la madre con `config.plist` sigue.
  - `"sin carpeta vieja no hace nada"`: devuelve 0 y `!existe(nueva)`.
  - `"el traspaso se puede repetir sin duplicar"` (punto a vigilar 1): primera llamada con `a.json`; luego aparece `b.json` en vieja y se llama de nuevo. Esperado: devuelve 1, en nueva quedan exactamente `a.json` y `b.json` y no hay ningún `(2)`.
- [ ] **Paso 2: correr `./probar.sh`.** Esperado: no compila porque falta `Traspaso`.
- [ ] **Paso 3: implementar `Traspaso`.**
  - Mover con `FileManager.moveItem`. Los enlaces se mueven como enlaces.
  - `traspasarAnteriores` arma `home + "/Library/Application Support/" + n + "/Registros"` para cada `n` en `Marca.nombresAnteriores` y atrapa los errores (sin traspaso, la app sigue).
- [ ] **Paso 4: en `Consola.swift`, `--registros` llama a `Traspaso.traspasarAnteriores()`** antes de listar.
- [ ] **Paso 5: correr `./probar.sh`.** Esperado: "131 de 131 pruebas pasaron".
- [ ] **Paso 6: commit** "Traspaso de los registros de The Eliminator a Scour".

### Tarea 3: ícono guardado en cada registro

**Archivos:**
- Modificar: `Fuentes/Nucleo/Modelos.swift` (struct `Informe`), `Fuentes/Nucleo/Bitacora.swift`
- Modificar: `Fuentes/Interfaz/Vistas.swift` (`IconoApp`), `Fuentes/Interfaz/Tienda.swift` (`desinstalar`)
- Probar: `Pruebas/main.swift`, en la sección "Marca"

**Interfaces que produce:**
```swift
// Informe
var icono: String? = nil            // nombre del PNG junto al .json, p. ej. "2026-12-08_184200 Fantasma.png"
// Bitacora
@discardableResult func guardar(_ informe: Informe, entorno: Entorno, icono: Data? = nil) throws -> String
func rutaIcono(de informe: Informe) -> String?   // ruta del PNG si existe; nil si no
// IconoApp (Interfaz)
static func png(ruta: String, lado: Int = 128) -> Data?
```

- [ ] **Paso 1: escribir las pruebas.**
  - `"el registro guarda el ícono junto al json"`: `guardar(informe, entorno: e, icono: Data([1,2,3]))`. Esperado: existe un `.png` con el mismo nombre base que el `.json` devuelto, `listar().first?.icono` es ese nombre y `rutaIcono(de:)` no es nil.
  - `"un registro sin ícono se lee igual y no tiene ruta de ícono"`: con el JSON viejo de la prueba actual. Esperado: `icono == nil` y `rutaIcono(de:) == nil`.
  - `"si el ícono no se puede escribir, el registro se guarda igual"` (punto a vigilar 2): crear antes una carpeta con el nombre exacto que tendría el `.png`. Para eso, guardar una vez sin ícono para saber el nombre base, borrar ese `.json` y `.txt`, crear la carpeta `base + ".png"` y guardar de nuevo con ícono. Esperado: el `.json` existe y `listar().first?.icono == nil`.
- [ ] **Paso 2: correr `./probar.sh`.** Esperado: no compila.
- [ ] **Paso 3: implementar.**
  - El ícono se escribe antes del JSON, con el mismo nombre base y sufijo que el `.json` elegido.
  - Si la escritura falla, `icono` queda nil y se sigue.
  - `rutaIcono` devuelve `carpeta + "/" + icono` solo si existe.
- [ ] **Paso 4: en la interfaz.**
  - `IconoApp.png` dibuja `NSWorkspace.shared.icon(forFile:)` en un bitmap de `lado × lado` y devuelve el PNG.
  - En `Tienda.desinstalar`, calcular `let png = IconoApp.png(ruta: app.ruta)` **antes** de llamar a `motor.ejecutar` y pasarlo a `guardar(..., icono: png)`.
- [ ] **Paso 5: correr `./probar.sh` y `./build.sh --local`.** Esperado: "134 de 134 pruebas pasaron" y compila.
- [ ] **Paso 6: commit** "Cada registro guarda el ícono de la app eliminada".

### Tarea 4: el sistema visual (`Diseno`)

**Archivos:**
- Crear: `Fuentes/Interfaz/Diseno.swift`. `Tema.swift` sigue hasta la tarea 9 para que todo compile.

**Interfaces que produce:**
```swift
enum Diseno {
    // Colores: tinta, gris, gris2, linea, suave, hover, elegido, lateral, ventana, rojo, verde, ambar, acento
    static func tono(_ c: Categoria) -> Color      // tonos de la sección 6.1
    static let tonoRevisar: Color                  // = ambar
    static let tonoCompartido: Color               // = gris2
    static func letra(_ tamano: CGFloat, _ peso: Font.Weight = .regular) -> Font
    static let anchoLateral: CGFloat = 264, altoBarra: CGFloat = 46, altoBarraInferior: CGFloat = 62
}
enum Glifo { case chev, chevDer, lupa, mas, reloj, candado, carpeta, documento, rayo, rayoTachado, dock, llave,
             papelera, cerrarApp, recargar, globo, visto, equis, alerta, appNeutra }
struct Icono: View { var glifo: Glifo; var tamano: CGFloat = 16; var trazo: CGFloat = 1.6 }
struct Logotipo: View { var tamano: CGFloat = 32 }
struct BotonComun: ButtonStyle { var grande = false }
struct BotonPrincipal: ButtonStyle { var grande = false }
struct BotonEliminar: ButtonStyle { var grande = false }
struct Enlace: ButtonStyle {}
struct Casilla: ToggleStyle {}
struct Radio: View { var elegido: Bool }
struct Caja: ViewModifier {}                      // filo 1 pt color linea, esquinas 10
struct IconoNeutro: View { var lado: CGFloat }    // fondo #EDEDF0 y Glifo.appNeutra en gris2
```

- [ ] **Paso 1: implementar `Diseno.swift`.**
  - Colores y medidas: sección 6.1 del diseño y el CSS de la maqueta (`:root`, `.btn`, `.casilla`, `.radio`, `.caja`).
  - `Glifo` e `Icono` siguen el patrón del `Glifo` de Seer (`~/Code/grabadora-pantalla/Fuentes/App/Diseno.swift`): trazos en una caja de 16. Los trazos salen de los SVG de la maqueta (constante `IC` y los `<svg class="ic">` del HTML).
  - `Logotipo` replica el de Seer con `Marca.nombre`.
  - Botones: alto 28 (32 si `grande`), esquinas de 7, letra de 12,5 (13 si `grande`) en medium (semibold en el principal y el de eliminar), opacidad 0,88 al presionar. Desactivados: fondo `linea` y texto `gris2`.
- [ ] **Paso 2: correr `./build.sh --local`.** Esperado: compila. Por ahora no se usa en ninguna vista.
- [ ] **Paso 3: commit** "Sistema visual de Scour al estilo de Seer".

### Tarea 5: ventana, barra lateral e inicio

**Archivos:**
- Modificar: `Fuentes/Interfaz/Principal.swift` (`ScourApp`), `Fuentes/Interfaz/Vistas.swift` (`VistaPrincipal`, `BarraLateral`, `FilaApp`, `AvisoAcceso`, `VistaInicio`; se borran `MiraFijada` y `BotonLateral`), `Fuentes/Interfaz/Tienda.swift`

**Interfaces que produce:**
```swift
struct BarraSuperior<Acciones: View>: View { let titulo: String; var dato: String? = nil; @ViewBuilder var acciones: Acciones }
struct BarraInferior<Contenido: View>: View { @ViewBuilder var contenido: Contenido }
// Tienda
func elegir(ruta: String)        // lo que hoy hace elegirOtra después del panel; también lo usa soltar
var cantidadApps: Int { apps.count }
```

- [ ] **Paso 1: `ScourApp`.**
  - Apariencia clara.
  - `.frame(minWidth: 940, minHeight: 620)` y `.defaultSize(width: 1160, height: 768)`.
  - Barra de título integrada (sección 6.2), con el semáforo sobre la barra lateral.
  - En `onAppear`, llamar a `Traspaso.traspasarAnteriores()` antes de `tienda.cargarHistorial()`.
- [ ] **Paso 2: `Tienda.elegir(ruta:)`.**
  - Sale de `elegirOtra()`: `IdentidadApp.leer`, omitir si es la propia y `seleccionar`. `elegirOtra` pasa a usarla.
  - `VistaPrincipal` acepta soltar archivos con `.dropDestination(for: URL.self)`: solo toma el primer URL con extensión `app` y llama a `elegir(ruta:)`. Lo demás se ignora.
- [ ] **Paso 3: rehacer la barra lateral y el inicio** igual a `#inicio`: logotipo, orden "Nombre"/"Tamaño", buscador, filas con `IconoApp` de 32 pt, pie con "Elegir otra app…" e "Historial" con su cantidad. Inicio: barra superior "Todas las apps" con "\(cantidadApps) instaladas", tarjeta de aviso si falta acceso, título, bajada, cuatro pasos y nota. Textos exactos de la maqueta.
- [ ] **Paso 4: mirar el resultado.** Correr `./build.sh --local && .build/Scour.app/Contents/MacOS/Scour --foto .build/foto Slack`. Comparar `.build/foto/1-inicio.png` con `diseno/maquetas/capturas/inicio.png`. Esperado: misma estructura, letras y grises. Las diferencias de datos (apps reales) son esperables.
- [ ] **Paso 5: commit** "Ventana, barra lateral e inicio de Scour".

### Tarea 6: análisis, búsqueda, app de Apple y confirmación

**Archivos:**
- Modificar: `Fuentes/Interfaz/VistaFicha.swift` (pasa a `CabeceraApp` y `AnalisisApp`; se borran `Visor`, `OjoRojo` y `Esquinas`)
- Modificar: `Fuentes/Interfaz/VistaRastros.swift`
- Modificar: `Fuentes/Interfaz/Vistas.swift` (`Huella` y `LeyendaHuella`)

**Interfaces que produce:**
```swift
struct CabeceraApp: View { let app: IdentidadApp; var peso: String? = nil; var bajoPeso: String? = nil }
struct Huella: View { let partes: [(Categoria, Int64)]; var total: Int64? = nil }   // 10 pt, esquinas 5, tramos con 2 pt entre sí
```

- [ ] **Paso 1: cabecera y análisis** igual a `#analisis`.
  - Veredicto: punto verde si es confiable, punto ámbar si pide atención, triángulo ámbar con el texto en semibold si es alerta.
  - Botón para plegar a la derecha de la línea divisoria, "Ocultar análisis" / "Ver análisis completo", guardado en `@AppStorage("visorPlegado")`.
- [ ] **Paso 2: barra de colores, secciones y filas** igual a la maqueta.
  - Filas con `Casilla`, ícono real si es `.app`, glifo si no, ruta con `.lineLimit(1).truncationMode(.middle)`, motivo de 2 líneas como máximo, candado, lupa al pasar el puntero, peso.
  - "Para revisar" y "Compartido" con su tono y su nota. "Compartido" parte plegada.
  - Barra inferior con lo marcado, la nota de la contraseña y `BotonEliminar(grande: true)` "Eliminar…" como acción por defecto.
- [ ] **Paso 3: estados sin maqueta** (sección 6.4 del diseño): buscando, app de Apple y aviso de acceso arriba del análisis.
- [ ] **Paso 4: `HojaConfirmacion`** igual a `#confirmar`: 468 de ancho, `Radio`, notas con glifo, "Cancelar" (Esc) y "Eliminar" en rojo.
- [ ] **Paso 5: mirar el resultado.** `--foto` y comparar `2-rastros.png` y `7-confirmacion.png` con `analisis.png` y `confirmar.png`.
- [ ] **Paso 6: commit** "Análisis, rastros y confirmación de Scour".

### Tarea 7: eliminando, resultado e historial

**Archivos:**
- Modificar: `Fuentes/Interfaz/VistaProceso.swift`, `Fuentes/Interfaz/Tienda.swift`
- Modificar: `Fuentes/Nucleo/Bitacora.swift`, `Fuentes/Nucleo/Utilidades.swift` (`Formato`)
- Probar: `Pruebas/main.swift`, en la sección "Marca"

**Interfaces que produce:**
```swift
// Informe (núcleo)
var faltoContrasena: Bool   // alguna acción fallida de tipo "aviso" con objetivo "Contraseña de administrador" o "Permisos de administrador"
// Bitacora (núcleo)
static func tituloHistorial(_ cantidad: Int) -> String       // "1 app eliminada" / "11 apps eliminadas"
// Formato (núcleo)
static func fechaRelativa(_ d: Date, ahora: Date = Date()) -> String   // "Hoy, 18:42" / "Ayer, 21:10" / "5 dic, 11:32" / "5 dic 2025, 11:32"
// Tienda
func reintentarConContrasena()
```

- [ ] **Paso 1: escribir las pruebas.**
  - `"falta de contraseña: cancelada o rechazada"`: con la acción `Accion(tipo: "aviso", objetivo: "Contraseña de administrador", detalle: "…", ok: false)` es true. Con `objetivo: "Permisos de administrador"` es true. Con solo una acción `papelera` fallida es false.
  - `"título del historial en singular y plural"` (punto a vigilar 3): 0 da "0 apps eliminadas", 1 da "1 app eliminada" y 11 da "11 apps eliminadas".
  - `"fecha relativa: hoy, ayer y otro día"` (punto a vigilar 3): con `ahora` fijo el 8 dic 2026 a las 20:00 en la zona local:
    - el 8 dic a las 18:42 da "Hoy, 18:42";
    - el 7 dic a las 21:10 da "Ayer, 21:10";
    - el 5 dic a las 11:32 da "5 dic, 11:32";
    - el 5 dic 2025 a las 11:32 da "5 dic 2025, 11:32".
- [ ] **Paso 2: correr `./probar.sh`.** Esperado: no compila.
- [ ] **Paso 3: implementar las tres funciones del núcleo.** Locale `es_CL` y sin punto en el mes abreviado, como `Formato.dia`.
- [ ] **Paso 4: correr `./probar.sh`.** Esperado: "137 de 137 pruebas pasaron".
- [ ] **Paso 5: rehacer `VistaProgreso`** igual a `#eliminando`. Número grande con " %" en gris claro, barra de colores contra el total, lista que se desplaza sola y punto que late en la acción en curso (quieto con "Reducir movimiento"). El número y la barra salen de lo ya quitado.
- [ ] **Paso 6: rehacer `VistaResultado`.**
  - Limpia, igual a `#listo`.
  - Incompleta, igual a `#incompleta`: sello ámbar, título "Quedaron N cosas de <app>." (N = fallidas + restantes sin intentar) y bajada según `faltoContrasena`.
  - Tarjeta invertida con las fallas. "Intentar de nuevo con contraseña" aparece solo si `faltoContrasena`.
  - "Lo que sigue en el disco" y "Todo lo que se hizo".
  - Barra superior: el nombre de la app con "Eliminada \(Formato.fechaRelativa(...).lowercased())", o "Eliminada en parte, …" si quedó incompleta.
- [ ] **Paso 7: `reintentarConContrasena()`.**
  - Guarda las rutas de `informe.fallidas` y `informe.restantes` y llama a `volverABuscar()`.
  - Cuando la búsqueda termina (la publicación final), si hay rutas guardadas: marca solo los rastros con esas rutas, abre `pidiendoConfirmacion` si marcó al menos uno y vacía lo guardado.
  - Si no encontró ninguno, deja la lista sin abrir la hoja (punto a vigilar 4).
- [ ] **Paso 8: rehacer `VistaHistorial`** igual a `#historial`.
  - Título `Bitacora.tituloHistorial`. Bajada: "\(Formato.bytes(total)) quitados desde el \(Formato.dia(masAntiguo)). Cada registro también queda guardado como archivo de texto.".
  - Ícono: `Bitacora.porDefecto.rutaIcono(de:)` cargado como `NSImage`, o `IconoNeutro`.
  - Fila abierta como en la maqueta. Vacío: "Todavía no hay eliminaciones." y el texto de hoy.
- [ ] **Paso 9: mirar el resultado.** `--foto` y comparar `3-progreso`, `4-resultado`, `5-incompleta` y `6-historial` con sus capturas. Revisar a mano que reintentar sin nada pendiente no abre la hoja vacía (se fuerza en `Foto` con un informe cuyas rutas no existen).
- [ ] **Paso 10: commit** "Eliminando, resultado e historial de Scour".

### Tarea 8: ícono Barrido

**Archivos:**
- Modificar: `icono.swift`, `icono.sh`
- Regenerar: `AppIcon.icns`, `docs/icono.png` (512 px) y `docs/favicon.png` (64 px)

- [ ] **Paso 1: reescribir `icono.swift`** con el dibujo de la sección 6.1 del diseño: squircle, degradé, filo, tres pasadas, punto rojo, centrado por contorno y ×1,12. Es la misma geometría que `barrido()` y `centrar()` en la maqueta.
- [ ] **Paso 2: `icono.sh`** además copia el PNG de 1024 a `docs/icono.png` (con `sips -z 512 512`) y a `docs/favicon.png` (`sips -z 64 64`).
- [ ] **Paso 3: correr `rm -f AppIcon.icns && ./icono.sh`.** Esperado: "Ícono listo: AppIcon.icns". Abrir `.build/icono-1024.png` y compararlo con la idea 2 de `diseno/maquetas/capturas/icono.png`: tres pasadas paralelas escalonadas, punto rojo adelante arriba a la derecha y nada cortado.
- [ ] **Paso 4: commit** "Ícono Barrido para la app y la página".

### Tarea 9: limpiar el tema viejo y revisar todas las pantallas

**Archivos:**
- Borrar: `Fuentes/Interfaz/Tema.swift`. Antes, mover a `Diseno.swift` lo que se siga usando (`NSColor(hex:)`, `Color(hex:)`).
- Modificar: `Fuentes/Interfaz/Principal.swift` (`Foto`)

- [ ] **Paso 1: borrar `Tema.swift`** y compilar con `./build.sh --local`. Corregir cada referencia que quede.
- [ ] **Paso 2: buscar restos.** Correr `grep -rn "Tema\.\|Biselado\|Mira\|Reticula\|Rotulo\|LetraDeBoton\|BotonLleno\|BotonContorno\|BotonTexto\|BotonLateral\|CasillaRoja\|OjoRojo\|Esquinas\|Visor\|darkAqua\|OBJETIVO\|objetivo fijado\|Hasta la vista\|Misión" Fuentes`. Esperado: solo `objetivo:` como nombre de campo de `Accion`.
- [ ] **Paso 3: `Foto`.**
  - Quitar el bucle `for oscuro in [true]` y el parámetro `oscuro`: todas las fotos en claro (`.aqua`), con los mismos nombres de archivo.
  - Agregar las fotos `0-buscando.png`, `8-apple.png` (con `Safari`) y `9-historial-con-icono.png` (un informe de muestra con un PNG de ícono en una carpeta temporal).
  - Agregar `10-nombre-largo.png`: análisis de una identidad falsa llamada "Asistente de Sincronización de Proyectos Educativos Avanzados Pro", con una ruta de rastro de más de 120 caracteres (punto a vigilar 5).
- [ ] **Paso 4: revisión visual completa.**
  - Correr `--foto` con `FOTO_ALTO=1500` y sin él.
  - Comparar cada foto con su captura, pantalla por pantalla, con ojo crítico: ¿se entiende?, ¿calza con Seer?, ¿sobra o falta algo?
  - Corregir las diferencias o anotarlas como esperadas en el mensaje del commit.
- [ ] **Paso 5: correr `./probar.sh`.** Esperado: "137 de 137 pruebas pasaron".
- [ ] **Paso 6: commit** "Fuera el visor de máquina: Scour completo al estilo de Seer".

### Tarea 10: README, REVISION y página

**Archivos:**
- Modificar: `README.md`, `REVISION.md`, `docs/index.html`

- [ ] **Paso 1: README.**
  - Título "Scour", una línea "Antes se llamaba The Eliminator." y sin el guiño a Terminator.
  - Página: `https://lastrarteroth.github.io/scour/`.
  - Pasos con los textos nuevos, ruta de registros `~/Library/Application Support/Scour/Registros/` (con el `.png` del ícono) y permiso "activar Scour".
  - Se conserva "Hecho con Claude" y los avisos.
- [ ] **Paso 2: REVISION.md.**
  - Las menciones a la app pasan a Scour, con una nota al inicio sobre el cambio de nombre del 2026-12-08.
  - Se agrega una sección con la revisión del prefijo interno (tarea 1, paso 7): qué se revisó y qué se encontró.
- [ ] **Paso 3: `docs/index.html` al estilo de Seer.**
  - Fondo blanco, `font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", system-ui, sans-serif` y sin Google Fonts.
  - Logotipo "Scour." con punto rojo, `icono.png` nuevo y colores de 6.1.
  - Panel de análisis rehecho como la cabecera y el análisis de la maqueta, con Fantasma de Acme Audio AB.
  - Se mantienen las secciones de contenido (qué hace, cómo se hizo, "hecho con Claude, revisado, aprobado", límites, créditos y Unlicense), con el texto actualizado al nombre nuevo.
  - Sin mención a la suite.
  - `<title>`: "Scour: desinstalador para macOS".
- [ ] **Paso 4: revisar la página.**
  - Captura sin interfaz de Chrome (`--headless=new --screenshot`) de `docs/index.html` a 1440 de ancho, revisada con ojo crítico.
  - Correr `git grep -n -i eliminator`. Esperado: solo los lugares de la verificación 4 del diseño.
- [ ] **Paso 5: commit** "README, revisión y página con el nombre y el estilo de Scour".

### Tarea 11: instalar y traspaso real (con quien pidió la app, un paso por mensaje)

- [ ] **Paso 1: correr `./probar.sh`.** Esperado: todo pasa. **No correr `Scour --registros` antes de contar, porque hace el traspaso real.** Revisar el estado de la carpeta vieja: `ls -a /Users/Shared | grep -i elimin` debe salir vacío (el 2026-12-08 estaba vacío) y `ls ~/Library/Application\ Support/The\ Eliminator/Registros | wc -l` debe dar 22 (11 registros).
- [ ] **Paso 2: correr `./build.sh`.** Esperado: "Instalada en /Applications/Scour.app", y `/Applications/The Eliminator.app` ya no existe.
- [ ] **Paso 3: pedir a la persona que abra Scour y active "Acceso total al disco"** para Scour (y que quite la entrada vieja si quiere). Un solo paso por mensaje.
- [ ] **Paso 4: comprobar el traspaso.** `ls ~/Library/Application\ Support/Scour/Registros | wc -l` debe dar 22. `The Eliminator/Registros` ya no existe; en `The Eliminator/` puede quedar solo `.DS_Store`, y eso está bien (el traspaso no borra nada a propósito). El Historial de la app debe mostrar "11 apps eliminadas" con ícono neutro.
- [ ] **Paso 5: prueba en vivo.** Crear una app falsa "Fantasmilla Zzyx" en `~/Applications`, con un rastro en `~/Library/Application Support` y otro en `/Library/Application Support`. Ese último se crea con `osascript -e 'do shell script "…" with administrator privileges'`, y la persona escribe su contraseña. Después la persona la elimina en modo Papelera. Esperado: resultado limpio y la fila en el Historial con su ícono. Si hay algo que arreglar, se arregla con su prueba y se repite.

### Tarea 12: unir, renombrar y publicar

- [ ] **Paso 1: unir.** `git switch main && git pull --ff-only && git merge --ff-only scour`. Si no se puede por avance rápido, parar y avisar.
- [ ] **Paso 2: renombrar en GitHub.** `gh repo rename scour --repo LastrarterotH/the-eliminator --yes`, luego `git remote set-url origin https://github.com/LastrarterotH/scour.git` y `git push origin main`. Esperado: el push sale bien y `gh repo view LastrarterotH/scour` responde.
- [ ] **Paso 3: comprobar la página.** Esperar a que GitHub Pages publique (`gh api repos/LastrarterotH/scour/pages/builds/latest --jq .status` debe dar "built"). `curl -sI https://lastrarteroth.github.io/scour/` debe dar 200.
- [ ] **Paso 4: borrar la rama `scour`** (`git branch -d scour`) y mover la carpeta: `mv ~/Code/the-eliminator ~/Code/scour`.
- [ ] **Paso 5: actualizar las notas de Claude sobre el proyecto** (fuera del repositorio): carpeta, repositorio, página, app instalada, cantidad de pruebas y que el modo oscuro quedó para después.
