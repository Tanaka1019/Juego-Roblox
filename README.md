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

## La pelea (estilo vídeos de batallas de Roblox)

Una escena de unos 18 segundos entre dos muñecos R6 del propio Roblox sobre la baseplate: el negro con la espada Carmesí (dentada, negra y roja) y el blanco con la espada de Aurora.

- `Muneco.lua`: personaje R6 animado por código. La espada se coloca diciendo dónde va la mano y hacia dónde apunta la hoja; el brazo apunta solo a la mano y el canto mira hacia delante.
- `Guion.lua`: posturas, fotogramas clave, efectos, cámara con cortes y cámara lenta.
- `Combate.lua`: reproduce el guion con una física propia. En cada fotograma separa los cuerpos si se tocan, y en los choques mantiene las hojas en contacto, cruzadas en X: quien ataca se adapta al bloqueo. Las hojas nunca atraviesan cuerpos: se desvían lo mínimo, y en un golpe solo pueden entrar un poco, lo que es el corte. Las espadas giran con interpolación esférica, sin saltos. `Combate.Revisar()` recorre la escena a 60 fps buscando cuerpos que se tocan, hojas que se cruzan fuera de un choque, choques sin contacto, hojas dentro de cuerpos y giros bruscos.
- `Impactos.lua`: trozos que saltan, cráteres, fantasmas en los dash, tajos en media luna, cadenas, pinchos y rocas flotando.
- `EspadaCarmesi.lua`: la espada dentada.
- Efectos de pantalla: rayas de glitch, fotogramas de impacto en blanco y negro, destellos, temblor y desenfoque, y el "dominio" que vuelve el mundo rojo.

Al darle a Play en Studio la pelea se repite en bucle.
