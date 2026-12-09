# Scour

Desinstalador para macOS. Antes se llamaba The Eliminator.
Eliges una app, ves quién la hizo y qué es, ves todo lo que dejó en el Mac y la quitas completa.
Al terminar hace una segunda búsqueda para confirmar que no quedó nada y guarda un registro de cada acción.

**Página del proyecto:** https://lastrarteroth.github.io/scour/

**Hecho con Claude.** El diseño, el código y las pruebas los hizo Claude (Anthropic) en Claude Code, a partir de pedidos en lenguaje corriente. No es un producto de Anthropic ni cuenta con su respaldo.

**Borra archivos de verdad.** Se entrega tal cual, sin garantía. Empieza con una app chica y en modo Papelera.

## Instalar y actualizar

```
git clone https://github.com/LastrarterotH/scour.git
cd scour
./build.sh         # compila e instala en /Applications
```

Necesita macOS 14 o posterior con Apple Silicon y las herramientas de línea de comandos de Apple (`xcode-select --install`). Al abrirla, dale "Acceso total al disco" a Scour en Privacidad y seguridad.

**Para enterarte de versiones nuevas:** en GitHub, aprieta "Watch", elige "Custom" y marca "Releases". Te llega un correo con cada versión publicada y lo que cambió.

**Para actualizar:** en la carpeta donde clonaste el código, corre `git pull` y `./build.sh`. Tus registros se conservan. Al reinstalar, macOS le quita a Scour el "Acceso total al disco": vuelve a activarlo. Si la tenías instalada como The Eliminator, sirve lo mismo: la app vieja se quita sola y tus registros pasan a Scour.

## Usarla

1. Abre **Scour** (queda en `/Applications`). La pantalla de inicio dice "Elige una app."
2. Elígela en la lista de la izquierda o arrastra una app a la ventana. Si no aparece, usa "Elegir otra app…".
3. Mira quién la hizo y qué hace: el análisis muestra el creador, de dónde viene, qué es y qué hace en tu Mac.
4. Revisa lo que dejó. Lo que es de la app sin duda viene marcado; lo dudoso y lo compartido con otras apps del mismo fabricante viene sin marcar.
5. "Eliminar…" y elige: "Mover a la Papelera" (recuperable) o "Borrar definitivamente".
6. Mira el resultado. Si quedó algo, la pantalla dice qué y por qué. Cada eliminación queda en el Historial.

### Permiso necesario

macOS esconde parte de los datos de otras apps. Para que Scour vea y quite todo:
**Ajustes del Sistema > Privacidad y seguridad > Acceso total al disco > activar Scour.**

La app está firmada de forma local (ad hoc), así que cada vez que se recompila hay que volver a activar ese permiso.

### Contraseña de administrador

Lo que vive en zonas del sistema (`/Library/LaunchDaemons`, ayudantes con privilegios, apps instaladas con paquete) necesita contraseña.
Scour junta todo eso y la pide una sola vez, con el cuadro normal de macOS.

## Dónde queda el registro

`~/Library/Application Support/Scour/Registros/`: por cada desinstalación un `.json` (lo lee el Historial de la app), un `.txt` para leerlo a simple vista y un `.png` con el ícono que tenía la app.

## El análisis de cada app

Al elegir una app, Scour la analiza sin abrirla y sin modificar nada:

- **Quién la hizo:** el nombre legal y el país salen del certificado con que se firmó (Apple comprobó esa identidad). Si la app no tiene firma de un desarrollador, muestra lo que la app declara y avisa que nadie lo comprobó.
- **Origen y confianza:** Apple, Mac App Store, fuera del App Store con o sin revisión de Apple (notarización), firmada solo en este Mac, o sin firma.
- **Qué es:** categoría, con qué está hecha (Electron, Chromium integrado, Java…), qué archivos abre, a qué enlaces responde, procesador, versión.
- **Qué hace en tu Mac:** si está abierta, servicios de arranque, ayudantes con privilegios, permisos que puede pedir y permisos que ya tiene (esto último necesita Acceso total al disco).
- **Historia:** cuándo se instaló, último uso, veces abierta y con qué navegador se descargó.

"Buscar en la web" abre una búsqueda con el nombre de la app y de su creador. Es lo único que sale del Mac, y solo si haces clic.
La frase de resumen y el veredicto quedan guardados en el registro de cada eliminación ("Qué era").

## El aspecto

La ventana es siempre clara: fondo blanco, tinta casi negra, letra del sistema y un solo acento, el rojo, que solo aparece en el botón Eliminar,
en la × de una acción que falló y en el punto del logotipo. Cada tipo de rastro tiene su propio tono suave.
Todo vive en `Fuentes/Interfaz/Diseno.swift`. El ícono, "Barrido", son tres pasadas de escoba con un punto rojo por delante.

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
El detalle de lo que encontró y lo que se corrigió está en [REVISION.md](REVISION.md), que incluye la revisión del cambio de nombre interno de las carpetas que usa el paso de administrador.

## Desde la terminal

```
"/Applications/Scour.app/Contents/MacOS/Scour" --listar
"/Applications/Scour.app/Contents/MacOS/Scour" --analizar Fantasma     # quién la hizo y qué es; solo lee
"/Applications/Scour.app/Contents/MacOS/Scour" --escanear Fantasma     # qué dejó; solo lee
"/Applications/Scour.app/Contents/MacOS/Scour" --registros
```

## Desarrollo

```
./probar.sh        # 140 pruebas del núcleo (trabajan sobre carpetas falsas, no tocan el Mac)
./build.sh         # compila e instala en /Applications
./build.sh --local # compila en .build/ sin instalar
./icono.sh         # regenera AppIcon.icns y los PNG de la página
```

Para revisar el diseño sin capturar la pantalla: `"…/Scour" --foto carpeta Fantasma` dibuja las pantallas como PNG.

- `Fuentes/Nucleo`: lógica sin interfaz (guardia, identidad, análisis, patrones, escáner, motor, bitácora). El nombre de la app vive en `Marca` (`Modelos.swift`).
- `icono.swift`: dibuja el ícono Barrido.
- `Fuentes/Interfaz`: ventana en SwiftUI.
- Swift 6.3 con Command Line Tools, sin Xcode. `build.sh` elige un SDK compatible con el compilador.

## Licencia

Dominio público ([Unlicense](LICENSE)): haz con el código lo que quieras, sin pedir permiso ni nombrar a nadie.

## Lo que no hace (todavía)

- Buscar restos de apps que ya se desinstalaron antes (huérfanos).
- Desinstalar herramientas de terminal instaladas con Homebrew.
- Desinstalar apps de Apple.
