<p align="center">
  <img src="Resources/Icon/nido-1024.png?v=smooth-2" width="120" alt="Icono de Nido: el muñequito del notch, blanco roto y granulado sobre carbón">
</p>

<h1 align="center">Nido</h1>

<p align="center">
  Tu día, a mano en el Mac.<br>
  Tareas, voz, calendario, foco y un espacio para guardar ideas desde el notch.
</p>

<p align="center">
  <img src="docs/notch-redesign@2x.png" width="1080" alt="Nido Notch: tarjetas pastel atenuadas con tareas, voz Aura, calendario, foco y bloc">
</p>

<p align="center"><sub>Render nativo actual con datos de ejemplo, voz Aura y estilo Cristal. La captura muestra la apariencia; no documenta la interacción de apertura.</sub></p>

---

Nido es una app nativa de macOS, hecha con Swift, SwiftUI y AppKit. Acerca tareas, calendario, dictado, notas y herramientas del Mac a un panel que se abre al hacer clic en el personaje junto al notch. No necesita una cuenta de Nido; se integra con Recordatorios, Calendario y Notas de Apple.

El rediseño conserva los colores de Nido con menor saturación: menta para tareas, lavanda para Foco, arena para Bloc y azul para Calendario. Usa texto carbón, SF Pro y una marca N compacta; Doto queda para las cifras y los detalles. El grano mantiene su tamaño fino, con opacidad 0,27. La intención es ofrecer una presencia más discreta y una jerarquía clara; su efecto en el uso todavía debe evaluarse.

[Portfolio y case study en Figma](https://www.figma.com/design/qIg24idaaKej12f8uJO4cC/Nido-Final-UXUI-REDISE%C3%91O?node-id=3514-4)

[Case study del rediseño](docs/case-study.md) · [Historial de decisiones](docs/history.md) · [Estado y plan de validación](docs/notch-validation.md) · [Galería actual](docs/screenshots.md)

Los pantallazos de esta página se han renderizado desde las vistas SwiftUI actuales, con datos ficticios. Incluyen el panel, la revisión de voz, Calendario, Personalizar y los estados de Foco. [Ver la galería y sus límites](docs/screenshots.md).

Los GIF de la versión anterior se conservan en desplegables como archivo de funciones. Los nuevos vídeos de presentación quedan pendientes de revisar la composición del portfolio.

**Contenido:**
- [En reposo](#en-reposo)
- [Espacio](#espacio-tu-día-en-cinco-tarjetas)
- [Voz](#voz-díselo-y-lo-ordena)
- [Espejo](#espejo-mírate-antes-de-una-reunión)
- [Lienzo](#lienzo-un-tablero-libre-para-cada-día)
- [Avisos](#avisos)
- [Personalizar](#personalizar)
- [Y además](#y-además)
- [Privacidad](#privacidad)
- [Instalarlo](#instalarlo)
- [Cómo está hecho](#cómo-está-hecho)

## En reposo

<img src="docs/notch-closed@2x.png" width="329" alt="Nido cerrado: notch negro y personaje de acceso a la derecha">

El acceso permanece en el borde superior de la pantalla. **Haz clic en el personaje para abrir el espacio de trabajo.** Pasar el puntero o arrastrar algo por el notch cerrado no lo abre. Para añadir contenido, abre primero el panel y arrástralo sobre él. El temporizador de foco y los avisos también usan esta superficie.

El muñequito acompaña al notch en reposo y también identifica el icono de la app: sus ojos siguen el cursor y los ojos abiertos o cerrados indican si el Mac permanece despierto. La N compacta identifica la cabecera del panel abierto. El cambio a clic explícito responde a las aperturas involuntarias que Laura observó al rozar el notch; se recoge en el [historial](docs/history.md).

## Espacio: tu día en cinco tarjetas

<img src="docs/notch-redesign.png" width="1080" alt="Panel actual: Hoy, Voz, Calendario, Foco y Bloc con colores pastel atenuados">

- **Hoy:** tus tareas, conectadas con **Recordatorios de Apple** si le das permiso. Su disponibilidad en otros dispositivos depende de la cuenta y de la sincronización de Apple; sin acceso, Nido conserva tareas locales.
  - Escribe en castellano normal y Nido entiende la fecha: «llamar al cliente a las 5», «el viernes a las 9», «mañana a mediodía».
  - Si escribes varias cosas seguidas («comprar pan; llamar a Marta y luego mandar la factura»), salen varias tareas.
  - **Ordenar** por hora, prioridad o lista.
  - **Planear el día:** reparte las tareas sin hora en los huecos libres entre tus eventos.
  - **Cerrar el día:** lo que queda pendiente pasa a mañana.
- **Voz:** dictas y Nido lo apunta (abajo, en [Voz](#voz-díselo-y-lo-ordena)).
- **Calendario:** la semana y tus próximos eventos, con «Unirse» si la reunión tiene enlace.
- **Foco:** un temporizador de 25 minutos (o el tiempo que elijas). Puedes pausarlo y reanudarlo; **Parar** termina la sesión y vuelve a la duración elegida. La cápsula junto al notch se muestra mientras está corriendo y se oculta al pausar.
- **Bloc:** notas rápidas. ⌘↩ convierte la última línea en tarea.

## Voz: díselo y lo ordena

<img src="docs/notch-review.png" width="1080" alt="Revisión de una entrada de voz: tipo, título, día y hora antes de apuntarla">

1. Activas la entrada de voz y hablas. La visualización responde al audio y lo que dices aparece debajo, palabra a palabra.
2. Al parar, Nido pregunta **«¿Lo apunto así?»**. Puedes cambiar el nombre, el día o la hora, o si es Nota, Tarea o Evento.
3. Si detecta un día o una hora («cena con Marta esta noche a las 9»), propone un **evento de Calendario**. Sin fecha, el micrófono de Hoy propone una **tarea** y la orb propone una **nota**. Puedes cambiar el tipo antes de guardar. La nota queda en Bloc y Clips; también se intenta guardar en **Notas de Apple › Nido**, con el permiso correspondiente.
4. Al pulsar **Apuntar**, se guarda y la tarjeta indica el destino: «Apuntado en Calendario · dom, 6 dic · 21:00».

El analizador incluye hoy, mañana, pasado mañana, días de la semana, «el 12 de enero», «a las 5 y media», «de la tarde» y «a mediodía». Revisa siempre su propuesta: usa reglas de fechas y texto, no un asistente generativo. Las capturas actuales usan **Aura**, el anillo de puntos con barras de audio; se conservan los demás estilos, los cuatro colores y las preferencias existentes. Las nuevas preferencias parten de la opción Onda. Durante el dictado, Intro lo detiene y Escape lo cancela.

## Espejo: mírate antes de una reunión

<details>
<summary>Ver la función en la versión anterior</summary>

<img src="docs/espejo.gif" width="760" alt="El espejo de Nido: se abre la cámara en espejo, la rueda sube el zoom a 2,0×, la imagen se mueve con «Volver a centrar» y un toque en la burbuja la devuelve a 1,0×">

<sub>Archivo histórico: apariencia anterior al rediseño.</sub>

</details>

El botón del espejo abre la cámara, en espejo, como un espejo de bolsillo:
- zoom de 1× a 3× con una rueda como la de la cámara del iPhone, o pellizcando en el trackpad;
- un toque en la burbuja salta entre 1× y 2×;
- si arrastras la imagen con zoom, «Volver a centrar» la recoloca.

No graba nada y la cámara se apaga al cerrar el notch.

## Lienzo: un tablero libre para cada día

<details>
<summary>Ver la función en la versión anterior</summary>

<img src="docs/lienzo.gif" width="860" alt="El lienzo con su rejilla de puntos: notas de colores y fotos; una foto seleccionada se mueve por el tablero">

<sub>Archivo histórico: apariencia anterior al rediseño.</sub>

</details>

Un tablero con rejilla de puntos, como el de Figma, para cada día:
- abre Nido con un clic en el personaje y arrastra fotos, archivos, enlaces o texto sobre el panel abierto: el contenido pasa al lienzo;
- añade notas de colores;
- mueve, gira, voltea y cambia el tamaño de cada cosa;
- haz zoom pellizcando en el trackpad.

Cada día se guarda en su carpeta con una copia de lo que soltaste, así que mover o borrar los originales no vacía el lienzo.

## Avisos

<details>
<summary>Ver la función en la versión anterior</summary>

<img src="docs/aviso.gif" width="480" alt="El notch se convierte en un aviso: Llamar a Ana, con los botones 5 min y Hecho">

<sub>Archivo histórico: apariencia anterior al rediseño.</sub>

</details>


Cuando vence un recordatorio, el notch puede mostrar un aviso. Tiene dos botones: «5 min» lo pospone y «Hecho» lo marca como terminado. Los avisos se pueden desactivar en Personalizar.

## Personalizar

<img src="docs/notch-customize.png" width="1080" alt="Personalizar actual: tarjetas, Foco y apertura mediante clic en el personaje">

Tres tarjetas para dejar Nido a tu gusto:

- **Personaliza tu espacio:** muestra u oculta cada tarjeta y ordénalas arrastrando ≡. Las ocultas guardan su contenido, y «Restablecer» vuelve al orden de siempre.
- **Foco:** la duración (de 5 en 5 minutos) y si suena al terminar.
- **Nido:**
  - el **fondo**: *Negro* (sólido) o *Cristal*; las capturas actuales usan Cristal;
  - los avisos en el notch;
  - la indicación **Abrir Nido: Clic en el personaje**;
  - los permisos que tiene y la versión.

## Y además

- **Despierto:** mantener el Mac activo durante un periodo o sin límite, incluso con la tapa cerrada; permite volver a su comportamiento normal. También muestra accesos a sesiones de Claude Code con Remote Control cuando están disponibles.
- **Captura:** hace una captura de pantalla y la guarda en Clips.
- **Clips:** lo que has guardado, para volver a sacarlo arrastrando.
- **AirDrop:** te avisa en el notch cuando te llega algo.
- **Nido para Claude Code (MCP):** un servidor MCP (`nido-mcp`) para que Claude pueda:
  - apuntar, completar y listar tareas;
  - escribir notas o en el Bloc;
  - planear o cerrar el día;
  - empezar o parar un foco;
  - dejar el Mac despierto.

## Privacidad

El dictado exige reconocimiento en el dispositivo: el código activa `requiresOnDeviceRecognition` y, si el modelo en español no está disponible, no inicia la escucha y muestra cómo activar Dictado. La lectura de imágenes y PDF usa Vision y PDFKit; la organización y las fechas se resuelven con reglas locales. Nido no incorpora un servicio propio de nube ni una cuenta de usuario.

Las integraciones tienen sus propios destinos: Recordatorios y Calendario usan las cuentas configuradas en macOS, y las notas pueden copiarse a Notas de Apple. Esos servicios pueden sincronizar datos según su configuración. **No hay sincronización implementada con la app móvil del proyecto Nido.**

Si conectas `nido-mcp`, el cliente puede recibir las tareas y estados que consulta y enviar acciones a Nido. El tratamiento posterior depende de ese cliente. Los enlaces de reuniones y Remote Control se abren en servicios externos; no quedan cubiertos por el procesamiento local del dictado.

macOS pedirá los permisos correspondientes a las funciones que uses:

| Permiso | Para qué |
|---|---|
| Recordatorios | Ver, crear y marcar tus tareas |
| Calendario | Enseñar y crear eventos |
| Micrófono y reconocimiento de voz | Dictar, mientras la escucha está activa |
| Cámara | El espejo; no graba nada |
| Notas de Apple | Guardar tus notas en la carpeta «Nido» |
| Descargas | Avisarte de lo que llega por AirDrop |
| Captura de pantalla, cuando macOS lo requiera | Crear una captura interactiva para Clips |

El Bloc, las tareas locales, los clips y los lienzos se guardan en `~/Library/Application Support/Nido Notch/`. Las preferencias se guardan en `UserDefaults`; las tareas, eventos y notas enviados a Apple se gestionan también en sus aplicaciones. Borrar la carpeta local no elimina esas copias.

El registro detallado `nido.log` está desactivado por defecto. Para diagnosticar fallos puedes activarlo con `defaults write app.nido.notch nido.debug -bool true`. Puede incluir dictados, nombres de tareas y datos de sus cuentas; apágalo al terminar con `-bool false`. Al abrir Nido con ese registro apagado, se borra. El código también emite algunos mensajes de error y diagnóstico a los registros de macOS, así que no se promete ausencia total de registros.

**Despierto** necesita tu contraseña una vez: instala un permiso que solo deja activar o desactivar el «no dormir» (`pmset disablesleep`), nada más.

## Instalarlo

Necesitas **macOS 14** o posterior y las herramientas de línea de comandos de Xcode (`xcode-select --install`). Está diseñada alrededor del notch del MacBook. El código incluye una posición alternativa en pantallas sin notch; su comportamiento con monitores externos, varias pantallas y espacios de pantalla completa sigue en el [plan de validación](docs/notch-validation.md).

```bash
git clone https://github.com/laulys/nido.git
cd nido
scripts/build-app.sh --open
```

Nido aparece en el notch, sin icono en el Dock. Opciones del script:

- `scripts/build-app.sh`: solo compila (`build/Nido.app`).
- `scripts/build-app.sh --open`: compila y abre.
- `scripts/build-app.sh --install`: compila, copia a `~/Applications` y abre.

Para salir: Personalizar › Salir de Nido.

### Revisar el diseño sin abrir la app

```bash
swift build -c release
.build/release/NidoNotch --design-preview /tmp/nido-preview
```

Genera capturas nativas con datos ficticios en una ventana que no se muestra. No abre el controlador del notch, EventKit, micrófono ni servicios de energía, y usa preferencias en memoria. Incluye espacio, voz, revisión, ajustes, foco y calendario; los estados de Foco usan un temporizador efímero que se detiene al terminar. Aura conserva su fase animada, por lo que las imágenes pueden variar entre ejecuciones. Es una comprobación visual, no una prueba de las integraciones ni de uso con personas. El [registro de validación](docs/notch-validation.md) distingue los manifiestos actuales de las capturas históricas. El antiguo comando `--snapshot` se ha retirado porque activaba servicios del Mac.


### Desinstalarlo

1. Sal de Nido (Personalizar › Salir de Nido) y mueve `Nido.app` a la Papelera. Si lo has compilado, elimina también las copias ejecutables de `build/` y `~/Library/Caches/NidoBuild/`. Conserva el repositorio si quieres volver a compilarlo.
2. Si conectaste el servidor a Claude Code, retíralo con `claude mcp remove nido --scope user` (o el ámbito que usaste al añadirlo).
3. Si el permiso de Despierto se instaló solo para Nido, quítalo y deja que el Mac vuelva a dormir. **Si también usas la aplicación independiente Despierto, conserva este permiso compartido y sus ajustes.**

```bash
sudo rm -f /etc/sudoers.d/despierto
```

```bash
sudo pmset -a disablesleep 0
```

4. Solo si quieres borrar también tus datos: `~/Library/Application Support/Nido Notch/`.

### Usarlo con Claude Code

```bash
claude mcp add nido -- "$HOME/Applications/Nido.app/Contents/MacOS/nido-mcp"
```

## Cómo está hecho

```
Sources/
  NidoNotch/          la app: panel del notch, tarjetas, lienzo, espejo, voz, avisos
    Views/            las vistas SwiftUI (OpenView, CanvasView, MirrorView, VoiceCard, Workspace…)
    SpanishDate.swift entiende fechas y horas dichas en castellano
    Reminders.swift   Recordatorios de Apple (EventKit)
  NidoMCP/            servidor MCP para Claude Code (stdio)
  ThinkingOrbsKit/    las orbs de puntos
Resources/            Info.plist, icono y fuentes
scripts/build-app.sh
```

- El panel es un `NSPanel` no activante sobre el notch. Solicita el teclado al editar o dictar; el retorno del foco se debe comprobar en los recorridos completos.
- El acceso cerrado se abre mediante clic en el personaje. La recepción de arrastres se limita al panel abierto; el sensor que antes abría el notch durante un arrastre se ha retirado.
- El tema centraliza colores y tipografía; las tarjetas y controles se construyen en SwiftUI.

## Créditos

- **Thinking Orbs**, de Jakub Antalik ([Libraries.dev](https://github.com/Jakubantalik/Libraries.dev)), licencia MIT. Están incluidas en `Sources/ThinkingOrbsKit`.
- El rediseño usa la tipografía de sistema de macOS (SF Pro) y **Doto**. El repositorio conserva **Bricolage Grotesque** de la versión anterior. Las fuentes incluidas tienen licencia SIL Open Font License (ver `Resources/Fonts`).
- Las fotos del lienzo en las demos son de dominio público (CC0) en Wikimedia Commons: *Game Boy with Tetris cartridge*, *Sony TCD-D100 DAT-Recorder Walkman* y *SONY MiniDisc*.

## Licencia

MIT. Ver [LICENSE](LICENSE).

---

### In English

**Nido** is a native macOS app that lives in your MacBook's notch:
- a compact desktop panel with Nido's visual identity;
- an explicit click on the character to open it; dragging onto the closed notch does not open it;
- today's tasks (Apple Reminders, with natural Spanish dates);
- voice notes that become events, tasks or notes;
- your calendar, a focus timer and a notepad;
- a free canvas per day that accepts drops while the panel is open;
- a mirror with iPhone-style zoom;
- reminder alerts;
- a settings view;
- an MCP server for Claude Code.

Speech recognition, text extraction and organization run locally. Apple apps may sync through their configured accounts, and an MCP client receives data requested through its tools. There is no implemented sync with the Nido mobile project. The interface is in Spanish. Current screenshots use fictional data; historical GIFs are explicitly marked.

Build it with `scripts/build-app.sh --open` (macOS 14+, Xcode command line tools).
