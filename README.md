# Juego-Roblox

Juego de Roblox empezado de cero: espadas, una pelea entre dos muñecos y una habilidad con la
katana. Las tres espadas de la pelea y la habilidad (Aurora, Carmesí y la katana Getsuei) están
**modeladas en Blender** por código; la del Eclipse sigue hecha con piezas de Roblox.

## Modelos de Blender (`herramientas/blender`)
- `katana.py`, `espada.py` y `carmesi.py` modelan cada espada con `bpy`/`bmesh` (hojas por
  secciones con aristas vivas, tubos, tornos, gemas talladas, calados con booleanas, colores por
  vértice) y `piezas.py` tiene las piezas comunes. Uso:
  `blender --background --factory-startup --python katana.py -- src/shared/MallaKatana.lua [render.png]`
  (con `render.png` también saca unas vistas en Eevee para revisarla).
- `exportar.py` guarda cada modelo como `src/shared/Malla<Nombre>.lua`: las piezas con su
  material de Roblox, y la geometría en binario (base64) repartida en `Malla<Nombre>_1.._N`,
  porque cada script de Roblox tiene un tamaño máximo.
- `src/shared/Malla.lua` la reconstruye en el juego. Si la pieza está subida a Roblox
  (`MallaIds.lua`) la carga por su id; si no, la crea con `EditableMesh` (solo funciona en el
  servidor o en Studio). Si no puede ninguna de las dos, cada espada usa su versión hecha con
  piezas (`KatanaPiezas.lua`, `EspadaPiezas.lua`, `EspadaCarmesiPiezas.lua`).
- Para subir una malla nueva o cambiada: `herramientas/subir_mallas.js` (desde Studio, con el
  permiso «Publicar y administrar recursos» de una experiencia propia), y luego anotar los ids en
  `MallaIds.lua`.

## La espada Aurora (`src/shared/Espada.lua`, versión de piezas en `EspadaPiezas.lua`)
En Blender: hoja de doble filo con acanaladura redonda y runas de luz azul, guarda dorada con
lengüetas en hoja de laurel y gemas talladas, puño con tiras cruzadas en espiral. La versión de
piezas:
- **Hoja**: malla de triángulos de verdad (cada triángulo son dos `WedgePart`), con sección de
  rombo achatado: filo biselado claro a cada lado, caras de acero, acanaladura central oscura y
  punta en ojiva.
- **Guarda** dorada con brazos curvados hacia la hoja, remates en bola, gema azul engastada en
  cada cara y una lengüeta que sube por la hoja.
- **Puño** de cuero con tiras en diagonal y anillos dorados; **pomo** con gema.
- `Espada.Build()` devuelve un `Model` con `PrimaryPart` "Handle" (centro del puño) y todas las
  piezas soldadas a él. La hoja apunta hacia +Y. Unas 370 piezas, ~4,7 studs de largo.

## Espada del Eclipse (`src/shared/EspadaEclipse.lua`)
Espadón negro con aspecto de arma legendaria:
- Hoja negra ancha que se ensancha hacia la punta, filo de acero oscuro y **núcleo rojo
  incandescente** a lo largo de la acanaladura.
- **Púas en garfio** en los dos filos, cerca de la guarda.
- Guarda con **cuernos** curvados hacia arriba, púas granate hacia abajo y un **ojo rojo** de pupila
  rasgada en cada cara.
- Puño granate con tiras negras, virolas con anillo incandescente y **pomo con cuatro pinchos**.
- **Aura** de brasas que suben y humo oscuro, y luz roja.

## Katana Getsuei (`src/shared/Katana.lua`)
Katana de un solo filo ("sombra de luna"). En Blender la tsuba lleva la media luna y las
estrellas caladas y el trenzado deja las ventanas en rombo de verdad:
- **Hoja curva** (sori) con sección shinogi-zukuri: el filo a un lado y el lomo (mune) con arista al
  otro, la línea del shinogi y un canal oscuro (bo-hi).
- **Hamon** (la línea del temple) ondulado e irregular, brillante en color luz de luna.
- **Punta kissaki**: el filo sube en curva hasta el lomo, con la línea yokote marcada.
- **Habaki** dorado, **tsuba** negra con borde dorado, media luna y estrellas.
- **Tsuka** con el trenzado morado (ito) cruzado en rombos sobre piel de raya blanca, menuki
  dorados y kashira.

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
- `Combate.lua`: calcula la escena entera de antemano, a 120 fotogramas por segundo, con física propia: espadas y cuerpos sólidos. Las hojas tienen grosor y cada una recuerda a qué lado de la otra está, así que se tocan por la superficie y nunca se atraviesan. En los choques, quien bloquea mantiene la postura y el otro apoya su hoja sobre ella, deslizando el punto de contacto poco a poco. Los cuerpos se separan si se tocan, y ninguna hoja entra en un cuerpo, salvo un poco en los golpes. Los giros siguen curvas suaves, con un límite de giro por fotograma y un pulido final que quita saltos. `Combate.Revisar()` lo comprueba todo, fotograma a fotograma.
- `Combate.Usar(guion)` cambia de escena (pelea o habilidad); un guion puede traer sus propios luchadores y efectos (`Luchadores`, `Empezar`, `Efecto`, `Paso`, `Terminar`).

## La habilidad: «Mangetsu: Issen» (`src/shared/Habilidad.lua`)
Técnica de la katana Getsuei, contra el muñeco negro:
1. El samurái baja a la guardia waki-gamae (la hoja escondida atrás) y cae la noche: sale una luna llena enorme.
2. La luz de la luna se concentra en la hoja y el suelo se ilumina a su alrededor.
3. Destello: cruza junto al rival en un instante y deja una línea de luz.
4. Mil cortes: el tiempo casi se para; reaparece una y otra vez alrededor del rival y deja cortes de luz suspendidos en el aire.
5. De espaldas, sacude la hoja (chiburi)... clic: todos los cortes estallan, el suelo se raja en grietas de luz, el rival cae y la luna se parte en dos.

El cliente reproduce la pelea y la habilidad una detrás de otra. En Studio, el atributo `Escena` del workspace (`Pelea` o `Habilidad`) deja solo una.
- `Impactos.lua`: trozos que saltan, cráteres, fantasmas en los dash, tajos en media luna, cadenas, pinchos y rocas flotando.
- `EspadaCarmesi.lua`: la espada dentada (modelada en Blender, `herramientas/blender/carmesi.py`).
- Efectos de pantalla: rayas de glitch, fotogramas de impacto en blanco y negro, destellos, temblor y desenfoque, y el "dominio" que vuelve el mundo rojo.

Al darle a Play en Studio la pelea se repite en bucle.
