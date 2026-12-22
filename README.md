# Juego-Roblox

Juego de Roblox empezado de cero. Por ahora tiene **dos espadas** hechas solo con piezas de
Roblox (sin mallas ni modelos subidos), expuestas en una sala.

![Las dos espadas](docs/imagenes/las-dos-espadas.png)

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

## Espada del Eclipse (`src/shared/EspadaEclipse.lua`)
Espadón negro con aspecto de arma legendaria:
- Hoja negra ancha que se ensancha hacia la punta, filo de acero oscuro y **núcleo rojo
  incandescente** a lo largo de la acanaladura.
- **Púas en garfio** en los dos filos, cerca de la guarda.
- Guarda con **cuernos** curvados hacia arriba, púas granate hacia abajo y un **ojo rojo** de pupila
  rasgada en cada cara.
- Puño granate con tiras negras, virolas con anillo incandescente y **pomo con cuatro pinchos**.
- **Aura** de brasas que suben y humo oscuro, y luz roja.

| Eclipse entera | Guarda y púas |
| --- | --- |
| ![](docs/imagenes/eclipse-entera.png) | ![](docs/imagenes/eclipse-guarda.png) |

## Forja (`src/shared/Forja.lua`)
Piezas comunes para hacer armas: triángulos y pirámides con `WedgePart`, hojas a partir de
secciones, elipsoides, cilindros, tubos curvos, anillos y el `Handle` con todo soldado.

## Cómo verla
1. `node herramientas/construir.js` genera `Juego.rbxlx` a partir de `src/`.
2. Abre `Juego.rbxlx` en Roblox Studio y pulsa **Play**: la espada flota y gira sobre un pedestal
   (`src/shared/Exposicion.lua`).

## Carpetas
- `src/shared` → `ReplicatedStorage.Shared` (módulos)
- `src/server/init.server.lua` → `ServerScriptService.Server`
- `src/client/init.client.lua` → `StarterPlayer.StarterPlayerScripts.Client` (aún no hay)

## La pelea: Aurora contra Eclipse

Una escena coreografiada de unos 25 segundos entre dos caballeros, cada uno con una de las espadas:

- `Luchador.lua`: esqueleto propio (huesos anclados que se mueven con `BulkMoveTo`), armaduras, capa que ondea según la velocidad, piernas con IK de dos huesos.
- `Coreografia.lua`: poses, posturas, fotogramas clave de cada caballero, efectos en el tiempo, cámara y tramos de cámara lenta.
- `Pelea.lua`: arena, reproducción, ajuste automático para que las hojas se toquen de verdad en cada choque, cámara de cine con temblor, franjas negras y títulos.
- `Efectos.lua`: chispas, destellos, polvo, carga de energía, onda cortante y estelas.

Al darle a Play en Studio la pelea se repite en bucle.
