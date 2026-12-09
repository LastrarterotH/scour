# Scour: nuevo nombre y estilo de Seer (diseño)

Fecha: 2026-12-08. La app se llamaba The Eliminator.

Referencias, en este orden de autoridad:
1. **Maqueta aprobada** por la persona que pidió la app ("Síiiiii. Aprobado."): `diseno/maquetas/scour.html`. Cada estado se abre con su ancla (`#inicio`, `#analisis`, `#confirmar`, `#eliminando`, `#listo`, `#incompleta`, `#historial`, `#icono`). Las capturas están en `diseno/maquetas/capturas/`. Es la referencia de aspecto, medidas y textos. No son parte de la app la barra oscura de abajo a la izquierda, el escritorio gris ni la app inventada del ejemplo (Fantasma). Con la carpeta local `diseno/maquetas/iconos/` (fuera de git, generada en el Mac de quien la pidió) la lista muestra sus apps reales con su ícono; sin ella, cuadritos con letras.
2. **El estilo de Seer** (`~/Code/grabadora-pantalla`): `Fuentes/App/Diseno.swift`, `Fuentes/App/PaletaEditor.swift` y las maquetas `docs/rediseno/maquetas/frame/frame.html` y `docs/editor/maquetas/editor.html`. Solo se leen: Seer no se toca.
3. La app actual: `Fuentes/Interfaz/*.swift` dice qué hace hoy cada pantalla y qué datos muestra.

Si este documento y la maqueta se contradicen en algo visible, manda la maqueta. Si la maqueta no lo muestra, manda este documento.

La carpeta `diseno/` va al repositorio público, salvo `diseno/maquetas/iconos/`. Por eso ni este documento ni el plan nombran a la persona que pidió la app.

## 1. Intención

La persona que pidió la app decidió que sus apps forman **su propia suite de herramientas personales, que compartirá con el mundo**. Seer marca el estilo de toda la suite. El desinstalador es la segunda herramienta: deja el guiño a Terminator (visor oscuro, ojo rojo, retícula, mira, "Análisis del objetivo", "Hasta la vista") y pasa a llamarse **Scour**.

Decidido con ella el 2026-12-08:
- **Estilo común = el de Seer:** blanco, negro y grises, líneas finas, letra del sistema (SF Pro), jerarquía hecha con tamaño y espacio, sin biseles.
- **Familia reconocible:** cada ícono es un cuadrado blanco redondeado con un dibujo negro y un solo detalle rojo. El logotipo es el nombre en negrita con un punto rojo al final ("Seer.", "Scour."). El rojo queda para la acción irreversible de cada app: grabar en Seer, eliminar en Scour.
- **Nombres con hilo tecnomántico:** cada herramienta es un poder u oficio del tecnomante, en inglés y corto. Seer = vidente. Scour = fregar a fondo. Purge quedó descartado porque choca con dos herramientas de Mac del mismo rubro y con el comando `purge` de macOS.
- **Ícono: Barrido** (idea 2 de la maqueta): tres pasadas de cepillo y el punto rojo saliendo despedido por delante.
- **La lista muestra el ícono real de cada app** ("que se muestre el ícono de las aplicaciones").
- **Cambio de nombre completo:** app, carpeta del código, repositorio de GitHub, página, y los registros del Historial pasan a Scour sin perderse.
- **Camino elegido:** maqueta primero (hecha y aprobada), después se rehace la interfaz igual a ella sin tocar la lógica que borra.
- Por ahora el estilo se copia dentro de Scour. Se separa en una pieza común cuando se sume una tercera herramienta.

## 2. Éxito

- Puesta junto a Seer, Scour se ve de la misma familia: misma letra, mismos grises, mismo logotipo con punto rojo, ícono hermano.
- No queda ningún rastro visible de Terminator ni del nombre The Eliminator en la app, el ícono, el README ni la página. La única excepción es una línea que diga que antes se llamaba así.
- Las 22 eliminaciones que ya están en su Mac aparecen en el Historial de Scour.
- Lo que borra y sus protecciones funcionan igual que hoy: pasan las 125 pruebas (con los nombres actualizados) y las nuevas, y una revisión de seguridad del cambio no encuentra nada grave.
- En la prueba en vivo, quien la pidió elimina una app falsa con contraseña y la siente como una app profesional terminada.

## 3. Objetivos, no objetivos y anti-objetivos

**Objetivos**
1. Nombre Scour en todo lo visible: ventana, menús, Info.plist, textos de permisos, CLI, registros nuevos, README, REVISION y página.
2. Interfaz rehecha con el estilo de la maqueta en todas sus pantallas, más los estados que la maqueta no muestra (sección 6.4).
3. Ícono Barrido para la app (iconset completo), la página (`docs/icono.png`) y el favicon.
4. Íconos reales de las apps en la lista, en la ficha y en el Historial. Para el Historial, Scour guarda una copia del ícono al eliminar (sección 6.6).
5. Traspaso de los registros desde la carpeta vieja (sección 6.7).
6. Repositorio, carpeta local y página con el nombre nuevo (sección 6.8).

**No objetivos**
- Modo oscuro. La ventana es siempre clara, como el panel de Seer. La versión oscura se hará junto con la de Seer.
- La pieza de diseño común para toda la suite.
- Cambiar qué encuentra, cómo decide o cómo borra Scour, más allá de lo que pide este diseño: el nombre interno de sus carpetas temporales (6.8), guardar el ícono (6.6), soltar una app sobre la ventana (6.4) y el botón de reintentar (6.4).
- Las ideas que quedaron fuera de alcance antes: huérfanos de apps ya desinstaladas, Homebrew, apps de Apple, borrar permisos de privacidad con `tccutil`, firma con certificado propio.
- Tocar Seer.

**Anti-objetivos** (fracasos aunque funcione)
- Que quede algo del visor de máquina: placas con esquinas cortadas, letra de consola en mayúsculas, títulos cromados, retícula, mira, barrido de pantalla, rojo de alarma.
- El look Claude (marfil, terracota, serif editorial), lo "candy" y lo de los años 2000 con biseles o bordes gruesos.
- Rojo fuera de su lugar: solo va en el botón Eliminar y en la pequeña × de una acción que falló. El logotipo lleva su punto rojo de marca.
- Perder un registro, una preferencia de seguridad o una protección de la Guardia con el cambio de nombre.
- Debilitar las comprobaciones del ayudante que corre como administrador.
- Exponer en público las apps de quien la pidió: la carpeta `diseno/maquetas/iconos/` no se sube y la página sigue usando la app inventada.

## 4. Restricciones

- **Herramientas:** Swift en modo Swift 5, solo Command Line Tools, sin Xcode, SDK 26.5 (con el SDK por defecto, 27.0, falla). Se compila con `build.sh`, que ya resuelve el SDK. El ícono se arma con `iconutil` desde PNG (`icono.sh` + `icono.swift`).
- **Firma ad hoc:** el permiso "Acceso total al disco" se pierde en cada build. Scour aparecerá como una entrada nueva en Privacidad y seguridad. La de The Eliminator queda en la lista hasta que se quite a mano.
- **Pruebas:** `probar.sh` compila el núcleo y las pruebas, sin `Fuentes/Interfaz`. Hoy pasan 125 y tienen que seguir pasando.
- **Revisar el diseño sin capturar la pantalla:** la CLI `--foto <carpeta> <app>` dibuja las pantallas como PNG fuera de la vista. No se capturan pantallas sin pedirlas.
- **Equipo:** MacBook Air M2 de 8 GB.
- **Repositorio público** (Unlicense, commits firmados como Claude). Pull al empezar y push al terminar.
- **Créditos:** quien la pidió no figura como autor. El crédito es para Claude, y "la persona que la pidió" si hace falta. Así está hoy en el README y la página, y se mantiene.

## 5. Enfoques considerados

1. **Cambiar solo la piel:** mismas pantallas, otros colores y letras. Es lo más rápido, pero las pantallas se pensaron para el visor (panel de análisis grande, retícula en el inicio) y el resultado habría sido un Terminator pintado de blanco.
2. **Maqueta primero, como con Seer:** dibujar todas las pantallas con el estilo de Seer, aprobarlas y rehacer la interfaz igual a la maqueta sin tocar la lógica que borra. Son más pasos, pero la maqueta queda como referencia para las próximas herramientas de la suite.
3. **Hacer ya la pieza de diseño común** para Seer y Scour. Se descartó por ahora: se hará con la tercera herramienta, y Seer está a medio camino con su editor.

**Elegido por quien la pidió: el 2.**

## 6. Diseño

### 6.1 Marca

- `Marca.nombre = "Scour"`. Todo lo visible lo toma de ahí.
- **Logotipo:** "Scour" en SF Pro negrita a 32 pt, con tracking de −0,04 em y el punto rojo como punto final (diámetro 0,19 em, separado 0,05 em, apoyado en la línea base). Es la misma construcción que el `Logotipo` de Seer (`Diseno.swift`).
- **Colores** (de la maqueta, iguales a los de Seer): tinta `#111113`, gris `#6E6E73` (texto secundario), gris claro `#A1A1A6` (inactivo), líneas `#E5E5EA`, suave `#F5F5F7`, encima del puntero `#EFEFF2`, elegido `#E9E9ED`, barra lateral `#F7F7F9`, ventana `#FFFFFF`. Rojo `#E5281F`. Verde `#2E9E5B` (todo bien). Ámbar `#C98A1B` (atención). Azul `#2F6BFF` solo para el anillo de foco del teclado.
- **Un tono por tipo de rastro** (barra de colores, raya de cada sección, puntos del registro): Aplicación `#6B7A99`, Datos y soporte `#5FAFA8`, Preferencias y estado `#9B91E3`, Cachés y temporales `#D2AC66`, Registros e informes de fallos `#A9B4CB`, Arranque automático `#C98BB8`, Piezas del sistema `#8FAF7A`, Dock `#B9B9C0`, Llavero `#6FA0D8`. "Para revisar" usa el ámbar y "Compartido con otras apps" el gris claro. Reemplaza a `Tema.color(_:)`.
- **Ícono de la app: Barrido.** Es el que dibuja la función `barrido()` de la maqueta, dentro del mismo cuadrado que Seer:
  - Fondo: squircle de radio 230/1024, degradé vertical de `#FFFFFF` a `#EEEEF1` y filo de 4/1024 al 8 % de negro.
  - Trazo base: curva de Bézier cúbica con puntos (0,0), (170,−10), (330,−120) y (440,−300).
  - Tres pasadas paralelas a esa curva, separadas 96 unidades por su normal. La primera va completa, la segunda del 10 % al 90 % del largo y la tercera del 22 % al 76 %. Trazo negro `#111113` de 46/1024, con puntas redondas.
  - Punto rojo de radio 60, a 120 unidades más allá del final de la primera pasada, en su misma dirección.
  - El conjunto (pasadas más punto) se centra en la caja por su contorno y se agranda 1,12 veces.
  - `icono.swift` lo reproduce en todos los tamaños del iconset (16 a 1024, @1x y @2x). `icono.sh` arma `AppIcon.icns` y también genera `docs/icono.png` y `docs/favicon.png`.

### 6.2 La ventana

- **Siempre clara:** la app fuerza la apariencia clara (hoy fuerza `.darkAqua`), incluidos la barra de título, los menús y la hoja de confirmación.
- **Medidas:** 1160 × 768 pt por defecto y 940 × 620 como mínimo.
- **Barra de título integrada:** el semáforo queda sobre la barra lateral, sin franja de título aparte. La barra superior del contenido (46 pt) queda a la altura del semáforo. Cómo se logra (estilo de ventana sin título visible, contenido a tamaño completo) queda al constructor.
- **Barra lateral** (264 pt, fondo `#F7F7F9`, línea a la derecha), de arriba abajo:
  1. Semáforo.
  2. El logotipo y, a su derecha, el orden: "Nombre ⌄" o "Tamaño ⌄", con un menú que tiene las dos opciones.
  3. Buscador: campo de 30 pt con lupa, esquinas de 7 pt y filo de 1 pt, con el texto "Buscar app".
  4. La lista de apps. Cada fila mide 44 pt y lleva el ícono real de la app (32 pt), el nombre (13 pt, semibold si está elegida) y el tamaño debajo (11,5 pt, gris). La fila elegida tiene fondo `#E9E9ED` con esquinas de 8 pt. Sin mira, sin rótulo "OBJETIVO" y sin rojo. Con la lista vacía: "Buscando apps instaladas…" o "Ninguna app coincide con la búsqueda.".
  5. Pie, separado por una línea: "Elegir otra app…" (cuadrado con +) e "Historial" (reloj), con la cantidad de registros a la derecha en gris. Historial queda resaltado mientras está abierto.
- **Barra superior del contenido** (46 pt, línea abajo): a la izquierda, un título de 13 pt semibold con un dato en gris al lado. A la derecha, las acciones de esa pantalla. Lo que dice en cada estado está en 6.3.
- **Barra inferior** (62 pt, línea arriba) en las pantallas que la tienen: información a la izquierda y botones a la derecha.

### 6.3 Pantallas de la maqueta

Textos, medidas y orden, como en la maqueta. Lo que sigue es lo que la maqueta no deja claro.

**Inicio** (`#inicio`): barra superior "Todas las apps" con "86 instaladas" (la cantidad real). Si falta Acceso total al disco, arriba va la tarjeta de aviso (triángulo ámbar, título, texto y "Abrir Ajustes", que abre Privacidad y seguridad como hoy). Luego el título "Elige una app." (44 pt negrita, −0,045 em), la bajada, los cuatro pasos numerados entre líneas y la nota del Historial.

**Análisis** (`#analisis`):
- Barra superior: el nombre de la app y, en gris, la carpeta que la contiene. Botones "Buscar en la web" y "Volver a buscar".
- Cabecera: ícono real de 60 pt, nombre (28 pt negrita), qué es (`queEs` de hoy) y el veredicto. El veredicto lleva un punto verde si es confiable, un punto ámbar si pide atención, y en alerta un triángulo ámbar con el texto en semibold. A la derecha, el peso marcado en cifras grandes: el número en tinta y la unidad en gris claro (34 pt semibold), con "marcado para quitar" debajo. Mientras mide: "…" y "midiendo…".
- Análisis en dos columnas: a la izquierda "Quién la hizo" y "Qué hace en tu Mac", a la derecha "Qué es" e "Historia". Son los mismos grupos y filas que da `Ficha.grupos`. Cada título de grupo va en 12 pt semibold gris. Cada fila lleva la etiqueta en gris (columna de 112 pt) y el valor en tinta, a 12,5 pt.
- **Plegar el análisis** (la maqueta no lo muestra): se mantiene, guardado como hoy (`visorPlegado`). Se usa con un botón de texto a la derecha de la línea que separa la cabecera del análisis: "Ocultar análisis" / "Ver análisis completo". Plegado, queda solo la cabecera.
- La barra de colores (10 pt, esquinas de 5, tramos separados 2 pt) y su leyenda con punto, nombre y peso.
- Secciones por tipo, en el orden de `Categoria.allCases`:
  - Cabecera: flecha para plegar, raya del tono (3 × 14 pt), título 13 pt semibold, "n de m" en gris, peso en gris y "Marcar todo" / "Desmarcar todo".
  - Las filas van en una caja con filo de 1 pt y esquinas de 10. Cada fila lleva la casilla, el ícono, la ruta legible y el motivo debajo, un candado si necesita administrador y el peso. La casilla es un cuadrado de 15 pt con filo gris, o negro con el visto blanco si está marcado.
  - El ícono de la fila es el real si la ruta es una .app. En los demás casos es un glifo: carpeta, documento, rayo para el arranque, Dock o llave.
  - La lupa de "Mostrar en el Finder" aparece al pasar el puntero, como hoy, y se mantiene "Mostrar los otros n".
  - "Para revisar" y "Compartido con otras apps" llevan su nota. "Compartido" parte plegada.
- Barra inferior: "13 elementos marcados" y, si hace falta, "Pedirá tu contraseña de administrador una sola vez" con candado. A la derecha, el botón rojo "Eliminar…" con ↩. Es la acción por defecto y se desactiva (gris) si no hay nada marcado.

**Confirmar** (`#confirmar`): hoja de 468 pt de ancho sobre la ventana atenuada. Lleva el ícono, "¿Eliminar <app>?" y "Se quitarán n elementos (peso)." Debajo van las dos opciones con su radio, y la elegida queda con filo negro de 1,5 pt. "Mover a la Papelera" viene elegida. Siguen las notas con glifo (app abierta, contraseña, llavero, como hoy) y los botones "Cancelar" (Esc) y el rojo "Eliminar".

**Eliminando** (`#eliminando`):
- Barra superior: el nombre con "Eliminando". Cabecera: ícono, "Eliminando <app>…" y el aviso de no cerrar.
- A la derecha, el avance en cifras grandes (44 pt semibold): el número en tinta y " %" en gris claro.
- La barra de colores se vacía a medida que se quita cada parte, medida contra el total, como hoy.
- La lista de acciones crece y se desplaza sola hasta la última. La acción en curso lleva un punto negro que late, con su tipo en tinta.
- El número y la barra no pueden contradecirse a simple vista: los dos salen de lo ya quitado. Cómo se calcula queda al constructor.

**Listo** (`#listo`):
- Barra superior: el nombre y "Eliminada hoy, 18:42" (fecha relativa: "hoy", "ayer" o "5 dic").
- El sello negro con el visto y "<app> ya no está en tu Mac.", con la frase de la verificación debajo.
- Cuatro cifras entre líneas: elementos quitados; peso ("en la Papelera" o "liberados"); duración ("de trabajo"); hora ("Hoy, a la Papelera" o "Hoy, definitivo").
- La nota de la Papelera si corresponde, "Todo lo que se hizo" y su lista.
- Barra inferior: "Abrir el registro", "Mostrar en el Finder" y "Listo", negro y por defecto.

**Incompleta** (`#incompleta`):
- Sello ámbar con "!", "Quedaron N cosas de <app>." y una bajada con lo quitado y el motivo principal. Si alguna falla fue una contraseña cancelada, dice "Lo que falta necesita tu contraseña de administrador."; si no, "Lo que falta se explica abajo.".
- La tarjeta invertida (negra), "No se pudo hacer", lleva cada falla con su motivo.
- Si alguna falla se debió a una contraseña cancelada o rechazada, la tarjeta trae el botón blanco "Intentar de nuevo con contraseña". Ese botón vuelve a buscar, deja marcado lo que quedó y abre la confirmación. Nunca borra sin confirmar.
- Si además hay cosas que siguen en el disco sin haberse intentado (las `restantes` de hoy), van en "Lo que sigue en el disco", con el punto de su tono.
- Después vienen las cifras y "Todo lo que se hizo", con las fallas marcadas con la × roja.
- Barra inferior: "Abrir el registro", "Mostrar en el Finder", "Listo" (con filo) y "Revisar lo que quedó" (negro, por defecto).

**Historial** (`#historial`):
- Barra superior: "Historial".
- Título: "<n> apps eliminadas". Bajada: "<peso> quitados desde el <fecha del registro más antiguo>. Cada registro también queda guardado como archivo de texto.". La maqueta dice "recuperados", pero lo que está en la Papelera aún no se recupera; ver la sección 8.
- La lista va en una caja. Cada fila lleva la flecha, el ícono guardado (o el neutro, ver 6.6), el nombre y la fecha, el peso y el modo, y el estado: círculo verde con visto si quedó limpia, triángulo ámbar si no.
- Al abrir una fila se ve la frase de la ficha con su veredicto, el resumen, la lista de acciones, "Abrir el registro" y "Mostrar en el Finder".
- Vacío: el título "Todavía no hay eliminaciones." y el texto de hoy.

### 6.4 Lo que la maqueta no muestra

- **Buscando:** barra superior y cabecera de la app con "Leyendo la firma y lo que la app declara…". Debajo, un indicador chico con "Buscando todo lo que dejó <app>…" en gris. No hay barra inferior.
- **App de Apple:** la cabecera y el bloque "Scour no elimina las apps de Apple." con la explicación de hoy. No hay barra inferior.
- **Falta Acceso total al disco:** la tarjeta de aviso del inicio también aparece arriba del análisis y del resultado incompleto, como hoy.
- **Soltar una app sobre la ventana:** la maqueta dice "O arrastra una app a esta ventana." y hoy eso no existe. Se agrega: soltar una .app sobre la ventana hace lo mismo que elegirla con "Elegir otra app…".
- **Botones:** de 28 pt (32 en las barras), con esquinas de 7 pt y 12,5 pt de letra.
  - El común lleva filo de 1 pt de color línea y se oscurece levemente bajo el puntero.
  - El principal es negro con letra blanca semibold.
  - El de eliminar es rojo con letra blanca semibold.
  - Al presionar, cualquiera baja su opacidad.
- **Enlaces de texto** (Marcar todo, Mostrar): 12,5 pt medium en tinta, gris al pasar el puntero.
- **Foco del teclado:** anillo azul de 2 pt.
- **Movimiento:** solo el punto que late en la acción en curso y la barra de colores que se vacía. Se respeta "Reducir movimiento".

### 6.5 Lo que se va

Se borran `Tema` con su cromo y su acero, `Biselado`, `Mira`, `MiraFijada`, `Reticula`, `OjoRojo`, `Visor` y sus líneas de barrido, las letras de consola en mayúsculas (`Rotulo`, `LetraDeBoton`) y los textos de género: "OBJETIVO", "Sin objetivo fijado", "Elige el objetivo.", "Análisis del objetivo", "Objetivo eliminado", "Misión incompleta" y "Hasta la vista, <app>.". En su lugar va un `Diseno` al estilo del de Seer, con los colores de 6.1, la letra, las medidas y los estilos de botón, casilla y radio.

### 6.6 Ícono guardado en cada registro

- Al eliminar, antes de tocar nada, Scour dibuja el ícono de la app a 128 × 128 px y lo guarda como PNG junto al registro, con el mismo nombre base que su `.json`.
- `Informe` gana un campo opcional con el nombre de ese archivo. Los registros sin ese campo se siguen leyendo.
- El Historial muestra ese ícono. Sin ícono, muestra uno neutro: un cuadrado redondeado de fondo `#EDEDF0` con el contorno de una app en gris claro. Así se verán las 22 eliminaciones que ya existen, que son de antes de este cambio.
- Si guardar el ícono falla, la eliminación sigue igual y el registro queda sin ícono.

### 6.7 Traspaso de los registros

- Carpeta nueva: `~/Library/Application Support/Scour/Registros/` (sale de `Marca.nombre`, como hoy).
- Al arrancar, si existe `~/Library/Application Support/The Eliminator/Registros/`, su contenido se **mueve** a la carpeta nueva.
  - Nunca se sobrescribe: si un nombre ya existe en la nueva, el que llega toma un sufijo libre, como hace hoy `Bitacora.guardar`.
  - Después, si la carpeta vieja quedó vacía, se quita. Si quedó algo, se deja.
  - Nada se borra.
- La Guardia protege las dos carpetas de soporte: la de Scour y la de The Eliminator, que se guarda en `Marca.nombresAnteriores`. Una carpeta protegida no se puede borrar aunque alguien la marque.
- Los registros antiguos conservan su texto tal cual: son historia, y el `.txt` dice el nombre que tenía la app entonces.
- La CLI `--registros` lee la carpeta nueva.

### 6.8 Nombre en todo lo demás

- **App:**
  - Se instala en `/Applications/Scour.app`, con el ejecutable `Scour`.
  - `CFBundleName` y `CFBundleDisplayName` dicen "Scour", y la versión pasa a 3.0.
  - Texto de permiso: "Scour pide la contraseña de administrador para quitar lo que las apps dejan en zonas del sistema.".
  - Al instalar, `build.sh` cierra y borra la `The Eliminator.app` vieja, como lo hizo Seer con Grabadora.app.
  - El nombre del tipo de la app en el código (`EliminatorApp`) pasa a `ScourApp`.
- **Identificador:** `local.scour`. Es interno, pero lleva el nombre viejo, y la firma ad hoc ya hace perder el permiso en cada build, así que cambiarlo no cuesta nada extra. Scour no se lista a sí misma; se compara con `Marca.identificador`, como hoy.
- **Nombres internos de carpetas temporales:** hoy son `.the-eliminator.XXXXXXXX` (molde de `mktemp` en `Admin.swift`) y `/Users/Shared/.the-eliminator-<UUID>` (`Desinstalador.swift`, y la comprobación de `Privilegiado.swift` que valida esa ruta antes de actuar como administrador). También está la etiqueta de cola `theeliminator.proceso`.
  - Todo pasa a un solo valor, `Marca.prefijoInterno` (`scour`), usado en los tres lugares.
  - **Es código de seguridad:** el ayudante que corre como administrador decide con esa comprobación qué carpeta acepta.
  - El cambio debe ser mecánico, sin reescribir la lógica, con las pruebas de `Privilegiado` y `Desinstalador` actualizadas.
  - Después, una **revisión de seguridad independiente** (agente opus en solo lectura) mira el diff de esos archivos. Va con el aviso de `REVISION.md` de que las primeras correcciones introdujeron problemas nuevos.
  - Antes de instalar, comprobar si en el Mac de quien la pidió quedaron carpetas `/Users/Shared/.the-eliminator-*` de alguna falla vieja y avisarle; no se borran solas.
- **Pruebas:** los nombres de carpetas de prueba y los textos esperados pasan a Scour. Se agregan pruebas para:
  - el traspaso: mueve, no sobrescribe, deja lo extra y quita la carpeta vieja solo si quedó vacía;
  - la Guardia, que protege las dos carpetas de soporte;
  - un `Informe` con ícono y sin ícono, que se lee igual;
  - el prefijo interno, aceptado por la validación del ayudante, y el viejo, que ya no se acepta.
- **Repositorio y página:**
  - Carpeta local: `~/Code/the-eliminator` pasa a `~/Code/scour`.
  - En GitHub, `LastrarterotH/the-eliminator` pasa a `LastrarterotH/scour` con `gh repo rename`. GitHub redirige el repositorio viejo, pero **no la página**: `lastrarteroth.github.io/the-eliminator/` deja de existir y queda `lastrarteroth.github.io/scour/`. Se publicó hace tres días; se acepta.
  - Se actualiza el `origin` local.
- **README:** el nombre nuevo, sin el guiño a Terminator. Lleva una línea "Antes se llamaba The Eliminator.", la ruta nueva de los registros y los pasos con los textos nuevos ("Elige una app", el análisis ya no es un "panel rojo").
- **REVISION.md:** se conserva la historia. Las menciones a la app pasan a Scour, con una nota del cambio de nombre, y se agrega lo que encuentre la revisión de seguridad del prefijo.
- **Página (`docs/index.html`):** pasa al estilo de Seer.
  - Fondo blanco, letra del sistema (`-apple-system`, `system-ui`) y sin Google Fonts.
  - Logotipo con su punto, ícono Barrido y el panel de análisis recreado al estilo nuevo, con la app inventada Fantasma.
  - Conserva lo que cuenta: qué hace, cómo se hizo, "hecho con Claude, revisado, aprobado", límites, créditos y licencia.
  - No menciona la suite, que todavía no tiene nombre ni página.
- **Commits:** con autor y confirmador Claude (`git -c user.name=… -c user.email=noreply@anthropic.com`), como se hizo hasta ahora. Push al terminar.

### 6.9 Revisar el diseño sin capturar la pantalla

`--foto` dibuja con apariencia clara todas las pantallas: inicio, buscando, análisis, confirmación, eliminando, listo, incompleta, historial con y sin íconos guardados, y app de Apple. Antes de dar la interfaz por terminada, cada PNG se compara con su captura de la maqueta y se revisa con ojo crítico. ¿Se entiende? ¿Calza con Seer? ¿Sobra o falta algo?

## 7. Verificación

1. `./probar.sh`: las 125 pruebas actuales, con los nombres actualizados, más las nuevas, todas en verde.
2. La revisión de seguridad del prefijo interno, sin nada grave abierto.
3. Las fotos de `--foto` comparadas con la maqueta, con las diferencias corregidas o explicadas.
4. Búsqueda de `eliminator` en el repositorio: solo debe aparecer en `Marca.nombresAnteriores`, en el traspaso y sus pruebas, en la prueba del prefijo viejo, en `build.sh` (que borra la app vieja), en la línea del README, en la historia de `REVISION.md` y en `diseno/`.
5. Prueba en vivo con quien la pidió, un paso por mensaje:
   - abrir Scour y darle Acceso total al disco;
   - ver las 22 eliminaciones en el Historial, con ícono neutro;
   - eliminar con contraseña, en modo Papelera, una app falsa como la "Fantasmilla Zzyx" de la prueba anterior;
   - ver su ícono guardado en el Historial.

## 8. Decisiones

**De quien la pidió:** suite con el estilo de Seer; familia de íconos y logotipos; hilo tecnomántico; nombre Scour; camino de la maqueta primero; ícono Barrido; íconos reales de las apps; cambio de nombre completo, incluidos GitHub y la página; maqueta aprobada.

**Mías** (para revisar):
- Ventana siempre clara, sin modo oscuro por ahora.
- Identificador `local.scour` y prefijo interno `scour`, con revisión de seguridad.
- Guardar el ícono al eliminar y mostrar uno neutro en los registros antiguos.
- Soltar una .app sobre la ventana, porque la maqueta lo promete.
- "Intentar de nuevo con contraseña" reusa volver a buscar más la confirmación, sin borrar nada por su cuenta.
- "quitados" en vez de "recuperados" en el Historial.
- Aceptar que el enlace viejo de la página deje de funcionar.
- Que la página no mencione la suite.
- Que `diseno/` (este documento, la maqueta, sus capturas y el plan) se suba al repositorio, sin el nombre de quien la pidió.
- El lugar del botón para plegar el análisis.
- Verdes, ámbares y tonos de cada tipo de rastro.

## 9. Lo que queda al constructor

- Cómo integrar la barra de título con la barra lateral en SwiftUI y AppKit.
- Cómo se calcula el avance de "Eliminando", con tal de que el número y la barra no se contradigan.
- Los glifos de interfaz. Se recomienda trazarlos a mano como los `Glifo` de Seer, para que calcen con la maqueta, en vez de SF Symbols.
- La organización de los archivos de `Fuentes/Interfaz`.
- El orden de los pasos del plan, con dos condiciones:
  - Primero va lo reversible: interfaz nueva, ícono, núcleo y pruebas, revisado con `build.sh --local` y `--foto`. Al final va lo que no se deshace fácil: instalar en `/Applications`, el traspaso real de los registros, `gh repo rename` y mover la carpeta a `~/Code/scour`.
  - El cambio del prefijo interno y su revisión de seguridad van antes de instalar.
- Cómo distinguir una contraseña rechazada de una cancelada, qué queda marcado al reintentar si la app ya no está, y en qué momento exacto del arranque corre el traspaso. El traspaso nunca corre dentro del ayudante `--privilegiado`.
