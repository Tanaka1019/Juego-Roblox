# Contexto del proyecto: Aventura en Aurora

Este archivo resume **todo lo que se ha hecho y por qué**, para poder seguir el proyecto más
adelante (con Claude Code o con cualquier otra persona) aunque se pierda la conversación original.
Para jugar y abrir el juego, mira el [README](README.md). Para detalles técnicos rápidos, mira
[CLAUDE.md](CLAUDE.md).

## Qué es y para quién

- Juego de **Roblox** de **aventura tipo MMORPG**, hecho para Iván (dueño del repositorio) y sus
  amigos. Se puede jugar **solo o con amigos** en el mismo servidor.
- Todo (textos del juego, comentarios del código y documentación) va en **español**.
- Iván tiene Roblox Studio en su PC, pero no siempre está en él. Por eso cada cambio deja listo el
  archivo **`AventuraEnAurora.rbxlx`**, que se abre directamente en Studio sin instalar nada.

## Cómo se trabaja en este repositorio

- El código es un proyecto **Rojo** (`default.project.json` + carpeta `src/`). El mapa entero se
  genera por código al arrancar el servidor; el `.rbxlx` solo lleva los scripts.
- Tras cualquier cambio: comprobar con `luau-compile`, reconstruir el `.rbxlx` con
  `rojo build default.project.json -o AventuraEnAurora.rbxlx` y subirlo también.
- Forma de subir cambios que eligió Iván: **rama + Pull Request, y él fusiona**. Todo lo hecho hasta
  ahora está en la rama `primera-version` (PR #1). **Hasta que fusiones el PR, `main` no tiene
  estos cambios**: si alguien clona el repo, que use la rama `primera-version` o fusiona antes.
- Aquí no se puede ejecutar Roblox, así que nada se ha probado dentro del juego real. El código se
  revisa con el compilador de Luau y un test de referencias de objetos. Para enseñar cómo queda se
  hicieron **imágenes aproximadas** (recreaciones, no capturas) en [`docs/imagenes`](docs/imagenes).

## Historial (lo que se ha hecho, en orden)

1. **Primera versión** — 4 zonas (Villa Aurora, Pradera Esmeralda, Bosque Sombrío, Ruinas
   Olvidadas) y la Guarida del Golem con su jefe. 5 misiones de historia y cacerías que se repiten,
   tienda de Bruno, habilidad con E, poción con R y guardado automático (DataStore).
2. **Gráficos mucho mejores** — iluminación Future, ciclo de día y noche, ambiente distinto por zona
   (niebla, partículas), mundo detallado (colinas, lago, molino, mercado, ruinas), enemigos con
   animaciones y efectos de combate.
3. **Objetos, forja y oficios** — más de 100 objetos en 5 rarezas, 7 tipos de arma que atacan de
   forma distinta, armaduras pesadas y ligeras, anillos y amuletos. Forja (fabricar y mejorar de +1
   a +5), cocina y alquimia con mejoras temporales. Oficios que suben de nivel: minería, tala,
   herboristería, pesca, herrería, cocina y alquimia. Recolección en el mapa, pesca, cofres del
   tesoro, jabalíes, esquiva con Q, mochila con B y vender en la tienda.
4. **Arreglos de la revisión automática del PR** — el golpe ya no alcanza a enemigos a tu espalda,
   aviso de habilidad al subir varios niveles, carga de datos sin duplicados.
5. **Interfaz de fantasía** — ventanas de madera con bordes dorados y cinta de título, pergamino
   para misión y diálogos, medallón de nivel, barra de acciones con teclas y animaciones. Todo el
   estilo sale de `src/client/UI.lua`.
6. **Más cosas que hacer, solo y con amigos** — habilidad E distinta para cada tipo de arma, grupos
   con la G (compartís experiencia, oro, botín y misiones), 10 mascotas que salen de huevos,
   enemigos élite dorados, evento de lluvia de estrellas, 19 logros con títulos sobre la cabeza y
   recompensa diaria.
7. **Mundo rehecho para que no parezca de piezas** (rama `graficos-mejorados`) — terreno generado
   con ruido (colinas, montañas nevadas en el borde, lago con playa, caminos de tierra, plaza de losas),
   robles con tronco y ramas, pinos de cono, rocas de terreno, casas de dos pisos con entramado y tejas,
   herrería con forja de piedra, molino de piedra con aspas de celosía, puestos de mercado y pozo,
   NPC con cuerpo R15 animado, columnas de tambores en las ruinas y pilares de sillería en la guarida.
   Las piezas de vegetación están en `Props.lua` y la recolección las usa también.
   `DevTools.lua` (solo en Studio): muestra los errores en pantalla y hace un recorrido de cámara
   (F7 siguiente vista, F8 recorrido automático, F6 cámara normal) para revisar el mapa rápido.
   En Studio también monta una vitrina flotante (y = 400) con armas, armaduras en maniquíes y enemigos.
8. **Armas, armaduras y animales nuevos** — armas con hoja, filo, guarda, empuñadura forrada y pomo
   (las de rareza alta llevan oro y gema), yelmo con cresta, capucha, peto con hombreras de láminas,
   túnica con esclavina, y lobo y jabalí redondeados con pelo.
9. **Interfaz estilo Sword Art Online y animaciones** — paneles blancos translúcidos con línea
   naranja, títulos en Michroma, barra de vida fina por segmentos (verde → amarillo → rojo), botones
   de acción redondos y avisos en tiras blancas (todo en `UI.lua` y `Hud.lua`). Se oculta la
   mochila de Roblox y el arma se equipa sola. El juego usa avatares R15 (`default.project.json`).
   `Animations.lua` (servidor) cambia las animaciones de estar quieto, andar, correr y saltar por las
   de paquetes de Roblox. `CharacterAnimator.lua` (cliente) pone la pose de guardia según el arma y
   anima los golpes (tajo de espada, golpe a dos manos, estocada, arco, hechizo, giro de habilidad,
   esquiva). El servidor avisa con los atributos `SwingType` y `Swing` (`Combat.Swing`).
   Suma su giro al `Transform` de cada articulación en `PreSimulation` (después de las animaciones de
   Roblox); vale para Motor6D y para las articulaciones nuevas (AnimationConstraint). X positivo en
   el hombro levanta el brazo e inclina la hoja hacia atrás. NPC con pelo de
   catálogo y la Capitana Elara con coraza redondeada. En DevTools, F4 recorre solo las vistas del
   jugador (guardia, golpes, correr, saltar).
10. **Enemigos y NPC redondeados** — esqueleto de huesos redondos (costillas en aro, cráneo con
    pómulos, yelmo con cuernos, escudo redondo), Golem de rocas apiladas con nudillos y musgo, patas
    redondas en lobo y jabalí. Barras de vida de enemigos al estilo SAO (rombo encima, barra fina por
    segmentos que pasa de verde a rojo) y carteles de NPC con rombo verde. Los NPC esconden las piezas
    de bloque del R15 y llevan encima elipsoides soldados que siguen a la animación; Elara tiene
    melena larga propia, falda y peto. Los NPC se colocan sobre el terreno real con un rayo (la plaza
    está más alta que y=0 y antes quedaban enterrados hasta la cintura).
11. **Ventanas revisadas** — DevTools abre mochila, tienda, forja, grupo y diálogo (vistas "Ventana:"
    con F4). `UI.onLight` oscurece los colores de rareza claros para que se lean en los paneles
    blancos. Los emojis de Unicode 13 o más nuevos (varita, tronco, roca, arándanos, nido) no salen en
    Roblox y se cambiaron por otros.

12. **Combate y movimiento nuevos** — 35 animaciones de cuerpo entero hechas con fotogramas
    clave en `AnimData.lua` (generado con una herramienta de poses en Python que calcula el giro
    de muñeca para que la hoja apunte donde toca). Cada arma tiene guardia propia y combo:
    espada de 4 golpes (tajo horizontal, corte ascendente, tajo vertical con paso y estocada
    final), hacha y martillo pesados a dos manos, lanza con estocadas, daga rápida, arco y báculo.
    Cada técnica E tiene su animación con carga brillante del color del arma (la espada gira 360°).
    El golpe del jugador empieza al hacer clic (sin esperar al servidor), encara al enemigo más
    cercano, da un pequeño paso y se congela un instante al acertar (parada de impacto). La estela
    del arma solo sale mientras corta. Al recibir daño el cuerpo se encoge; al correr se inclina.
    Shift para correr (cámara más abierta). El servidor lleva el paso del combo (atributo `Combo`)
    y el último golpe hace ×1,5 (`Items.ComboLength`, `ComboWindow`, `ComboFinisher`).
    Interfaz: barra del objetivo arriba (nombre, nivel y vida que lee el atributo `HpFrac` del
    enemigo), barra grande de jefe, contador de golpes seguidos, rombos del combo, rastro de daño
    en tu vida, efecto de subir de nivel, ventanas que entran deslizando y sonidos de interfaz.

## Mapa del código

| Carpeta / archivo | Qué hace |
| --- | --- |
| `src/shared/Config.lua` | Números del juego: niveles, enemigos, zonas, misiones, recolección, cofres, logros, recompensa diaria, élites, estrellas, grupos |
| `src/shared/Items.lua` | Todos los objetos, mascotas, huevos, recetas, habilidades de arma y mejoras |
| `src/server/World.lua` | Construye el terreno, el mapa, NPCs, estaciones y luces |
| `src/server/Props.lua` | Árboles, pinos, arbustos y rocas (los usan World y Gathering) |
| `src/server/DevTools.lua`, `src/client/DevTools.lua` | Solo en Studio: errores en pantalla y recorrido de cámara F6/F7/F8 |
| `src/server/PlayerData.lua` | Datos de cada jugador y guardado (versión 2, migra la versión 1) |
| `src/server/Stats.lua` | Daño, defensa, vida, velocidad, crítico... a partir del equipo |
| `src/server/Combat.lua` | Armas, ataques, habilidades E, comida, pociones y esquiva |
| `src/server/Enemies.lua` | Enemigos, IA, jefe, élites y reparto de recompensas |
| `src/server/Inventory.lua` | Equipar objetos y verlos sobre el personaje |
| `src/server/Crafting.lua` | Forja, cocina, alquimia y mejoras |
| `src/server/Gathering.lua` | Recolección, pesca y cofres |
| `src/server/Quests.lua`, `Shop.lua` | Misiones y tienda |
| `src/server/Party.lua` | Grupos de amigos |
| `src/server/Pets.lua` | Abrir huevos de mascota |
| `src/server/Achievements.lua` | Logros, títulos, cartel sobre la cabeza y recompensa diaria |
| `src/server/Events.lua` | Lluvia de estrellas |
| `src/server/Animations.lua` | Animaciones de andar, correr y saltar del personaje |
| `src/client/CharacterAnimator.lua`, `AnimData.lua` | Guardia, combos, técnicas, esquiva y reacción al daño (fotogramas clave) |
| `src/client/CombatHud.lua`, `Sprint.lua` | Barra del objetivo y del jefe, contador de golpes, subir de nivel; correr con Shift |
| `src/client/*` | Interfaz (HUD, mochila, tienda, forja, grupo, diálogos, pesca), efectos, ambiente, animación de enemigos y mascotas |

## Ideas para seguir

- Probado en Studio el 18/12/2026: arranca sin errores (solo el aviso de DataStore por no estar publicado).
- Pendiente de lo visual: los robles se ven algo redondos.
- Sonidos y música (hay que elegir los audios en la Caja de herramientas de Studio y poner sus ids).
- Nuevas zonas y jefes, mazmorras para el grupo, comercio entre jugadores, monturas.
