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

## Gráficos y efectos

- **Iluminación "Future"** de Roblox (sombras y luces reales), nubes, rayos de sol, estrellas de noche
  y ciclo de día y noche de 20 minutos.
- **Cada zona tiene su ambiente**: niebla verde y hojas que caen en el bosque, polvo violeta en las
  ruinas, ascuas y luz roja en la guarida del Golem, polen en la pradera.
- **Mundo detallado**: colinas, lago con muelle, molino que gira, mercado, herrería con forja,
  fuente con chorro de agua, templo en ruinas con estatua, cristales mágicos y grietas de lava.
- **Enemigos animados**: andan moviendo las patas, mueven la cola, respiran, atacan con la espada
  y explotan en partículas al morir. El Golem levanta los brazos antes de golpear el suelo.
- **Combate con efectos**: estela en la espada, chispas al golpear, críticos dorados y temblor de cámara.

> Para que se vea lo mejor posible, en Roblox pon **Calidad gráfica** al máximo
> (menú de Roblox → Configuración → Modo gráfico: Manual → barra al máximo).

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
  client/                 interfaz y efectos (StarterPlayerScripts.Client)
    Hud.lua, ShopUI.lua, DialogUI.lua   interfaz
    Ambience.lua          ambiente por zona, partículas, temblor de cámara
    EnemyAnimator.lua     animaciones de los enemigos
    Effects.lua           números de daño y chispas
```

Para volver a generar `AventuraEnAurora.rbxlx` después de cambiar el código, instala
[Rojo](https://rojo.space) (o usa `rokit install`) y ejecuta:

```
rojo build default.project.json -o AventuraEnAurora.rbxlx
```

También puedes usar `rojo serve` con el plugin de Rojo en Studio para ver los cambios en directo.
