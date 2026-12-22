# Nido Notch · Registro y plan de validación

Este documento separa inspección de código, comprobaciones técnicas y sesiones con personas. Distingue la versión actual del archivo de una iteración visual anterior. Un render correcto no equivale a una prueba funcional completa; el estudio con participantes sigue pendiente.

## Estado actual — 22/12/2026

- Compilación release correcta, incluida la corrección final que dirige la apertura por clic a `present()`.
- En el recorrido comprobado, arrastrar por el notch cerrado no abrió el panel. Un clic por coordenadas en el personaje abrió el panel y el árbol de accesibilidad mostró su contenido. Leer ese árbol **no constituye una prueba con VoiceOver**.
- En una revisión anterior del lienzo se comprobó una imagen existente y zoom a 80%, 125% y 100%, conservando el tablero durante ese recorrido. No se generaliza a todos los tipos de archivo o a reinicios.
- Foco diferencia Pausar, Reanudar y Parar; la cápsula junto al notch se limita al estado en marcha. Los renders de Foco en marcha y pausado usan un temporizador efímero, no una sesión del usuario.
- **Queda por revisar la permanencia del panel abierto y su cierre con puntero real.** La última comprobación visual de ese detalle no se completó; no se registra como fallo.
- La página 13 del portfolio está preparada para revisión: composición editorial con SF Pro, tres posters nativos y cuatro espacios de vídeo. Las grabaciones nuevas quedan para después de revisar la página.

El [historial](history.md) recoge por qué se cambió la apertura: Laura señaló interrupciones involuntarias al rozar el notch. Es una observación durante el uso y la revisión interna, no un resultado de una ronda de usabilidad.

### Capturas actuales del repositorio

La actualización de GitHub incluye **14 PNG nativos** con datos de ejemplo: paleta pastel atenuada, grano fino a opacidad 0,27, SF Pro y perfil Aura/Cristal. Se han regenerado después del cambio de apertura por clic y Personalizar ya muestra «Clic en el personaje».

- [Galería y usos](screenshots.md).
- [Manifiesto de las 14 capturas](design-preview.json): vistas, dimensiones físicas/lógicas, escala y limitaciones.
- [Inventario de archivos](screenshots-manifest.json): dimensiones y hashes de la exportación publicada.

La compilación release y la firma del paquete utilizado para capturar pasan. Las vistas se renderizan desde un proceso separado, con contenido ficticio y preferencias en memoria. No se inicia el controlador del notch, el micrófono ni las integraciones reales. La comprobación de los renders no sustituye una prueba funcional.

Aura usa su fase real de `TimelineView`: no se afirma igualdad píxel a píxel entre ejecuciones. La ventana oculta no reproduce el escritorio detrás del cristal. `notch-root.png` se conserva como evidencia técnica, pero queda fuera de la galería por los iconos pálidos del render fuera de pantalla. No se montó Canvas para capturarlo porque instala monitores globales de gestos.

## Archivo histórico: primera revisión visual

La [carpeta de archivo](archive/pearl-review/README.md) conserva nueve PNG de la exploración perla/carbón anterior, sus manifiestos y las muestras de contraste. **No describen el estado visual actual ni validan los cambios de interacción posteriores.**

La auditoría histórica comprobó 11 renders idénticos entre dos ejecuciones y 19 archivos/preferencias sin cambios. Estos resultados pertenecen exclusivamente a esa sesión. Las dos portadas originales se habían sustituido antes del archivado y no se incluyen en la carpeta; sus nombres en el manifiesto antiguo no acreditan las portadas actuales. Las rutas personales del registro se han abreviado para publicar la documentación.

Los GIF anteriores se conservan en `docs` y están identificados como históricos en el README. No se han creado nuevos vídeos ni se presentan los renders actuales como grabaciones de interacciones.

## Base documental revisada

- Se leyeron README, fuentes Swift y script de compilación. La referencia previa es `51cf028`.
- La app usa SwiftUI/AppKit, EventKit, Speech, Vision, PDFKit y AppleScript para Notas. Tiene datos locales, preferencias en macOS e integraciones de Apple y MCP.
- El controlador contempla una posición alternativa si no encuentra notch y cambios de pantalla. Eso no prueba su uso real con monitores externos.
- Existen etiquetas de accesibilidad y algunas respuestas a preferencias de movimiento/transparencia. Su presencia en código no demuestra accesibilidad del recorrido completo.
- La memoria de Nido y la auditoría móvil son antecedentes de otro producto/prototipo. No aportan resultados de uso de Notch.

## Alcance de las comprobaciones

La tabla conserva las comprobaciones necesarias para una beta y el alcance concreto ya observado. Las acciones de los servicios reales requieren su propia prueba. No se marcan recorridos funcionales como superados por haber compilado.

| Comprobación | Criterio y evidencia que hay que registrar | Estado |
|---|---|---|
| Compilación y paquete | Release actual y firma estricta del paquete utilizado para los renders correctos. | Comprobado |
| Estados visuales | Revisar cerrado, Espacio, voz, confirmación, guardado, aviso, lienzo y ajustes. Negro/Cristal; datos vacíos, largos y error. Capturas con datos de demostración. | Pendiente |
| Identidad actual | SF Pro/Doto, pasteles atenuados, grano fino 0,27 y N compacta. Capturas actuales con Aura/Cristal; otras preferencias disponibles. | Visual comprobado en el alcance de los renders |
| Tareas y calendario | Crear, corregir y completar datos de prueba; comprobar fechas, destino, permiso denegado y persistencia. Eliminar únicamente los datos creados para la prueba. | Pendiente |
| Voz | Permitir/denegar micrófono y Speech; reconocer, detener, cancelar y revisar. Probar sin modelo local disponible y sin micrófono. Verificar el mensaje si un destino falla. | Pendiente |
| Notas | Guardado local y copia en Notas de Apple; distinguir éxito local de fallo de la integración. Reiniciar y comprobar persistencia. | Pendiente |
| Lienzo y Clips | Imagen existente y zoom 80/125/100 comprobados. Faltan recorridos completos de soltar, recuperar, mover y retirar distintos tipos de contenido; original movido/borrado y cambio de día. | Parcial |
| Foco, avisos y Despierto | Foco incluye inicio, pausa, reanudación y Parar; estados en marcha/pausado revisados con modelo efímero. Mantener aparte duración completa, avisos y vuelta al reposo normal. | Visual parcial; servicios pendientes |
| Cámara, captura y AirDrop | Permisos, apertura/cierre, cámara apagada al cerrar, captura cancelada y llegada de archivo de prueba. | Pendiente |
| Teclado y lector de pantalla | Encontrar e invocar el acceso sin ratón; foco inicial/visible, Tab/Shift+Tab, Intro, Escape y retorno a la app anterior. VoiceOver: nombres, estados y confirmaciones. Registrar funciones inaccesibles. | Pendiente |
| Movimiento, contraste y lectura | Preferencias de movimiento/transparencia, fondos reales, texto secundario, estados, zoom y tamaños. Anotar muestras medidas; no declarar AA global por colores del tema. | Pendiente |
| Pantallas | Con/sin notch, monitor externo, varias pantallas, cambio de pantalla principal, escala, pantalla completa y cambio de espacio. Sin recortes ni bloqueo de menús. | Pendiente |
| Interrupciones | Clic en el personaje abre y arrastre sobre el notch cerrado no abre en el recorrido probado. Quedan permanencia del panel, cierre fino con puntero real, avisos durante edición, retorno del foco y conservación del borrador. | Clic/arrastre comprobados; resto pendiente |
| MCP | Con datos de prueba: comandos admitidos, estado leído, fallos y destino efectivo. Una respuesta del servidor no basta para demostrar guardado en Apple. | Pendiente |
| Captura y documentación | 14 PNG actuales con datos ficticios en docs, galería e inventario. Renders anteriores en archive; GIF históricos identificados. Página 13 preparada para revisión antes de vídeos. | Comprobado en ese alcance |

`NIDO_DATA_DIR` permite aislar parte del almacenamiento y evita algunas escrituras externas. **No aísla por sí solo todos los efectos:** EventKit, preferencias, carpeta MCP y ajustes de energía requieren atención específica. Revisar la ruta de cada prueba antes de usar datos reales. El modo demo sirve para presentación, no demuestra las integraciones.

### Registro histórico de la primera revisión

Estos datos describen el proceso de la auditoría histórica enlazada arriba. No sustituyen el estado actual ni se han rehecho para esta actualización documental.

| Campo | Valor |
|---|---|
| Revisión y fecha probadas | Rama `codex/notch-nido-redesign`, 22/12/2026, basada en `51cf028` |
| Mac, macOS, pantallas y escala | arm64, macOS 26.5.2 (25F84), Swift 6.3.3; render fuera de pantalla a 1× y 2× |
| Compilación / comandos ejecutados | `scripts/build-app.sh`; binario empaquetado `--design-preview`; `codesign --verify --deep --strict`; `git diff --check` |
| Recorridos ejecutados y evidencia | Renders no interactivos, sin servicios reales. `archive/pearl-review/design-preview-audit.json` |
| Fallos, limitaciones y correcciones | Truncamiento y herencia de apariencia corregidos. Integraciones, teclado, VoiceOver y pantallas físicas pendientes |
| Responsable de la comprobación | Codex, con revisión de código y renders; sin participantes |

## Próxima ronda con personas

**Propuesta, no estudio realizado:** cinco personas adultas que trabajen habitualmente en ordenador; sesiones moderadas de unos 30 minutos. Registrar experiencia previa, uso de teclado y configuración de pantalla. No solicitar datos médicos para probar la interacción. Pedir consentimiento para notas y grabación y utilizar contenido ficticio.

| Tarea, sin nombrar controles | Qué observar |
|---|---|
| Mientras trabaja en otra app, guardar una idea para retomarla después. | Descubrimiento sin ayuda, expectativa sobre el notch, ruta, activación accidental y destino entendido. |
| Dictar una cita y corregir una fecha propuesta antes de guardarla. | Comprensión de Nota/Tarea/Evento, corrección, permiso denegado y confianza en el resultado. |
| Retomar la actividad inicial y recuperar después lo guardado. | Tiempo de reanudación, pérdida de contexto, ubicación esperada y éxito al recuperar. |
| Guardar una imagen en el lienzo y volver a encontrarla. | Diferencia percibida entre Lienzo, Clips y Bloc; control sobre archivos. |
| Empezar y pausar un foco; gestionar o desactivar un aviso. | Visibilidad del estado, interrupción y posibilidad de salir. |
| Repetir la captura con teclado y en un equipo sin notch. | Acceso equivalente, orden del foco, barreras y asistencia necesaria. |

Separar el primer descubrimiento de una comparación posterior con la versión anterior o el acceso habitual de cada persona. Si se comparan interfaces, usar la misma tarea, ofrecer una familiarización equivalente y alternar el orden. Medir por separado encontrar el acceso, guardar y retomar; abrir rápido no demuestra menor interrupción.

Para cada tarea: resultado **sin ayuda / con ayuda / no completada**, inicio y fin, ruta, errores, aperturas involuntarias, facilidad percibida de 1–7 y motivo. Con cinco sesiones, informar casos y ejemplos, no porcentajes generalizables. Las citas deberán ser literales y autorizadas; no completar por anticipado los resultados.

Corregir primero bloqueos al guardar, encontrar, corregir o salir; después, interrupciones y confusión de estados. Repetir las tareas afectadas. No mezclar estos datos con el test original de Nido de ocho participantes ni atribuir efectos clínicos al producto.

## Referencias

[Case study](case-study.md) · [Historial](history.md) · [Funciones, instalación y privacidad](../README.md)

Base metodológica: memoria _NIDO_, pp. 65–66 (límites de investigación) y 69–71 (protocolo, análisis y accesibilidad). Estas páginas proponen comprobaciones; no son resultados de esta ronda.

## Muestras históricas de contraste

[Resultados conservados de los pares perla/carbón](archive/pearl-review/contrast-samples.json): tinta/perla 12,33:1; texto secundario/perla 6,34:1; texto inverso/carbón 10,52:1. El texto inverso sobre carbón al 88% compuesto con blanco da 7,19:1. Se usa la fórmula de luminancia sRGB de [WCAG, contraste mínimo](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html). Son muestras de la iteración anterior; **no evalúan las tarjetas pastel actuales con grano** ni constituyen una declaración de conformidad de toda la aplicación. La revisión de contraste de la versión actual sigue pendiente.
