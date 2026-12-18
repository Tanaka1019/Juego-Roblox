# Aventura en Aurora

> Historial completo y contexto del proyecto en **[CONTEXTO.md](CONTEXTO.md)**.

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
| Clic izquierdo | Atacar con el arma que lleves. Pulsando a buen ritmo encadenas un combo (la espada tiene 4 golpes) y el último hace un 50 % más de daño |
| **Shift** (mantener) | Correr más rápido |
| **E** | Habilidad especial de tu arma (se desbloquea en el nivel 3; cada tipo de arma tiene la suya) |
| **R** | Beber la mejor poción de vida que tengas |
| **Q** | Esquivar (un salto rápido; durante un instante no te hacen daño) |
| **B** | Abrir la mochila (equipo, materiales, comida, tu personaje y logros) |
| **G** | Grupo: invitar amigos y ver a tu grupo |
| **F** | Hablar, recoger materiales, pescar, abrir cofres y usar la forja, la cocina o la alquimia |
| Esc | Cerrar ventanas |

En móvil hay botones en pantalla para la mochila, la esquiva, la habilidad, la poción y el grupo.

## El mundo

| Zona | Dónde | Enemigos |
| --- | --- | --- |
| Villa Aurora | Centro (zona segura) | Ninguno. Aquí están la Capitana Elara y Bruno el Herrero |
| Pradera Esmeralda | Este | Slimes (nivel 1) y el Slime Rey (nivel 3) |
| Bosque Sombrío | Norte | Lobos sombríos (nivel 5) |
| Ruinas Olvidadas | Oeste | Esqueletos (nivel 8) |
| Guarida del Golem | Noroeste, pasando las ruinas | **Jefe: Golem Antiguo** (nivel 12). ¡Aléjate del círculo rojo! |

Hay 5 misiones de historia y, al terminarlas, cacerías que se repiten. En la pradera también hay
**jabalíes** que dan cuero y carne.

## Objetos, forja y oficios

- **Más de 100 objetos** con 5 rarezas (común, poco común, raro, épico y legendario): 7 tipos de
  arma (espada, hacha, lanza, martillo, daga, arco y báculo), cada uno con su forma de atacar
  (el arco dispara flechas, el báculo orbes que explotan, el martillo hace onda expansiva...), en
  5 materiales: cobre, hierro, cristal, obsidiana y aurora. Además hay armas únicas que sueltan los
  jefes, armaduras pesadas y ligeras (casco, coraza, capucha y túnica), anillos y amuletos.
- **Recolección**: pica rocas y vetas (cobre, hierro, cristal, obsidiana), tala árboles y recoge
  hierbas, setas y flores arcanas. Cada oficio sube de nivel (hasta 20): recoges más rápido, a veces
  sacas el doble y desbloqueas materiales mejores.
- **Pesca** en el Lago Espejo: lanza con F y, cuando salga **¡TIRA!**, pulsa rápido.
- **Forja** (en la herrería de Bruno): fabrica armas, armaduras y joyas con materiales, y **mejora**
  lo que llevas puesto de +1 a +5.
- **Cocina**: platos que curan y dan mejoras temporales (más daño, defensa, velocidad, vida...).
- **Alquimia**: pociones de vida y elixires con efectos fuertes.
- **Cofres del tesoro** repartidos por el mapa (se rellenan cada 5 minutos).
- **Tienda de Bruno**: compra lo básico y vende lo que te sobre.
- Los enemigos sueltan materiales y, con suerte, objetos raros.

## Jugar con amigos, mascotas y más

- **Habilidades por arma (tecla E)**: Golpe giratorio (espada), Tajo devastador (hacha), Embestida
  (lanza), Terremoto que aturde (martillo), Danza de sombras (daga), Lluvia de flechas (arco) y
  Meteoro (báculo).
- **Grupos (tecla G)**: invita a tus amigos. Si estáis cerca compartís experiencia, oro, botín y
  misiones, y cada compañero da +10 % de experiencia. Verás su vida a la izquierda.
- **Mascotas**: 10 mascotas que te siguen y dan ventajas (más daño, vida, experiencia...). Salen de
  huevos: el moteado se compra a Bruno; el brillante y el de dragón caen de élites, cofres, estrellas
  y del Golem. Se abren desde la mochila con una animación.
- **Enemigos élite**: a veces aparece uno dorado y más grande: más fuerte, pero da el triple.
- **Lluvia de estrellas**: cada 7 minutos cae una estrella en una zona. Todos pueden ir a extraer
  fragmentos de aurora, oro y experiencia.
- **Logros y títulos**: 19 logros con premios. Cada uno desbloquea un título que se ve sobre tu
  cabeza junto a tu nombre y nivel.
- **Recompensa diaria**: entra cada día seguido para premios cada vez mejores (el día 7, un huevo).

## Gráficos y efectos

- **Iluminación "Future"** de Roblox (sombras y luces reales), nubes, rayos de sol, estrellas de noche
  y ciclo de día y noche de 20 minutos.
- **Cada zona tiene su ambiente**: niebla verde y hojas que caen en el bosque, polvo violeta en las
  ruinas, ascuas y luz roja en la guarida del Golem, polen en la pradera.
- **Mundo detallado**: terreno con colinas y montañas nevadas, lago con playa y muelle, caminos de
  tierra, árboles y pinos de verdad, casas de entramado con tejas, molino de piedra que gira, mercado,
  pozo, herrería con forja, templo en ruinas con columnas, cristales mágicos y grietas de lava.
- **Enemigos animados**: andan moviendo las patas, mueven la cola, respiran, atacan con la espada
  y explotan en partículas al morir. El Golem levanta los brazos antes de golpear el suelo.
- **Interfaz al estilo Sword Art Online**: paneles blancos translúcidos con línea naranja, barra de
  vida fina por segmentos que pasa de verde a amarillo y rojo, botones de acción redondos con su tecla
  y avisos que aparecen en tiras blancas.
- **Animaciones del personaje**: andar, correr y saltar nuevos, pose de guardia según el arma y
  golpes animados (tajo de espada, golpe a dos manos con hacha o martillo, estocada de lanza, arco,
  hechizo, giro de la habilidad y esquiva).
- **Combate con efectos**: estela en la espada, chispas al golpear, críticos dorados y temblor de cámara.

> En Roblox Studio, al darle a Play: **F7** cambia de vista, **F8** hace un recorrido por el mapa, **F4** enseña
> solo las animaciones del personaje y
> **F6** vuelve a la cámara normal. Los errores salen escritos arriba a la izquierda.

> Para que se vea lo mejor posible, en Roblox pon **Calidad gráfica** al máximo
> (menú de Roblox → Configuración → Modo gráfico: Manual → barra al máximo).

## Cambiar cosas del juego

Casi todos los números (vida y daño de los enemigos, XP, misiones, zonas, puntos de recolección,
cofres) están en **`src/shared/Config.lua`**, y los objetos, precios y recetas en
**`src/shared/Items.lua`**. Cambia un valor, vuelve a construir el archivo y pruébalo.

## Estructura del código (Rojo)

```
src/
  shared/Config.lua       datos del juego (ReplicatedStorage.Shared)
  shared/Items.lua        todos los objetos y recetas
  server/                 scripts del servidor (ServerScriptService.Server)
    init.server.lua       arranque
    World.lua             construye el mapa, NPCs y la iluminación
    PlayerData.lua        nivel, oro, objetos y guardado (DataStore)
    Enemies.lua           enemigos, IA y jefe
    Combat.lua            armas, proyectiles, habilidad, comida, pociones y esquiva
    Stats.lua             estadísticas del jugador y mejoras temporales
    Inventory.lua         equipar objetos y verlos en el personaje
    Crafting.lua          forja, cocina, alquimia y mejoras +1..+5
    Gathering.lua         recolección, pesca y cofres
    Quests.lua            misiones
    Party.lua             grupos de amigos
    Pets.lua              abrir huevos de mascota
    Achievements.lua      logros, títulos, cartel sobre la cabeza y recompensa diaria
    Events.lua            lluvia de estrellas
    Shop.lua              tienda (comprar y vender)
    Remotes.lua           comunicación servidor ↔ cliente
  client/                 interfaz y efectos (StarterPlayerScripts.Client)
    Hud.lua, ShopUI.lua, DialogUI.lua   interfaz
    InventoryUI.lua       mochila
    CraftUI.lua           ventanas de forja, cocina y alquimia
    GatherUI.lua          tiempos de recolección y pesca
    PlayerState.lua       lee los datos del jugador para la interfaz
    PartyUI.lua           ventana de grupo e invitaciones
    Pets.lua              dibuja las mascotas y la animación del huevo
    Ambience.lua          ambiente por zona, partículas, temblor de cámara
    EnemyAnimator.lua     animaciones de los enemigos
    Effects.lua           números de daño, chispas, flechas, orbes y destellos
```

Para volver a generar `AventuraEnAurora.rbxlx` después de cambiar el código, instala
[Rojo](https://rojo.space) (o usa `rokit install`) y ejecuta:

```
rojo build default.project.json -o AventuraEnAurora.rbxlx
```

También puedes usar `rojo serve` con el plugin de Rojo en Studio para ver los cambios en directo.
