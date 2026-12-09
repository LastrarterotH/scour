# Revisión de seguridad

> **Nota del 8 de diciembre de 2026:** la app cambió de nombre. Antes se llamaba The Eliminator y ahora se llama Scour.
> Las pasadas de abajo se hicieron cuando aún tenía el nombre viejo; en el texto se la nombra como Scour para que se lea de corrido.
> La última sección, "Revisión del cambio de nombre interno", cuenta qué se revisó al cambiar el nombre en el código.

Este documento cuenta qué se revisó antes de publicar Scour, qué se encontró y qué se hizo con cada cosa.
Está escrito para que se pueda comprobar, no para tranquilizar.

## Quién revisó y cómo

- **Quién:** otra instancia de Claude (modelo Opus), distinta de la que escribió el código. No es una auditoría hecha por personas
  ni por una empresa de seguridad, y no certifica nada.
- **Cuándo:** 5 de diciembre de 2026, en cuatro pasadas. Después de cada pasada se corrigió y se volvió a revisar.
- **Encargo:** buscar cómo hacer que el programa borre, mueva o cambie de dueño algo que no es de la app elegida, cómo inyectar
  órdenes en lo que corre como administrador, y qué no debería publicarse.
- **Reglas:** solo lectura. No podía modificar el proyecto, ni ejecutar nada como administrador, ni desinstalar nada.
- **Método:** lectura del código siguiendo cada flujo completo, pruebas propias sobre árboles de carpetas falsos con apps hechas
  para engañar, y búsquedas de solo lectura sobre las apps instaladas en el Mac donde se desarrolló.

Cada corrección se hizo escribiendo primero una prueba que reproduce el problema. El juego de pruebas pasó de 90 a 123 durante la revisión, y a 125 con lo que apareció después.
En el código del administrador, además, se rompió a propósito cada protección para confirmar que alguna prueba lo detecta.

## Qué se encontró en la primera pasada

| # | Hallazgo | Gravedad | Estado |
|---|----------|----------|--------|
| 1 | Al mandar cosas del sistema a la Papelera, el administrador cambiaba el dueño de una carpeta entera (`chown -R`) que otro programa podía preparar de antemano con enlaces duros a archivos del sistema. Era una vía para ganar permisos de administrador. | Alta | Corregido |
| 2 | Una carpeta de Aplicaciones con el mismo nombre que la app se marcaba sola aunque guardara otras apps instaladas (pasa con Setapp y JetBrains Toolbox). | Alta | Corregido |
| 3 | Una app con un archivo de descripción (`Info.plist`) hecho para engañar lograba que se marcaran datos de Apple y de otros fabricantes. | Alta | Corregido en lo comprobable; ver "Límites" |
| 4 | El administrador actuaba sobre rutas revisadas mucho antes: entre la revisión y el borrado, otro programa podía cambiar una carpeta por un enlace y desviar el borrado. | Media | Corregido |
| 5 | Coincidencias demasiado amplias: lo de "Chrome for Testing" se marcaba como de Chrome, y los informes de fallos de otros programas con nombre parecido. | Baja | Corregido |
| 6 | Los procesos de otros usuarios se cerraban después del pedido de contraseña sin volver a comprobar que siguieran siendo de la app. | Baja | Corregido |
| 7 | Una llave del llavero sin cuenta podía hacer que se borrara otra llave con el mismo nombre de servicio. | Baja | Corregido |
| 8 | No había `.gitignore`: la carpeta de compilación, con un escaneo real del Mac, se habría subido. | Media | Corregido |

## Cómo se corrigió

**1, 4 y 6. El trabajo de administrador se rehízo** (`Fuentes/Nucleo/Privilegiado.swift`). Ya no es un guion de shell que opera
sobre rutas escritas como texto:

- Abre cada carpeta pieza por pieza desde la raíz y rechaza cualquier enlace en el camino.
- Borra, mueve y cambia de dueño siempre relativo a una carpeta ya abierta, así no se le puede cambiar una ruta por otra a medio camino.
- Ya no crea carpetas ni cambia el dueño de árboles enteros como administrador. La carpeta de la Papelera la crea el usuario;
  el administrador solo mueve hacia ella, comprueba que sea del usuario y entrega la propiedad archivo por archivo,
  saltando los que tienen enlaces duros.
- Vuelve a pasar cada ruta por la guardia justo antes de actuar.
- Antes de cerrar un proceso comprueba que su programa siga dentro de la app.

**2. Carpetas con otras apps.** No se proponen y el motor se niega a quitarlas. Si todas las apps que guarda son del mismo
desarrollador comprobado (por ejemplo, el desinstalador propio de la app), la carpeta se muestra sin marcar.

**3. Apps hechas para engañar.**

- Cualquier nombre que lleve `com.apple` no se propone ni se borra, y la guardia protege además las carpetas de datos de macOS
  que no llevan ese prefijo (contactos, copias del iPhone, iCloud).
- Los ayudantes que una app declara solo cuentan si son de su mismo fabricante y si la app viene de un desarrollador identificado.
  Los que viven dentro de la app tienen que estar firmados por ese mismo desarrollador.
- El identificador del desarrollador (equipo) solo se cree si el certificado lo emitió Apple para ese equipo y la firma coincide
  con el programa. Una firma hecha en casa puede escribir cualquier equipo; ya no sirve.
- Los servicios del sistema (`LaunchDaemons`, `PrivilegedHelperTools`) solo se marcan si el programa que lanzan está firmado
  por el mismo desarrollador que la app.
- Un nombre que lleva dentro el identificador de otra app instalada de otro desarrollador no se marca.
- Identificadores y nombres con forma de grupo (`group.…`) o de código de equipo no se aceptan para reclamar carpetas.
- De una app sin desarrollador identificado solo se cree el nombre que se ve, el del archivo.
- Un nombre igual o parecido al fabricante de otra app instalada no se marca.

**5.** Tras el identificador solo se aceptan extensiones y roles conocidos; si sigue con otro nombre, queda sin marcar.
Los informes de fallos se reconocen por el nombre exacto seguido de la fecha.

**7.** Si una llave no tiene cuenta y hay otras con el mismo servicio, no se borra.

## Qué encontraron las pasadas siguientes

La revisión de las correcciones encontró problemas en las propias correcciones, que también se arreglaron:

- **El administrador pasó a ejecutar el programa de la app, que vive en una carpeta que el usuario puede modificar.**
  Ahora el administrador no lo ejecuta desde ahí: lo copia a una carpeta que solo él puede tocar, comprueba que la copia tenga
  la misma identidad que el código que hizo el pedido (el dato sale del núcleo de macOS, no del disco) y la ejecuta sin heredar
  variables de entorno. La app se firma además con el modo endurecido de macOS.
- **El equipo desarrollador se podía falsificar** con una firma local. Corregido como se describe arriba.
- **Cosas legítimas que dejaron de marcarse** por las correcciones: el servicio de un VPN cuyo archivo solo puede leer
  el administrador (ahora se reconoce por la firma de su ayudante) y la carpeta de una app que guarda su propio desinstalador
  (ahora se muestra sin marcar). También se acotó la lista de carpetas de macOS protegidas, que era demasiado amplia.

**Resultado de la última pasada:** no queda nada grave abierto. Las tres variantes de app hecha para engañar que seguían
funcionando quedaron resueltas, la comprobación del programa antes de ejecutarlo como administrador también, y no hubo
regresiones. El revisor fabricó dos binarios alterados con la misma identidad que el original: macOS los detuvo antes de que
ejecutaran nada.

## Después de la revisión: la prueba con contraseña real

El paso de administrador se había reescrito y nunca había corrido con permisos de verdad, así que se probó con una app
de prueba que tenía una carpeta y un archivo de preferencias en `/Library`, más un enlace puesto a propósito.

- **Borrado definitivo:** completo. No siguió el enlace.
- **Mandar a la Papelera: falló la primera vez.** macOS no deja que un proceso de administrador entre a la Papelera del usuario,
  ni siquiera si la app tiene "Acceso total al disco". Las pruebas automáticas no lo mostraban porque corren sin privilegios
  y con una Papelera de mentira. La app avisó del fallo y dejó los archivos en su lugar.
- **Corrección:** el administrador ya no entra a la Papelera. Deja cada cosa en una carpeta de entrega que el usuario crea
  en `/Users/Shared` (solo suya), le entrega la propiedad ahí, y después la app, sin privilegios, la pasa a la Papelera.
  Se repitió la prueba y salió completa.

Este último cambio es posterior a la última pasada del revisor: tiene pruebas automáticas y la prueba real, pero no
pasó por la revisión independiente.

## Lo que la revisión encontró sólido

- No hay inyección de órdenes por nombres de archivo, etiquetas de servicios ni contenido de archivos de configuración.
- La guardia rechaza rutas con `.`, `..`, piezas vacías, caracteres de control, carpetas base y zonas del sistema.
- Un enlace se borra como enlace: nunca se sigue hasta su destino.
- La lectura de firmas, de la base de privacidad y de los archivos de descripción no se cae con datos hostiles.
- El código del administrador cierra todos los descriptores en todos los caminos y limita la profundidad.

## Límites que quedan

Lo que sigue abierto, según la última pasada y según lo que no se pudo probar:

- **Solo se protege lo que pertenece a otra app instalada** en `/Applications` o `~/Applications`. Los datos de una app que ya
  se desinstaló, o de una que vive en otro lugar (por ejemplo en Descargas), pueden quedar marcados si la app que se está
  quitando se llama igual que esa carpeta. Es un límite de reconocer por nombre, no un defecto que se pueda corregir del todo.
- **Un programa malicioso que ya esté corriendo puede hacer que el pedido de contraseña se quede colgado** (cambiando el programa
  por una tubería justo antes de la copia). No gana nada con eso: solo estorba.
- **La comprobación del programa antes de ejecutarlo como administrador se apoya en que macOS, en Apple Silicon, no deja correr
  código que no corresponda a su firma.** La app solo se compila para Apple Silicon.
- **Reconocer de quién es un archivo por su nombre no es exacto.** Por eso lo dudoso queda sin marcar y todo se muestra
  antes de borrar. Una app con un nombre elegido a propósito todavía puede hacer que se marque una carpeta que no tiene
  dueño instalado.
- **Por prudencia, algunas cosas legítimas quedan sin marcar** y hay que marcarlas a mano si se quieren quitar:
  preferencias con sufijos poco comunes e informes de fallos de ayudantes con nombre propio.
- **Los archivos con enlaces duros que van a la Papelera siguen siendo del administrador.** Para vaciarla, el Finder pedirá la contraseña.
- **Mandar a la Papelera algo que está en otro disco y necesita administrador no funciona.** Hay que usar el borrado definitivo.
- **Quien pueda modificar la app instalada antes de abrirla** puede hacer que el pedido de contraseña ejecute otra cosa.
  Es el mismo riesgo de cualquier app que pide tu contraseña.
- **El paso con contraseña de administrador solo se probó de verdad con una app de prueba** y con archivos en `/Library`.
  Con esta versión todavía no se eliminó una app real instalada en `/Applications` que necesite contraseña.
- **Si el administrador tiene que quitar algo dentro de una carpeta que macOS protege por privacidad** (Documentos, Escritorio,
  los contenedores de otras apps), macOS puede impedírselo. La app lo avisa y no borra nada.
- **Se probó en un solo Mac** (macOS 26, Apple Silicon).

## Revisión del cambio de nombre interno

Al pasar de The Eliminator a Scour cambiaron los nombres internos que usa el paso de administrador: el prefijo de la carpeta de
entrega en `/Users/Shared`, el molde de la carpeta temporal del administrador y la etiqueta de la cola de trabajo. Todo salió de un solo valor,
`Marca.prefijoInterno`. Como el ayudante que corre como administrador decide con ese prefijo qué carpeta acepta, el cambio se
revisó aparte, el 8 de diciembre de 2026.

- **Quién y cómo:** otra instancia de Claude (modelo Opus), en solo lectura: no modificó código, no hizo commits y no ejecutó nada como
  administrador. Leyó el diff del cambio, los archivos completos del administrador y de la guardia, y todos los usos del prefijo en el
  código y en las pruebas. No corrió las pruebas automáticas: lo que dice de ellas sale de leerlas.
- **Qué comprobó:**
  - El administrador acepta la misma forma de rutas con otro texto. Los destinos nuevos y los viejos son conjuntos distintos: lo viejo
    ya no se acepta, y una prueba lo comprueba.
  - Nada cambió en el resto de la validación: rechazo de `.` y `..`, apertura pieza por pieza sin seguir enlaces, carpeta final del
    usuario y sin escritura de grupo ni de otros, y movimiento sin sobrescribir.
  - El molde de la carpeta temporal conserva carpeta y aleatoriedad. `/private/var/root` solo la puede usar el administrador, así que
    conocer el prefijo no da nada.
  - El prefijo no se puede cambiar desde el entorno ni desde el archivo del pedido: es un valor fijo del código, y el lado del usuario y
    el del administrador ejecutan el mismo programa (lo garantiza la comprobación de identidad antes de ejecutarlo).
  - Ambos lados arman la ruta igual.
  - Carpetas viejas `.the-eliminator-*` de alguna falla anterior no pueden confundir al programa: la nueva carpeta de entrega siempre se
    crea desde cero y las viejas el administrador las rechaza.
  - El cambio en la guardia solo suma rutas protegidas, nunca habilita nada.
- **Qué encontró:** nada grave ni importante. Cuatro observaciones menores:
  - El prefijo es una propiedad calculada (`static var`) y convendría que fuera una constante (`static let`).
  - La carpeta base `/Users/Shared` está escrita aparte en vez de derivarse del prefijo. Si un día cambiara, la creación falla y no abre nada.
  - Informativa y anterior a este cambio: el administrador valida el destino por prefijo de texto más dueño y permisos de la carpeta
    final, no por ser la carpeta exacta de esa ejecución. Es aceptable porque el pedido lo arma la app verificada por su identidad.
  - Las carpetas `.the-eliminator-*` que hubieran quedado de versiones viejas no se limpian ni se reconocen. En el Mac donde se desarrolló no había ninguna.
- **Alcance:** esta revisión cubre solo el cambio de nombre. El mecanismo de la carpeta de entrega, de la sección "Después de la
  revisión", sigue sin haber pasado por una revisión independiente completa.
