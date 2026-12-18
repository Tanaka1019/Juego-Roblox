# Aventura en Aurora

Un juego de aventura tipo MMORPG para Roblox. Se puede jugar solo o con amigos.

Explora el mundo de Aurora, sube de nivel derrotando monstruos, completa las misiones de la
Capitana Elara, mejora tu equipo en la tienda de Bruno el Herrero y derrota al **Golem Antiguo**.

## Cómo abrirlo en Roblox Studio (lo más fácil)

1. Descarga el archivo **`AventuraEnAurora.rbxlx`** de este repositorio
   (ábrelo en GitHub y pulsa el botón de descarga, "Download raw file").
2. Abre **Roblox Studio** → **Archivo → Abrir desde archivo** (File → Open from File) y elige el archivo.
3. Pulsa **Play** (F5) para probarlo. El mapa se construye solo al empezar, así que en el editor
   verás el mundo vacío hasta que le des a Play.

## Jugar con amigos

1. En Studio: **Archivo → Publicar en Roblox** (File → Publish to Roblox) y crea un juego nuevo.
2. En **Configuración del juego** (Game Settings):
   - **Permisos / Permissions**: ponlo en *Público* o *Solo amigos* para que tus amigos entren.
   - **Seguridad / Security**: activa **Enable Studio Access to API Services** para que el progreso
     se guarde también cuando pruebas en Studio.
3. Comparte el enlace del juego con tus amigos. Cuando juegan juntos, **todos los que golpean a un
   enemigo reciben la experiencia, el oro y el progreso de misión** al derrotarlo.

> Si el juego no está publicado, se puede jugar igual, pero el progreso no se guarda (sale un aviso).

## Controles

| Tecla | Acción |
| --- | --- |
| Clic izquierdo | Atacar con la espada |
| **E** | Golpe giratorio (se desbloquea en el nivel 3) |
| **R** | Beber poción de vida |
| **F** | Hablar con los personajes (misiones y tienda) |
| Esc | Cerrar ventanas |

En móvil hay botones en pantalla para la habilidad y la poción.

## El mundo

| Zona | Dónde | Enemigos |
| --- | --- | --- |
| Villa Aurora | Centro (zona segura) | Ninguno. Aquí están la Capitana Elara y Bruno el Herrero |
| Pradera Esmeralda | Este | Slimes (nivel 1) y el Slime Rey (nivel 3) |
| Bosque Sombrío | Norte | Lobos sombríos (nivel 5) |
| Ruinas Olvidadas | Oeste | Esqueletos (nivel 8) |
| Guarida del Golem | Noroeste, pasando las ruinas | **Jefe: Golem Antiguo** (nivel 12). ¡Aléjate del círculo rojo! |

Hay 5 misiones de historia y, al terminarlas, cacerías que se repiten. En la tienda hay 4 espadas,
3 armaduras y pociones.

## Cambiar cosas del juego

Casi todos los números (vida y daño de los enemigos, precios, XP, misiones, zonas) están en
**`src/shared/Config.lua`**. Cambia un valor, vuelve a construir el archivo y pruébalo.

## Estructura del código (Rojo)

```
src/
  shared/Config.lua       datos del juego (ReplicatedStorage.Shared)
  server/                 scripts del servidor (ServerScriptService.Server)
    init.server.lua       arranque
    World.lua             construye el mapa, NPCs y la iluminación
    PlayerData.lua        nivel, oro, objetos y guardado (DataStore)
    Enemies.lua           enemigos, IA y jefe
    Combat.lua            espada, habilidad y pociones
    Quests.lua            misiones
    Shop.lua              tienda
    Remotes.lua           comunicación servidor ↔ cliente
  client/                 interfaz (StarterPlayerScripts.Client)
```

Para volver a generar `AventuraEnAurora.rbxlx` después de cambiar el código, instala
[Rojo](https://rojo.space) (o usa `rokit install`) y ejecuta:

```
rojo build default.project.json -o AventuraEnAurora.rbxlx
```

También puedes usar `rojo serve` con el plugin de Rojo en Studio para ver los cambios en directo.
