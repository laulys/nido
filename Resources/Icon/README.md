# Icono de Nido

El icono usa el mismo `BirdIcon` que dibuja el muñequito del notch: silueta continua, cara en carbón y cuerpo blanco roto con su grano fino. Las curvas comparten tangente en sus uniones y la punta y la boca tienen un remate suave. El fondo usa `Theme.ink` (`#2C302B`) y el personaje `Theme.textInverse` (`#E2E5DB`).

- `nido-1024.png`: icono con margen y esquinas transparentes, utilizado en el README.
- `nido-1024-fullbleed.png`: versión cuadrada sin margen exterior.
- `../Nido.icns`: recurso de macOS con las diez representaciones de 16 a 1024 píxeles. `Info.plist` y el script de compilación utilizan este archivo.

Para regenerar todos los recursos a partir de las vistas nativas:

```bash
scripts/render-app-icon.sh
```

El script compila y exporta los recursos. No instala ni abre el panel de Nido y no accede a las notas o integraciones del usuario. La composición está en `Sources/NidoNotch/Views/AppIcon.swift`; el personaje compartido, en `BirdEyes.swift`.
