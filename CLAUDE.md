# Aventura en Aurora (Roblox)

Juego de aventura tipo MMORPG para Roblox, para el dueño del repo y sus amigos. Todo el texto
del juego, los comentarios y la documentación van en **español**.

Lee también [CONTEXTO.md](CONTEXTO.md): historial, decisiones y forma de trabajar (rama + PR, Iván
fusiona; reconstruir el `.rbxlx`; imágenes aproximadas en `docs/imagenes`). Actualízalo al terminar
cada cambio grande.

## Cómo está hecho
- Proyecto **Rojo** (`default.project.json`). Código Luau en `src/`:
  - `src/shared` → `ReplicatedStorage.Shared` (`Config.lua`: datos de equilibrio, zonas, enemigos,
    recolección; `Items.lua`: catálogo de objetos, rarezas, tipos de arma, recetas y mejoras).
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
- El estado del jugador vive en `PlayerData.lua` (datos versión 2: `Inventory {id=n}`, `Equipped`
  por hueco, `Upgrades`, `Skills` con XP total) y se copia a Attributes del Player para la UI (las
  tablas van como JSON; el cliente las lee con `PlayerState.lua`). `Stats.lua` calcula daño, defensa,
  vida, velocidad, crítico... a partir del equipo y las mejoras temporales (`Buffs`).
- Sistemas: `Crafting.lua` (estaciones Forja/Cocina/Alquimia + mejoras), `Gathering.lua` (nodos con
  ProximityPrompt etiquetados `Recoleccion`, pesca con token, cofres), `Inventory.lua` (equipar).
- Para añadir un objeto: usa los ayudantes de `Items.lua`; el test rápido de referencias
  (drops, recetas, tienda) conviene repetirlo tras cambiar ids.
- Más sistemas: `Party.lua` (grupos; `Party.Nearby` reparte recompensas en `Enemies.giveRewards`),
  `Pets.lua` (huevos; las mascotas son objetos del hueco `Pet` y el cliente las dibuja con su `Look`),
  `Achievements.lua` (contadores `data.Counters` con `Achievements.Add`, títulos, cartel sobre la
  cabeza, recompensa diaria), `Events.lua` (lluvia de estrellas). Élites en `Enemies.spawnEnemy`.
  Las habilidades E por tipo de arma están en `Combat.lua` (`Abilities`) e `Items.Abilities`.
- Interfaz: todo el estilo sale de `src/client/UI.lua` (colores `UI.Colors`, fuentes `UI.Fonts`,
  `UI.window`, `UI.panel`, `UI.parchment`, `UI.button`, `UI.tabs`, `UI.itemSlot`). Úsalo en ventanas nuevas.
- El servidor valida todo lo que llega por RemoteEvents (distancia al NPC, nivel, oro, cooldowns).

## Comandos
- Construir el lugar: `rojo build default.project.json -o AventuraEnAurora.rbxlx`
  (el `.rbxlx` se sube al repo para que se pueda abrir en Studio sin instalar nada).
- Comprobar sintaxis: `luau-compile` sobre cada archivo de `src/`.

## Al cambiar cosas
- Reconstruye y sube también `AventuraEnAurora.rbxlx`.
- Actualiza `README.md` si cambian controles, zonas o cómo se abre el juego.
