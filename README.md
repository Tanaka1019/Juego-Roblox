# Juego-Roblox

Juego de Roblox empezado de cero. Por ahora tiene una sola pieza: **una espada de fantasía**
hecha solo con piezas de Roblox (sin mallas ni modelos subidos).

![Espada entera](docs/imagenes/espada-entera.png)

## La espada (`src/shared/Espada.lua`)
- **Hoja**: malla de triángulos de verdad (cada triángulo son dos `WedgePart`), con sección de
  rombo achatado: filo biselado claro a cada lado, caras de acero, acanaladura central oscura y
  punta en ojiva.
- **Guarda** dorada con brazos curvados hacia la hoja, remates en bola, gema azul engastada en
  cada cara y una lengüeta que sube por la hoja.
- **Puño** de cuero con tiras en diagonal y anillos dorados; **pomo** con gema.
- `Espada.Build()` devuelve un `Model` con `PrimaryPart` "Handle" (centro del puño) y todas las
  piezas soldadas a él. La hoja apunta hacia +Y. Unas 370 piezas, ~4,7 studs de largo.

| Guarda y puño | Hoja |
| --- | --- |
| ![](docs/imagenes/espada-guarda-y-puno.png) | ![](docs/imagenes/espada-hoja.png) |

## Cómo verla
1. `node herramientas/construir.js` genera `Juego.rbxlx` a partir de `src/`.
2. Abre `Juego.rbxlx` en Roblox Studio y pulsa **Play**: la espada flota y gira sobre un pedestal
   (`src/shared/Exposicion.lua`).

## Carpetas
- `src/shared` → `ReplicatedStorage.Shared` (módulos)
- `src/server/init.server.lua` → `ServerScriptService.Server`
- `src/client/init.client.lua` → `StarterPlayer.StarterPlayerScripts.Client` (aún no hay)
