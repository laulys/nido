# Nido Notch · Galería actual

Vistas exportadas desde el código SwiftUI actual, con SF Pro, pasteles atenuados y grano fino. Los datos son ficticios. El perfil mostrado es Aura/Cristal y la versión del paquete es 0.9.81.

[Volver al proyecto](../README.md) · [Case study](case-study.md) · [Validación](notch-validation.md) · [Manifiesto de renders](design-preview.json) · [Inventario y hashes](screenshots-manifest.json)

## Tu nido

![Panel actual de Nido](notch-redesign@2x.png)

## Acceso cerrado

<img src="notch-closed@2x.png" width="329" alt="Notch cerrado y personaje de acceso">

Un clic en el personaje abre el panel. Esta imagen representa su estado visual; no demuestra la interacción.

## Voz y revisión

<img src="notch-voice.png" width="230" alt="Voz preparada"> <img src="notch-voice-listening.png" width="230" alt="Voz durante una transcripción de ejemplo">

![Revisión antes de guardar](notch-review.png)

<img src="notch-confirm.png" width="420" alt="Confirmar tipo, título, día y hora">

## Calendario

![Calendario mensual](notch-calendar.png)

![Editar un evento](notch-calendar-edit.png)

## Foco

![Editar la duración de Foco](notch-focus-edit.png)

<img src="notch-focus-running@2x.png" width="210" alt="Foco en marcha con acciones de pausa y parar"> <img src="notch-focus-paused@2x.png" width="210" alt="Foco pausado con reanudar y parar">

## Personalizar

![Preferencias actuales, incluida la apertura por clic](notch-customize.png)

## Alcance de las imágenes

- Son renders de las vistas nativas en una ventana oculta, no una recreación gráfica de la interfaz.
- Se usa contenido de ejemplo y preferencias en memoria. No se inicia el micrófono ni las integraciones de Apple.
- El cristal fuera de pantalla no reproduce el escritorio real; la vista principal se apoya en un fondo carbón.
- Aura mantiene su fase animada: estas imágenes no validan la duración ni la fluidez de sus animaciones.
- `notch-root.png` se conserva en el inventario como salida técnica, fuera de esta galería por su limitación de composición del cristal.
- Lienzo conserva su función en la app; la nueva grabación del tablero queda pendiente. Los GIF históricos se conservan en el README, identificados como versión anterior.

Para reproducir la exportación, compila el paquete y ejecuta `Nido.app/Contents/MacOS/NidoNotch --design-preview /tmp/nido-preview`. El [README](../README.md#revisar-el-diseño-sin-abrir-la-app) explica el modo aislado.
