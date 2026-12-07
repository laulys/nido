<p align="center">
  <img src="Resources/Icon/nido-1024.png" width="120" alt="Icono de Nido: un pájaro negro con dos ojos y el pico naranja">
</p>

<h1 align="center">Nido</h1>

<p align="center">
  Un pájaro que vive en el notch de tu MacBook.<br>
  Tus tareas, tu voz, tu calendario, un lienzo y un espejo, a un gesto del ratón.
</p>

<p align="center">
  <img src="docs/demo.gif" width="860" alt="Recorrido por Nido: el notch se abre, se apunta una tarea, se dicta una cena que va al calendario, se abre el espejo con zoom, se mueve una foto en el lienzo y llega un aviso">
</p>

<p align="center"><sub>Recorrido animado, hecho con <a href="https://github.com/benjitaylor/skills">Stageshow</a> a partir de la app real.</sub></p>

---

Nido es una app nativa de macOS (Swift y SwiftUI) que convierte el notch en un sitio útil. Cuando no lo usas, el notch se alarga un poco y aparecen los ojos de un pajarito que siguen al ratón. Cuando acercas el ratón, se abre un panel de cristal con lo que necesitas hoy: tareas, voz, calendario, foco y notas. Todo pasa en tu Mac, sin cuentas ni servidores.

**Contenido:**
- [En reposo](#en-reposo-dos-ojos-que-te-miran)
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

## En reposo: dos ojos que te miran

<img src="docs/reposo.gif" width="560" alt="El notch cerrado con los ojos del pájaro a la derecha">

El notch cerrado lleva al pájaro de Nido:
- sus ojos siguen al ratón y parpadean de vez en cuando;
- cuando arrastras algo hacia él, abre el pico como un polluelo que pide comida;
- con los ojos abiertos el Mac se queda despierto; con los ojos cerrados, puede dormir.

## Espacio: tu día en cinco tarjetas

<img src="docs/espacio.gif" width="860" alt="El notch se abre y muestra las tarjetas Hoy, Voz, Calendario, Foco y Bloc">

<sub>Grabación real.</sub>

- **Hoy:** tus tareas, conectadas con **Recordatorios de Apple** (también salen en el iPhone).
  - Escribe en castellano normal y Nido entiende la fecha: «llamar al cliente a las 5», «el viernes a las 9», «mañana a mediodía».
  - Si escribes varias cosas seguidas («comprar pan; llamar a Marta y luego mandar la factura»), salen varias tareas.
  - **Ordenar** por hora, prioridad o lista.
  - **Planear el día:** reparte las tareas sin hora en los huecos libres entre tus eventos.
  - **Cerrar el día:** lo que queda pendiente pasa a mañana.
- **Voz:** dictas y Nido lo apunta (abajo, en [Voz](#voz-díselo-y-lo-ordena)).
- **Calendario:** la semana y tus próximos eventos, con «Unirse» si la reunión tiene enlace.
- **Foco:** un temporizador de 25 minutos (o el tiempo que elijas).
- **Bloc:** notas rápidas. ⌘↩ convierte la última línea en tarea.

## Voz: díselo y lo ordena

<img src="docs/voz.gif" width="860" alt="La orb Aura escucha y escribe «Cena con Marta esta noche a las 9»; Nido pregunta «¿Lo apunto así?» y la cena aparece en el calendario a las 21:00">

1. Tocas la orb y hablas. La orb se mueve con tu voz y lo que dices aparece debajo, palabra a palabra.
2. Al parar, Nido pregunta **«¿Lo apunto así?»**. Puedes cambiar el nombre, el día o la hora, o si es Nota, Tarea o Evento.
3. Si dices un día o una hora («cena con Marta esta noche a las 9»), propone un **evento de Calendario**. Si suena a tarea, va a **Hoy**. Si no, es una **nota**, que se guarda en el Bloc, en Clips y en **Notas de Apple › Nido**.
4. Al pulsar **Apuntar**, va a su sitio y debajo de la orb lo dice: «Apuntado en Calendario · dom, 6 dic · 21:00».

Entiende hoy, mañana, pasado mañana, los días de la semana, «el 12 de enero», «a las 5 y media», «de la tarde» y «a mediodía». Hay diez orbs para elegir (la del vídeo es **Aura**) y cuatro colores.

## Espejo: mírate antes de una reunión

<img src="docs/espejo.gif" width="760" alt="El espejo de Nido: se abre la cámara en espejo, la rueda sube el zoom a 2,0×, la imagen se mueve con «Volver a centrar» y un toque en la burbuja la devuelve a 1,0×">

El botón del espejo abre la cámara, en espejo, como un espejo de bolsillo:
- zoom de 1× a 3× con una rueda como la de la cámara del iPhone, o pellizcando en el trackpad;
- un toque en la burbuja salta entre 1× y 2×;
- si arrastras la imagen con zoom, «Volver a centrar» la recoloca.

No graba nada y la cámara se apaga al cerrar el notch.

## Lienzo: un tablero libre para cada día

<img src="docs/lienzo.gif" width="860" alt="El lienzo con su rejilla de puntos: notas de colores y fotos; una foto seleccionada se mueve por el tablero">

Un tablero con rejilla de puntos, como el de Figma, para cada día:
- arrastra al notch fotos, archivos, enlaces o texto desde el Finder, el escritorio o el Dock: el pájaro abre el pico («Suéltalo») y se queda en tu lienzo;
- añade notas de colores;
- mueve, gira, voltea y cambia el tamaño de cada cosa;
- haz zoom pellizcando en el trackpad.

Cada día se guarda en su carpeta con una copia de lo que soltaste, así que mover o borrar los originales no vacía el lienzo.

## Avisos

<img src="docs/aviso.gif" width="480" alt="El notch se convierte en un aviso: Llamar a Ana, con los botones 5 min y Hecho">

<sub>Grabación real.</sub>

Cuando vence un recordatorio, el notch se convierte en un aviso con el pájaro y su campanita. Tiene dos botones: «5 min» lo pospone y «Hecho» lo marca como terminado.

## Personalizar

<img src="docs/personalizar.gif" width="860" alt="Personalizar: el fondo pasa de Negro a Cristal, se oculta Calendario, Foco sube al principio de la lista y su duración pasa a 30 minutos">

Tres tarjetas para dejar Nido a tu gusto:

- **Personaliza tu espacio:** muestra u oculta cada tarjeta y ordénalas arrastrando ≡. Las ocultas guardan su contenido, y «Restablecer» vuelve al orden de siempre.
- **Foco:** la duración (de 5 en 5 minutos) y si suena al terminar.
- **Nido:**
  - el **fondo**: *Negro* (tarjetas de color) o *Cristal* (tarjetas translúcidas con un borde de luz, como en el vídeo);
  - los avisos en el notch;
  - si se abre al arrastrar algo;
  - los permisos que tiene y la versión.

## Y además

- **Despierto:** que el Mac no se duerma durante 1 h, 2 h, 4 h o hasta que lo apagues.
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

Nido no envía nada fuera de tu Mac. El dictado, la lectura de textos y la ordenación se hacen en el propio Mac: si el dictado en español no está instalado en el Mac, Nido no escucha y te dice cómo activarlo (Ajustes del Sistema › Teclado › Dictado), en vez de mandar tu voz a un servidor. macOS te pedirá permiso para lo que uses:

| Permiso | Para qué |
|---|---|
| Recordatorios | Ver, crear y marcar tus tareas |
| Calendario | Enseñar y crear eventos |
| Micrófono y reconocimiento de voz | Las notas de voz, solo mientras la orb está encendida |
| Cámara | El espejo; no graba nada |
| Notas de Apple | Guardar tus notas en la carpeta «Nido» |
| Descargas | Avisarte de lo que llega por AirDrop |

Tus datos se guardan en `~/Library/Application Support/Nido Notch/`.

Nido no guarda ningún registro de lo que haces. Solo para buscar fallos puedes activar uno (`nido.log`, en esa misma carpeta) con `defaults write app.nido.notch nido.debug -bool true`. Puede incluir lo que dictas y los nombres de tus tareas, así que apágalo al terminar con `-bool false`: al abrir Nido con el registro apagado, se borra.

**Despierto** necesita tu contraseña una vez: instala un permiso que solo deja activar o desactivar el «no dormir» (`pmset disablesleep`), nada más.

## Instalarlo

Necesitas un Mac con notch, **macOS 14** o posterior y las herramientas de línea de comandos de Xcode (`xcode-select --install`).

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

### Desinstalarlo

1. Sal de Nido (Personalizar › Salir de Nido) y borra `Nido.app`.
2. Si usaste Despierto, quita su permiso y deja que el Mac vuelva a dormir:

```bash
sudo rm -f /etc/sudoers.d/despierto
```

```bash
sudo pmset -a disablesleep 0
```

3. Si quieres borrar también tus datos: `~/Library/Application Support/Nido Notch/`.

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

- El panel es un `NSPanel` que no roba el foco y vive sobre el notch.
- Los arrastres desde el Dock los recoge una ventana sensor invisible, porque macOS no los anuncia como los demás.
- Las tarjetas llevan un grano fino, como papel.

## Créditos

- **Thinking Orbs**, de Jakub Antalik ([Libraries.dev](https://github.com/Jakubantalik/Libraries.dev)), licencia MIT. Están incluidas en `Sources/ThinkingOrbsKit`.
- Fuentes **Bricolage Grotesque** y **Doto**, con licencia SIL Open Font License (ver `Resources/Fonts`).
- Las fotos del lienzo en las demos son de dominio público (CC0) en Wikimedia Commons: *Game Boy with Tetris cartridge*, *Sony TCD-D100 DAT-Recorder Walkman* y *SONY MiniDisc*.

## Licencia

MIT. Ver [LICENSE](LICENSE).

---

### In English

**Nido** is a native macOS app that lives in your MacBook's notch:
- a little bird whose eyes follow your cursor;
- today's tasks (Apple Reminders, with natural Spanish dates);
- voice notes that become events, tasks or notes;
- your calendar, a focus timer and a notepad;
- a free canvas per day you can drop anything onto;
- a mirror with iPhone-style zoom;
- reminder alerts;
- a settings view;
- an MCP server for Claude Code.

Everything runs locally. The interface is in Spanish.

Build it with `scripts/build-app.sh --open` (macOS 14+, Xcode command line tools).
