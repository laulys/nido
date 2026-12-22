# Nido Notch · Captura la idea. Sigue a lo tuyo.

**Diseño de producto · App nativa para Mac · Proyecto en desarrollo**

Un pequeño espacio en el borde del Mac para apuntar, revisar y volver a lo que estabas haciendo. Nido Notch reúne tareas, voz, calendario, foco y notas; también conserva un lienzo diario, Clips y herramientas del Mac.

Nido ya existía. Esta iteración lleva su identidad al escritorio y revisa cómo se abre, captura y confirma contenido. Laura dirige el diseño y la iteración de producto; la implementación nativa usa SwiftUI y AppKit, con asistencia de IA. No incluye una sincronización nueva con la app móvil.

[Página 13 · Portfolio · Nido Notch en Figma](https://www.figma.com/design/qIg24idaaKej12f8uJO4cC/Nido-Final-UXUI-REDISE%C3%91O?node-id=3514-4) · [La app](../README.md) · [Historial](history.md) · [Validación](notch-validation.md)

![Panel nativo actual de Nido con datos de ejemplo](notch-redesign@2x.png)

*Vista nativa con datos de ejemplo. La página del portfolio está en revisión; los espacios de vídeo son posters o reservas hasta aprobar la composición y grabar la app. Esta imagen no es una prueba con usuarios ni un registro de la apertura por clic.*

## Guardar algo no termina al guardarlo

Una idea puede aparecer en medio de otra tarea. Capturarla exige cambiar de contexto; recuperarla después exige recordar dónde quedó. La pregunta de diseño es **cómo capturar y recuperar algo sin crear otra interrupción**.

La investigación del Nido original aporta un antecedente sobre captura y recuperación. Sus entrevistas, cuestionario y pruebas pertenecen a otro producto y a otras versiones. Sus métricas no se trasladan a Notch ni se presentan como resultados de este rediseño.

## Cuatro señales y un contrapunto

La investigación secundaria revisó seis intervenciones públicas en seis hilos: cuatro testimonios principales, un contrapunto y un apoyo móvil. El registro del 22 de diciembre de 2026 conserva originales, contexto, procedencia de las fechas y límites. Las citas de esta tabla son **traducciones propias** y enlazan al mensaje original.

| Tema | Relato público | Pregunta que abre |
| --- | --- | --- |
| Interrupción | «No quiero estar alternando con Command + Tab todo el tiempo». [r/macapps, sobre tomar notas durante un webinar](https://www.reddit.com/r/macapps/comments/1eqffmf/note_taking_app_which_always_stays_on_the_top/). | ¿Puede la persona capturar y volver sin perder el contexto? |
| Dispersión | «Todo está mezclado y repartido entre chats y páginas». [r/ProductivityApps, sobre notas entre Notion y GPT](https://www.reddit.com/r/ProductivityApps/comments/1sd70ic/all_my_notes_are_so_scattered/). | ¿Una nueva entrada aclara el destino o añade otro lugar que recordar? |
| Recuperación | «Al final mis notas terminan enterradas inevitablemente». [r/ProductivityApps, sobre reencontrar notas](https://www.reddit.com/r/ProductivityApps/comments/1nbf1fp/comment/nd3ewia/). | ¿Se entiende dónde quedó una captura y se consigue recuperarla después? |
| Revisita | «La mayoría de lo que guardo tampoco vuelve a abrirse». [r/BookmarkManagers, sobre contenido guardado](https://www.reddit.com/r/BookmarkManagers/comments/1yl579f/comment/19u6xths8un9h/). | ¿Cuándo se necesita volver y qué avisos se consideran una interrupción? |

**También hay hábitos que funcionan.** «Solo me lleva un momento abrir Apple Notes», responde otra persona en [r/macapps](https://www.reddit.com/r/macapps/comments/1ulqo5f/comment/ov6g7p6/) —traducción propia—. Nido tendrá que demostrar su utilidad frente al método habitual de cada participante; otra superficie puede sobrar.

El apoyo adicional de [Obsidian Forum sobre captura rápida en móvil](https://forum.obsidian.md/t/a-workflow-to-quickly-capture-ideas-on-mobile/55207/15) aporta contexto sobre el esfuerzo previo a escribir. Es una petición móvil de 2024, no evidencia sobre un Mac o el notch.

La selección es exploratoria, en inglés y por conveniencia, sin contacto con los autores. No es representativa ni procede de participantes de Nido. Dos hilos tienen contexto promocional; se toman comentarios concretos de otras cuentas y se conserva ese sesgo. «Notas enterradas» describe una dificultad de recuperación percibida, no pérdida técnica de archivos. Estos relatos no prueban demanda, prevalencia ni eficacia de la solución.

Trazabilidad de las fuentes: [registro estructurado](research-community.json) y [notas de investigación](research-community.md).

## De las señales a las decisiones

- **Entrada intencional.** Un clic en el personaje abre el panel. Pasar por el borde superior o arrastrar contenido sobre el notch cerrado lo deja cerrado. Para soltar contenido hay que abrir primero Nido.
- **Revisión antes de guardar.** En voz, la persona ve y corrige el texto, el tipo —Nota, Tarea o Evento— y los datos detectados antes de confirmar. Las fechas se interpretan con reglas locales; la propuesta necesita revisión.
- **Un lugar reconocible.** Tareas, calendario, Bloc y lienzo mantienen una jerarquía compartida. Que una captura se guarde no demuestra que después pueda reencontrarse: esa parte queda en el protocolo de uso.

El recorrido de voz conserva sus estados reales: dictado, transcripción, propuesta, corrección y confirmación. Las capturas actuales usan Aura, el anillo de puntos con barras de audio, con una transcripción de ejemplo. No se inventan controles para la presentación.

El lienzo conserva rejilla, movimiento de objetos y zoom. La distinción entre Lienzo y Clips generó dudas durante la revisión interna y se mantiene como pregunta para otras personas. Su espacio de vídeo queda reservado para una grabación real posterior.

## Ajustar lo que molesta

Las siguientes decisiones proceden de Laura usando y revisando la app, **no de un estudio formal de usabilidad**.

| Observación | Respuesta de esta iteración |
| --- | --- |
| El panel se abría sin querer al rozar el notch. | Apertura mediante clic explícito en el personaje y recepción de arrastres solo con el panel abierto. [Nota del cambio](history.md). |
| Al pausar Foco seguía apareciendo el tiempo junto al notch y faltaba una acción para terminar. | La cápsula se muestra solo mientras corre. Pausar conserva la sesión; Reanudar la continúa; Parar vuelve a la duración elegida. |
| Los colores y algunos elementos se alejaban de la identidad buscada. | Conservar los tonos originales más suaves, SF Pro y el mismo grano fino algo más visible. |

## La misma familia, otra escala

La página 13 usa **SF Pro, fondo blanco roto y composición editorial** para dar espacio al relato y a los medios. Dentro de las capturas se conserva la paleta nativa de Nido; el fondo editorial no sustituye los colores de la app.

| Superficie nativa | Color |
| --- | --- |
| Tareas · menta | `#BECEC7` |
| Foco · lavanda | `#C6C1D2` |
| Bloc · arena | `#DED2C1` |
| Calendario · azul | `#C2CED8` |
| Tinta | `#2C302B` |

SF Pro organiza la lectura; Doto queda para cifras y acentos. El granulado mantiene su tamaño fino y usa opacidad **0,27**. La N compacta identifica el panel abierto y el personaje se conserva en reposo. Las opciones Negro y Cristal siguen disponibles; las capturas actuales usan Aura/Cristal.

Los estados también se expresan mediante texto y acciones. Esta coherencia visual es una decisión de diseño, no una certificación de contraste o accesibilidad de todo el recorrido.

## Una versión real, una hipótesis por comprobar

Se ha compilado la app nativa. En la revisión del Mac se comprobó que arrastrar por el notch lo mantiene cerrado y que un clic por coordenadas en el personaje abre el panel. En una revisión anterior del lienzo se conservó una imagen existente al comprobar zoom a 80%, 125% y 100%. Estos recorridos concretos no demuestran todos los estados ni la persistencia tras reiniciar.

La galería del repositorio reúne **14 renders nativos con datos ficticios**, incluidos el notch cerrado y Foco en marcha y pausado con un modelo efímero. Es una evidencia visual separada de las comprobaciones interactivas. Aura mantiene una fase animada variable y el cristal fuera de pantalla no reproduce el escritorio real. El [registro de validación](notch-validation.md) identifica la fuente y sus límites.

Queda pendiente comprobar la permanencia del panel abierto y el cierre fino con el puntero real, además de los recorridos completos de teclado, accesibilidad, integraciones y distintas pantallas. No se atribuye un fallo a una comprobación que aún no se ha completado.

La próxima ronda propuesta es con cinco personas que trabajen habitualmente en Mac: capturar durante otra tarea y regresar, corregir una fecha interpretada, recuperar una captura más tarde y comparar Nido con su método habitual. Se observarán descubribilidad, errores, recuperación e interrupciones, incluyendo teclado y una pantalla sin notch. **Todavía no hay resultados de ese estudio.**

La composición de la página se revisa antes de producir los vídeos de apertura, voz, lienzo y Foco. Los posters no sustituyen esas grabaciones ni demuestran fluidez de animación.

## Fuentes y alcance

- Los cinco relatos principales enlazados arriba y el apoyo móvil proceden del [registro de investigación secundaria](research-community.json). No son entrevistas ni pruebas de Nido Notch.
- La memoria original de Nido y la auditoría móvil son antecedentes del proyecto, no métricas de esta app.
- [Tema](../Sources/NidoNotch/Theme.swift), [controlador](../Sources/NidoNotch/NotchController.swift), [confirmación y guardado](../Sources/NidoNotch/Store.swift) y [voz](../Sources/NidoNotch/Voice.swift) fundamentan el alcance de la implementación. La lectura de código se distingue de una prueba de uso.
- El procesamiento local convive con integraciones de Apple y MCP; no hay sincronización implementada con el Nido móvil. [Permisos y privacidad](../README.md#privacidad).
- [Historial](history.md) y [registro de validación](notch-validation.md) documentan decisiones, comprobaciones y pendientes sin convertirlos en resultados con usuarios.
