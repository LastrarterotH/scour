# The Eliminator

Desinstalador para macOS. El nombre es un guiño a "The Terminator".
Eliges una app, ves quién la hizo y qué es, ves todo lo que dejó en el Mac y la quitas completa.
Al terminar hace una segunda búsqueda para confirmar que no quedó nada y guarda un registro de cada acción.

**Página del proyecto:** https://lastrarteroth.github.io/the-eliminator/

**Hecho con Claude.** El diseño, el código y las pruebas los hizo Claude (Anthropic) en Claude Code, a partir de pedidos en lenguaje corriente. No es un producto de Anthropic ni cuenta con su respaldo.

**Borra archivos de verdad.** Se entrega tal cual, sin garantía. Empieza con una app chica y en modo Papelera.

## Usarla

1. Abre **The Eliminator** (queda en `/Applications`).
2. Elige la app en la lista de la izquierda. Si no aparece, usa "Elegir otra app…".
3. Lee el análisis del objetivo (panel rojo): quién la hizo, de dónde viene, qué es y qué hace en tu Mac.
4. Revisa lo que encontró. Lo que es de la app sin duda viene marcado; lo dudoso y lo compartido con otras apps del mismo fabricante viene sin marcar.
5. "Eliminar…" y elige: mover a la Papelera (recuperable) o borrar definitivamente.
6. Mira el resultado. Si quedó algo, la pantalla dice qué y por qué.

### Permiso necesario

macOS esconde parte de los datos de otras apps. Para que The Eliminator vea y quite todo:
**Ajustes del Sistema > Privacidad y seguridad > Acceso total al disco > activar The Eliminator.**

La app está firmada de forma local (ad hoc), así que cada vez que se recompila hay que volver a activar ese permiso.

### Contraseña de administrador

Lo que vive en zonas del sistema (`/Library/LaunchDaemons`, ayudantes con privilegios, apps instaladas con paquete) necesita contraseña.
The Eliminator junta todo eso y la pide una sola vez, con el cuadro normal de macOS.

## Dónde queda el registro

`~/Library/Application Support/The Eliminator/Registros/`: por cada desinstalación un `.json` (lo lee el Historial de la app) y un `.txt` para leerlo a simple vista.

## El análisis de cada app

Al elegir una app, The Eliminator la analiza sin abrirla y sin modificar nada:

- **Quién la hizo:** el nombre legal y el país salen del certificado con que se firmó (Apple comprobó esa identidad). Si la app no tiene firma de un desarrollador, muestra lo que la app declara y avisa que nadie lo comprobó.
- **Origen y confianza:** Apple, Mac App Store, fuera del App Store con o sin revisión de Apple (notarización), firmada solo en este Mac, o sin firma.
- **Qué es:** categoría, con qué está hecha (Electron, Chromium integrado, Java…), qué archivos abre, a qué enlaces responde, procesador, versión.
- **Qué hace en tu Mac:** si está abierta, servicios de arranque, ayudantes con privilegios, permisos que puede pedir y permisos que ya tiene (esto último necesita Acceso total al disco).
- **Historia:** cuándo se instaló, último uso, veces abierta y con qué navegador se descargó.

"Buscar en la web" abre una búsqueda con el nombre de la app y de su creador. Es lo único que sale del Mac, y solo si haces clic.
La frase de resumen y el veredicto quedan guardados en el registro de cada eliminación ("Qué era").

## El aspecto

La ventana es siempre oscura: acero, rojo de visor, rótulos en letra de consola, placas con esquinas cortadas,
una mira que se cierra sobre la app elegida y una retícula en la pantalla de inicio. Todo vive en `Fuentes/Interfaz/Tema.swift`.

Es un homenaje al género, no una copia: no usa el esqueleto ni la cara del personaje, ni el logo o la tipografía
de la película, ni nombres propios de su universo.

## Qué busca

- La app y su carpeta en Aplicaciones, más los accesos directos que apuntan a ella.
- `~/Library` y `/Library`: Application Support, Containers, Group Containers, Preferences, Caches, Logs, HTTPStorages, WebKit, Saved Application State, informes de fallos y más.
- Arranque automático: LaunchAgents, LaunchDaemons y ayudantes con privilegios (también por contenido: un servicio que arranca algo de la app).
- Recibos de instalación, cachés temporales por usuario, comandos enlazados en `/usr/local/bin`.
- El ícono en el Dock y las llaves que la app guardó en el llavero.
- Configuración oculta en la carpeta personal (`~/.config`, `~/.algo`): siempre sin marcar.

## Cómo decide de quién es cada cosa

- **Propio (marcado):** lleva el identificador de la app, se llama exactamente igual, o es un servicio que arranca algo de la app.
- **Para revisar (sin marcar):** el nombre solo empieza igual, o es configuración personal.
- **Compartido (sin marcar, plegado):** es del fabricante (por ejemplo la carpeta `Adobe`), o dos versiones instaladas usan el mismo identificador (Photoshop 2026 y 2027).
- Nunca propone nada de Apple ni nada que pertenezca a otra app instalada.

## Seguridad

Un desinstalador se equivoca borrando de más, y además corre una parte como administrador. Estas son sus defensas:

- **La guardia** (`Fuentes/Nucleo/Guardia.swift`) rechaza carpetas base del sistema y del usuario, documentos, zonas del sistema operativo,
  rutas con `..`, cualquier nombre que lleve `com.apple` y las carpetas de datos de macOS. Se aplica al buscar, otra vez justo antes de borrar,
  y una tercera vez dentro del proceso que corre como administrador.
- **Lo que la app declara no se cree sin más.** Los ayudantes que una app dice tener solo cuentan si son de su mismo fabricante.
  Los servicios del sistema (`LaunchDaemons`, `PrivilegedHelperTools`) solo se marcan si su firma es del mismo desarrollador que la app.
  Una carpeta que contiene otra app instalada nunca se propone ni se borra.
- **El administrador no trabaja con rutas de texto** (`Fuentes/Nucleo/Privilegiado.swift`). Abre cada carpeta pieza por pieza sin seguir enlaces
  y borra o mueve siempre relativo a una carpeta ya abierta, así nadie puede cambiarle una ruta por otra entre la revisión y el borrado.
  No entra a la Papelera (macOS no se lo permite): deja lo que mueve en una carpeta de entrega que el usuario creó,
  le entrega la propiedad ahí, y la app lo pasa a la Papelera sin privilegios. No cambia el dueño de archivos con enlaces duros.
- **Antes de cerrar un proceso** de otro usuario vuelve a comprobar que su programa siga siendo de la app.

Límites que conviene conocer:

- El trabajo de administrador lo hace el propio programa de la app, llamado con `--privilegiado`. El administrador no lo ejecuta
  desde `/Applications`: lo copia a una carpeta que solo él puede tocar y comprueba que sea exactamente el código que hizo el pedido.
  Aun así, quien pueda modificar la app instalada antes de que la abras puede hacer que ese pedido de contraseña ejecute otra cosa.
  Es el mismo riesgo de cualquier app que pide tu contraseña.
- Reconocer de quién es un archivo por su nombre nunca es exacto. Por eso lo dudoso queda sin marcar y todo se muestra antes de borrar: revisa la lista.
- No está notarizada por Apple: la compilas tú.

### Revisión

Antes de publicarse, otra instancia de Claude revisó el código por su cuenta buscando cómo hacerlo borrar lo que no debe.
El detalle de lo que encontró y lo que se corrigió está en [REVISION.md](REVISION.md).

## Desde la terminal

```
"/Applications/The Eliminator.app/Contents/MacOS/The Eliminator" --listar
"/Applications/The Eliminator.app/Contents/MacOS/The Eliminator" --analizar Spotify     # quién la hizo y qué es; solo lee
"/Applications/The Eliminator.app/Contents/MacOS/The Eliminator" --escanear Spotify     # qué dejó; solo lee
"/Applications/The Eliminator.app/Contents/MacOS/The Eliminator" --registros
```

## Desarrollo

```
./probar.sh        # 125 pruebas del núcleo (trabajan sobre carpetas falsas, no tocan el Mac)
./build.sh         # compila e instala en /Applications
./build.sh --local # compila en .build/ sin instalar
./icono.sh         # regenera AppIcon.icns
```

Para revisar el diseño sin capturar la pantalla: `"…/The Eliminator" --foto carpeta Spotify` dibuja las pantallas como PNG.

- `Fuentes/Nucleo`: lógica sin interfaz (guardia, identidad, análisis, patrones, escáner, motor, bitácora). El nombre de la app vive en `Marca` (`Modelos.swift`).
- `icono.swift`: dibuja el ícono (el ojo rojo de una máquina en una cuenca de acero).
- `Fuentes/Interfaz`: ventana en SwiftUI.
- Swift 6.3 con Command Line Tools, sin Xcode. `build.sh` elige un SDK compatible con el compilador.

## Licencia

Dominio público ([Unlicense](LICENSE)): haz con el código lo que quieras, sin pedir permiso ni nombrar a nadie.

## Lo que no hace (todavía)

- Buscar restos de apps que ya se desinstalaron antes (huérfanos).
- Desinstalar herramientas de terminal instaladas con Homebrew.
- Desinstalar apps de Apple.
