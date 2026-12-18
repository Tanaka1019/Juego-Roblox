# Aventura en Aurora (Roblox)

Juego de aventura tipo MMORPG para Roblox, para el dueño del repo y sus amigos. Todo el texto
del juego, los comentarios y la documentación van en **español**.

## Cómo está hecho
- Proyecto **Rojo** (`default.project.json`). Código Luau en `src/`:
  - `src/shared` → `ReplicatedStorage.Shared` (`Config.lua`: todos los datos de equilibrio).
  - `src/server` → `ServerScriptService.Server` (Script `init.server.lua` + ModuleScripts).
  - `src/client` → `StarterPlayer.StarterPlayerScripts.Client` (LocalScript + módulos de UI).
- El mapa (terreno, casas, NPCs, luces) se genera por código en `World.lua` al arrancar el
  servidor; el `.rbxlx` solo contiene los scripts.
- Enemigos: piezas ancladas movidas por el servidor en `Enemies.lua` (sin Humanoid). Las piezas
  van unidas con `Weld`; las que tienen el atributo `Anim` (LegA, ArmAttack, Tail, Squash, Pulse...)
  las anima el cliente en `EnemyAnimator.lua`. El servidor avisa con atributos `AttackAt`, `SlamAt`
  y `Dead` en el modelo.
- Ambiente visual en el cliente (`Ambience.lua`): niebla y tono por zona, partículas alrededor de la
  cámara, temblor de cámara y animación de piezas con las etiquetas `Girar`, `Flotar` y `GirarModelo`.
- Iluminación `Future` y hierba del terreno se activan en `default.project.json` (no se pueden poner
  por script).
- El estado del jugador vive en `PlayerData.lua` y se copia a Attributes del Player para la UI.
- El servidor valida todo lo que llega por RemoteEvents (distancia al NPC, nivel, oro, cooldowns).

## Comandos
- Construir el lugar: `rojo build default.project.json -o AventuraEnAurora.rbxlx`
  (el `.rbxlx` se sube al repo para que se pueda abrir en Studio sin instalar nada).
- Comprobar sintaxis: `luau-compile` sobre cada archivo de `src/`.

## Al cambiar cosas
- Reconstruye y sube también `AventuraEnAurora.rbxlx`.
- Actualiza `README.md` si cambian controles, zonas o cómo se abre el juego.
