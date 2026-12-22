--!strict
-- Guion: la pelea entre el muñeco blanco (A, espada de Aurora) y el muñeco negro
-- (B, espada Carmesí), al estilo de los vídeos de batallas de Roblox.
--
-- Fotogramas clave de cada uno: lo que no se indica se hereda del anterior.
--   t: segundo de la escena · x, z: posición · y: altura del torso si está en el aire
--   yaw: hacia dónde mira (-90 = hacia +X, 90 = hacia -X)
--   brazo: postura de la espada (ver Brazos) · piernas: postura de piernas (ver Piernas)
--   lean: inclinación del torso {adelante, giro, lado} · ease: in/out/inout/linear
--   mano/hoja: sustituyen a las del brazo (espacio del torso: X derecha, Y arriba, -Z delante)

local G = {}

-- Cuánto se exageran las inclinaciones del cuerpo (estilo anime: posturas muy marcadas)
G.Exagerar = 1.7

-- Posturas de la espada: mano, dirección de la hoja, dos manos, mano izquierda
G.Brazos = {
	guardia = { mano = { 0.55, -0.5, -1.3 }, hoja = { 0.15, 0.8, -0.6 }, dos = true },
	cara = { mano = { 0.2, 0.3, -1.25 }, hoja = { 0, 1, -0.08 }, izq = { -0.1, 0.0, -1.2 } },
	senala = { mano = { 0.9, 0.85, -1.7 }, hoja = { -0.05, 0.05, -1 } },
	atras = { mano = { 1.7, -0.6, 0.6 }, hoja = { 0.35, -0.35, 1 } },
	der = { mano = { 1.95, 0.5, -0.2 }, hoja = { 0.75, 0.15, 0.6 } },
	frente = { mano = { 0.6, 0.45, -1.6 }, hoja = { 0.05, 0.12, -1 } },
	izq_fin = { mano = { -0.9, 0.25, -1.2 }, hoja = { -1, 0.05, 0.15 } },
	alto = { mano = { 0.6, 2.3, 0.1 }, hoja = { 0, 0.35, 1 }, dos = true },
	alto_mitad = { mano = { 0.5, 1.6, -1.1 }, hoja = { 0, 0.9, -0.4 }, dos = true },
	alto_fin = { mano = { 0.35, -0.55, -1.45 }, hoja = { 0, -0.45, -1 }, dos = true },
	estocada = { mano = { 0.8, 0.45, -1.85 }, hoja = { -0.05, 0.02, -1 } },
	bloq_alto = { mano = { 1.0, 1.75, -0.7 }, hoja = { -0.82, 0.2, -0.55 }, izq = { -0.6, 1.8, -0.8 } },
	bloq_lado = { mano = { 0.15, -0.6, -1.4 }, hoja = { 0.15, 1, 0.1 }, izq = { 0.1, -0.1, -1.3 } },
	tajo_medio = { mano = { 0.6, 0.9, -1.6 }, hoja = { -0.1, 0.1, -1 } },
	cielo = { mano = { 0.4, 2.5, -0.3 }, hoja = { 0, 1, 0.05 } },
	baja = { mano = { 1.6, -1.0, -0.6 }, hoja = { 0.35, -0.55, -0.75 } },
	golpeado = { mano = { 2.0, 1.2, 0.6 }, hoja = { 0.6, 0.7, 0.4 } },
	cadenas = { mano = { 2.4, 1.4, 0.1 }, hoja = { 1, 0.2, 0.2 }, izq = { -2.4, 1.4, 0.1 } },
	tirado = { mano = { 2.2, 0.3, 0.5 }, hoja = { 1, 0.1, -0.3 } },
	-- espadas cruzadas en X (cada uno inclina la hoja hacia su izquierda)
	cruce = { mano = { 0.7, 0.8, -1.5 }, hoja = { -0.5, 0.6, -0.62 }, dos = true },
	-- ataque desde arriba frenado por el bloqueo
	alto_frenado = { mano = { 0.5, 1.4, -1.45 }, hoja = { 0, 0.3, -1 }, dos = true },
	-- cortes de lado al pasar junto al rival
	corte_pre = { mano = { 1.2, 0.6, -1.6 }, hoja = { 0.3, 0.1, -1 } },
	corte_der = { mano = { 1.95, 0.3, -0.6 }, hoja = { 0.8, 0.05, -0.6 } },
	der_fin = { mano = { 1.7, 0.3, 0.7 }, hoja = { 0.7, 0, 0.7 } },
	-- hoja levantada por encima del hombro (para pasar de un lado a otro sin cruzar el cuerpo)
	vuelta = { mano = { 1.2, 1.5, -0.4 }, hoja = { 0.2, 0.95, 0.25 } },
	izq_corte = { mano = { -0.6, 0.3, -1.6 }, hoja = { -0.85, 0.05, -0.5 } },
}

-- Piernas {derecha, izquierda} en grados {X adelante, Y, Z hacia fuera}
G.Piernas = {
	pie = { { 0, 0, 4 }, { 0, 0, 4 } },
	guardia = { { -40, 0, 14 }, { 44, 0, 12 } },
	estocada = { { -62, 0, 10 }, { 78, 0, 6 } },
	ancho = { { -8, 0, 42 }, { 8, 0, 42 } },
	aire = { { -40, 0, 14 }, { 95, 0, 12 } },
	recogido = { { 105, 0, 12 }, { 65, 0, 12 } },
	colgado = { { 15, 0, 26 }, { -15, 0, 26 } },
	tirado = { { 10, 0, 22 }, { -15, 0, 12 } },
	paso = { { -45, 0, 8 }, { 50, 0, 8 } },
}

local B0, A0 = 90, -90

G.B = {
	{ t = 0, x = 10, z = 0, yaw = B0, brazo = "cara", piernas = "pie", lean = { 0, 0, 0 } },
	{ t = 0.9, brazo = "cara", piernas = "pie" },
	{ t = 1.1, brazo = "senala", piernas = "guardia", lean = { 6, -15, 0 }, ease = "out" },
	{ t = 1.22, brazo = "senala", piernas = "guardia" },
	-- dash al centro
	{ t = 1.38, x = 9.6, brazo = "atras", piernas = "estocada", lean = { 25, 10, 0 } },
	{ t = 1.75, x = 3.4, brazo = "cruce", piernas = "estocada", lean = { 8, 0, 0 }, ease = "in" },
	{ t = 2.0, x = 3.35, brazo = "cruce", lean = { 9, 0, 0 } },
	{ t = 2.25, x = 3.3, brazo = "cruce", lean = { 9, 0, 0 } },
	{ t = 2.35, x = 2.7, brazo = "frente", piernas = "estocada", lean = { 20, 0, 0 }, ease = "out" },
	-- salta y ataca desde arriba
	{ t = 2.5, x = 2.4, brazo = "alto", piernas = "recogido", y = 6.2, lean = { -10, 0, 0 }, ease = "out" },
	{ t = 2.68, x = 0.9, brazo = "alto_mitad", piernas = "aire", y = 5.4, lean = { 15, 0, 0 } },
	{ t = 2.78, x = 0.3, brazo = "alto_frenado", piernas = "estocada", lean = { 14, 0, 0 }, ease = "in" },
	{ t = 2.88, x = 0.4, brazo = "alto_frenado", piernas = "estocada", lean = { 12, 0, 0 } },
	{ t = 2.98, x = 0.6, brazo = "guardia", piernas = "guardia", lean = { 8, 0, 0 } },
	-- para el tajo horizontal de A
	{ t = 3.08, x = 0.8, brazo = "bloq_lado", piernas = "guardia", lean = { 4, 20, 0 }, ease = "out" },
	{ t = 3.2, x = 1.4, brazo = "bloq_lado", piernas = "ancho", lean = { -6, 10, 0 }, ease = "out" },
	-- esquiva la estocada hacia un lado
	{ t = 3.42, x = 1.5, z = 0, brazo = "guardia", piernas = "guardia", lean = { 0, 0, 0 } },
	{ t = 3.6, x = 1.9, z = -4.2, brazo = "atras", piernas = "ancho", lean = { 0, 0, 15 }, ease = "out" },
	-- dash pasando junto a A con un tajo
	{ t = 3.72, x = 1.6, z = -4.2, brazo = "der", piernas = "estocada", lean = { 20, -10, 0 } },
	{ t = 3.86, x = -1.3, z = -4.2, brazo = "izq_corte", piernas = "estocada", lean = { 22, 10, 0 }, ease = "linear" },
	{ t = 4.0, x = -7.0, z = -3.4, brazo = "izq_fin", piernas = "estocada", lean = { 15, 30, 0 }, ease = "out" },
	{ t = 4.45, x = -7.0, z = -1.0, brazo = "baja", piernas = "guardia", lean = { 4, 0, 0 } },
	{ t = 4.7, z = 0, yaw = A0, brazo = "guardia", piernas = "guardia", ease = "out" },
	-- para el salto de A
	{ t = 4.9, x = -7.0, brazo = "guardia" },
	{ t = 5.02, x = -7.2, brazo = "bloq_alto", piernas = "ancho", lean = { -4, 0, 0 }, ease = "out" },
	{ t = 5.2, x = -7.3, brazo = "bloq_alto", piernas = "ancho" },
	{ t = 5.4, x = -6.8, brazo = "frente", piernas = "estocada", lean = { 18, 0, 0 }, ease = "out" },
	-- dominio
	{ t = 5.75, x = -6.8, brazo = "guardia", piernas = "pie", lean = { 0, 0, 0 } },
	{ t = 6.0, brazo = "cielo", piernas = "ancho", lean = { -8, 0, 0 }, ease = "out" },
	{ t = 6.8, brazo = "cielo", piernas = "ancho" },
	-- dos cortes a A encadenado (A está en x=6, con el torso a 6 de altura), pasando a su lado
	{ t = 6.86, x = 1.8, z = -3.8, y = 6.3, brazo = "corte_pre", piernas = "aire", lean = { 15, 0, 0 } },
	{ t = 7.1, x = 6.0, z = -3.8, y = 6.4, brazo = "corte_der", piernas = "aire", lean = { 20, 0, 0 }, ease = "linear" },
	{ t = 7.25, x = 10.2, z = -3.8, y = 6.6, brazo = "der_fin", piernas = "aire", lean = { 15, 0, 0 }, ease = "out" },
	{ t = 7.4, x = 10.4, z = 3.8, y = 6.8, yaw = B0, brazo = "corte_pre", piernas = "recogido" },
	{ t = 7.55, x = 6.0, z = 3.8, y = 6.5, brazo = "corte_der", piernas = "aire", lean = { 20, 0, 0 }, ease = "linear" },
	{ t = 7.7, x = 1.8, z = 3.8, y = 5.8, brazo = "der_fin", piernas = "aire", ease = "out" },
	-- sube por encima de A
	{ t = 7.95, x = 6.0, z = 0.4, y = 12.0, yaw = A0, brazo = "cielo", piernas = "recogido", lean = { -10, 0, 0 }, ease = "out" },
	{ t = 8.3, x = 6.0, z = 0.2, y = 11.8, brazo = "alto", piernas = "recogido", lean = { -5, 0, 0 } },
	-- golpe final hacia abajo, cae al lado de A
	{ t = 8.55, x = 6.2, z = -3.0, yaw = -180, brazo = "alto_fin", piernas = "estocada", lean = { 22, 0, 0 }, ease = "in" },
	{ t = 8.75, brazo = "alto_fin", piernas = "ancho", lean = { 18, 0, 0 } },
	{ t = 8.92, brazo = "corte_der", piernas = "guardia", lean = { 12, 0, 0 } },
	{ t = 9.1, x = 6.1, z = -3.6, brazo = "baja", piernas = "guardia", lean = { 8, 0, 0 } },
	{ t = 9.8, x = 6.0, z = -3.8, brazo = "baja", piernas = "pie", lean = { 0, 0, 0 } },
	{ t = 10.4, brazo = "baja", piernas = "pie", lean = { 0, -20, 0 } },
	{ t = 11.2, brazo = "baja", piernas = "pie", lean = { 0, -20, 0 } },
}

G.A = {
	{ t = 0, x = -10, z = 0, yaw = A0, brazo = "guardia", piernas = "guardia", lean = { 6, -15, 0 } },
	{ t = 1.3, brazo = "guardia", piernas = "guardia" },
	-- dash al centro
	{ t = 1.38, x = -9.6, brazo = "der", piernas = "estocada", lean = { 22, -10, 0 } },
	{ t = 1.75, x = -3.4, brazo = "cruce", piernas = "estocada", lean = { 8, 0, 0 }, ease = "in" },
	{ t = 2.0, x = -3.35, brazo = "cruce", lean = { 9, 0, 0 } },
	{ t = 2.25, x = -3.3, brazo = "cruce", lean = { 9, 0, 0 } },
	-- empujado hacia atrás
	{ t = 2.45, x = -5.0, brazo = "guardia", piernas = "guardia", lean = { -6, 0, 0 }, ease = "out" },
	-- para el ataque desde arriba
	{ t = 2.62, x = -5.0, brazo = "guardia", piernas = "guardia" },
	{ t = 2.78, x = -5.0, brazo = "bloq_alto", piernas = "ancho", lean = { -4, 0, 0 }, ease = "out" },
	{ t = 2.87, x = -5.1, brazo = "bloq_alto", piernas = "ancho" },
	-- tajo horizontal
	{ t = 2.93, x = -5.0, brazo = "vuelta", piernas = "ancho", lean = { 0, -15, 0 } },
	{ t = 2.98, x = -4.8, brazo = "der", piernas = "guardia", lean = { 6, -30, 0 } },
	{ t = 3.08, x = -4.2, brazo = "tajo_medio", piernas = "estocada", lean = { 12, 0, 0 }, ease = "linear" },
	{ t = 3.2, x = -4.0, brazo = "izq_fin", piernas = "estocada", lean = { 10, 30, 0 }, ease = "out" },
	-- estocada (B la esquiva)
	{ t = 3.31, x = -4.1, brazo = "vuelta", piernas = "guardia", lean = { 4, 0, 0 } },
	{ t = 3.42, x = -4.2, brazo = "atras", piernas = "guardia", lean = { 0, -20, 0 } },
	{ t = 3.62, x = -1.2, brazo = "estocada", piernas = "estocada", lean = { 18, 0, 0 }, ease = "out" },
	-- el corte de B le alcanza
	{ t = 3.84, x = -1.2, brazo = "estocada", piernas = "estocada" },
	{ t = 3.95, x = -0.9, z = 0.6, brazo = "golpeado", piernas = "paso", lean = { -22, 10, -12 }, ease = "out" },
	{ t = 4.4, x = -0.5, z = 0.4, brazo = "golpeado", piernas = "guardia", lean = { -10, 0, -6 } },
	{ t = 4.6, x = -0.5, z = 0, yaw = A0 + 180, brazo = "guardia", piernas = "guardia", lean = { 6, 0, 0 } },
	-- salta sobre B
	{ t = 4.68, x = -0.7, brazo = "guardia", piernas = "recogido", lean = { 10, 0, 0 } },
	{ t = 4.85, x = -2.6, y = 8.0, brazo = "alto", piernas = "recogido", lean = { -12, 0, 0 }, ease = "out" },
	{ t = 5.02, x = -3.2, y = 6.4, brazo = "alto_frenado", piernas = "aire", lean = { 14, 0, 0 }, ease = "in" },
	{ t = 5.2, x = -3.1, y = 6.5, brazo = "alto_frenado", piernas = "aire" },
	-- sale despedido
	{ t = 5.45, x = 1.5, y = 5.5, brazo = "golpeado", piernas = "colgado", lean = { -30, 0, 0 }, ease = "out" },
	{ t = 5.7, x = 5.2, brazo = "golpeado", piernas = "ancho", lean = { -10, 0, 0 }, ease = "in" },
	{ t = 6.0, x = 6.0, brazo = "guardia", piernas = "guardia", lean = { 4, 0, 0 }, ease = "out" },
	-- encadenado y levantado
	{ t = 6.3, x = 6.0, brazo = "guardia", piernas = "guardia" },
	{ t = 6.75, x = 6.0, y = 6.2, brazo = "cadenas", piernas = "colgado", lean = { -6, 0, 0 }, ease = "out" },
	{ t = 7.1, x = 6.0, y = 6.2, brazo = "cadenas", piernas = "colgado", lean = { -6, 0, 0 } },
	{ t = 7.2, x = 6.0, y = 6.3, brazo = "cadenas", piernas = "colgado", lean = { -6, 0, 18 }, ease = "out" },
	{ t = 7.5, x = 6.0, y = 6.2, brazo = "cadenas", piernas = "colgado", lean = { -6, 0, 0 } },
	{ t = 7.6, x = 6.0, y = 6.0, brazo = "cadenas", piernas = "colgado", lean = { -6, 0, -18 }, ease = "out" },
	{ t = 8.3, x = 6.0, y = 6.0, brazo = "cadenas", piernas = "colgado", lean = { 6, 0, 0 } },
	-- aplastado contra el suelo
	{ t = 8.55, x = 6.2, y = 0.6, brazo = "tirado", piernas = "tirado", lean = { -90, 0, 0 }, ease = "in" },
	{ t = 11.2, x = 6.2, y = 0.6, brazo = "tirado", piernas = "tirado", lean = { -90, 0, 0 } },
}

-- Efectos en el tiempo
G.Eventos = {
	{ t = 0.25, tipo = "glitch", dur = 0.22, fuerza = 0.6 },
	{ t = 0.95, tipo = "glitch", dur = 0.22, fuerza = 1 },
	{ t = 1.0, tipo = "flash", color = { 255, 40, 40 }, fuerza = 0.35 },
	{ t = 1.38, tipo = "polvo", quien = "A" },
	{ t = 1.38, tipo = "polvo", quien = "B" },
	{ t = 1.4, tipo = "fantasma", quien = "A", hasta = 1.74 },
	{ t = 1.4, tipo = "fantasma", quien = "B", hasta = 1.74 },
	{ t = 1.75, tipo = "choque", tam = 1.8, ajusta = "A", hasta = 2.25, despues = 0.2 },
	{ t = 1.75, tipo = "impacto", dur = 0.07 },
	{ t = 1.75, tipo = "temblor", fuerza = 1.0 },
	{ t = 1.75, tipo = "glitch", dur = 0.22, fuerza = 1 },
	{ t = 2.0, tipo = "choque", tam = 0.5, ajusta = "A" },
	{ t = 2.25, tipo = "choque", tam = 0.6, ajusta = "A" },
	{ t = 2.45, tipo = "polvo", quien = "A" },
	{ t = 2.78, tipo = "choque", tam = 1.5, ajusta = "B", hasta = 2.88, despues = 0.08 },
	{ t = 2.78, tipo = "crater", quien = "A", r = 2.6 },
	{ t = 2.78, tipo = "temblor", fuerza = 0.8 },
	{ t = 2.78, tipo = "glitch", dur = 0.2, fuerza = 0.7 },
	{ t = 3.08, tipo = "choque", tam = 1.1, ajusta = "A" },
	{ t = 3.08, tipo = "temblor", fuerza = 0.4 },
	{ t = 3.2, tipo = "polvo", quien = "B" },
	{ t = 3.62, tipo = "polvo", quien = "B" },
	{ t = 3.72, tipo = "fantasma", quien = "B", hasta = 4.0 },
	{ t = 3.86, tipo = "golpe", victima = "A", por = "B", tam = 1.4 },
	{ t = 3.86, tipo = "impacto", dur = 0.07 },
	{ t = 3.86, tipo = "temblor", fuerza = 0.9 },
	{ t = 3.86, tipo = "glitch", dur = 0.22, fuerza = 1 },
	{ t = 4.0, tipo = "polvo", quien = "B" },
	{ t = 4.68, tipo = "polvo", quien = "A" },
	{ t = 5.02, tipo = "choque", tam = 2.4, ajusta = "A", hasta = 5.2 },
	{ t = 5.02, tipo = "impacto", dur = 0.07 },
	{ t = 5.02, tipo = "crater", quien = "B", r = 4 },
	{ t = 5.02, tipo = "temblor", fuerza = 1.3 },
	{ t = 5.02, tipo = "glitch", dur = 0.22, fuerza = 0.8 },
	{ t = 5.7, tipo = "polvo", quien = "A" },
	{ t = 5.75, tipo = "glitch", dur = 0.22, fuerza = 0.8 },
	{ t = 6.0, tipo = "flash", color = { 255, 255, 255 }, fuerza = 0.9 },
	{ t = 6.0, tipo = "dominio", activo = true },
	{ t = 6.0, tipo = "temblor", fuerza = 0.8 },
	{ t = 6.3, tipo = "cadenas", quien = "A", dur = 0.35 },
	{ t = 6.86, tipo = "fantasma", quien = "B", hasta = 7.25 },
	{ t = 7.1, tipo = "golpe", victima = "A", por = "B", tam = 1.2 },
	{ t = 7.1, tipo = "arco", quien = "A", giro = { 0, 0, 20 } },
	{ t = 7.1, tipo = "temblor", fuerza = 0.7 },
	{ t = 7.1, tipo = "glitch", dur = 0.2, fuerza = 0.7 },
	{ t = 7.4, tipo = "fantasma", quien = "B", hasta = 7.7 },
	{ t = 7.55, tipo = "golpe", victima = "A", por = "B", tam = 1.2 },
	{ t = 7.55, tipo = "arco", quien = "A", giro = { 80, 0, -30 } },
	{ t = 7.55, tipo = "temblor", fuerza = 0.7 },
	{ t = 7.9, tipo = "arco", quien = "A", giro = { 30, 40, 60 } },
	{ t = 8.0, tipo = "arco", quien = "A", giro = { -40, -20, -50 } },
	{ t = 8.15, tipo = "impacto", dur = 0.13 },
	{ t = 8.3, tipo = "glitch", dur = 0.22, fuerza = 1 },
	{ t = 8.32, tipo = "flash", color = { 255, 255, 255 }, fuerza = 0.8 },
	{ t = 8.32, tipo = "dominio", activo = false },
	{ t = 8.55, tipo = "golpe", victima = "A", por = "B", tam = 2 },
	{ t = 8.55, tipo = "crater", quien = "A", r = 4.2 },
	{ t = 8.55, tipo = "impacto", dur = 0.07 },
	{ t = 8.55, tipo = "temblor", fuerza = 1.6 },
	{ t = 8.55, tipo = "glitch", dur = 0.22, fuerza = 1 },
	{ t = 10.45, tipo = "glitch", dur = 0.15, fuerza = 0.7 },
}

-- Cámara: pos y mira = {referencia, dx, dy, dz}; referencia A, B, M (punto medio) o W (mundo).
-- corte = salto de plano sin transición.
G.Camara = {
	{ t = 0, corte = true, pos = { "B", -5.5, 4.4, 1.6 }, mira = { "B", 0, 3.9, 0 }, fov = 34 },
	{ t = 0.95, pos = { "B", -4.6, 4.0, 1.2 }, mira = { "B", 0, 4.0, 0 }, fov = 32 },
	{ t = 1.0, corte = true, pos = { "B", 4.5, 4.6, 2.6 }, mira = { "A", 0, 3, 0 }, fov = 42 },
	{ t = 1.36, pos = { "B", 4.0, 4.4, 2.8 }, mira = { "A", 0, 3, 0 }, fov = 42 },
	{ t = 1.38, corte = true, pos = { "M", 0, 3.5, 16 }, mira = { "M", 0, 3, 0 }, fov = 58 },
	{ t = 1.74, pos = { "M", 0, 3.8, 12 }, mira = { "M", 0, 3.4, 0 }, fov = 55 },
	{ t = 1.75, corte = true, pos = { "M", 2.0, 5.2, 8.5 }, mira = { "M", 0, 4.4, 0 }, fov = 50 },
	{ t = 2.3, pos = { "M", -2.0, 4.6, 9 }, mira = { "M", 0, 4.2, 0 }, fov = 50 },
	{ t = 2.45, corte = true, pos = { "M", 0, 4.5, 14 }, mira = { "M", 0, 3.8, 0 }, fov = 55 },
	{ t = 2.76, pos = { "M", 0, 4.2, 12.5 }, mira = { "M", 0, 4.0, 0 }, fov = 52 },
	{ t = 2.78, corte = true, pos = { "A", -1.5, 1.4, 9.5 }, mira = { "A", 2.5, 4.2, 0 }, fov = 55 },
	{ t = 2.98, pos = { "A", -1.0, 1.8, 10 }, mira = { "A", 2.5, 4.0, 0 }, fov = 55 },
	{ t = 3.0, corte = true, pos = { "M", 0, 5, 13 }, mira = { "M", 0, 3.2, 0 }, fov = 50 },
	{ t = 3.6, pos = { "M", 0.5, 5, 12.5 }, mira = { "M", 0, 3.2, -1 }, fov = 50 },
	{ t = 3.7, corte = true, pos = { "A", -6.0, 3.8, 7.5 }, mira = { "A", 0, 3.4, -1.5 }, fov = 55 },
	{ t = 4.05, pos = { "A", -7.0, 3.8, 8.5 }, mira = { "A", -1, 3.4, -1 }, fov = 60 },
	{ t = 4.45, corte = true, pos = { "M", 0, 5, 16 }, mira = { "M", 0, 3, 0 }, fov = 50 },
	{ t = 4.68, pos = { "M", 0, 5, 15 }, mira = { "M", 0, 4, 0 }, fov = 52 },
	{ t = 4.75, corte = true, pos = { "B", 4.0, 1.0, 8 }, mira = { "B", 2.5, 6, 0 }, fov = 60 },
	{ t = 5.0, pos = { "B", 4.0, 1.2, 8 }, mira = { "B", 1.5, 5.5, 0 }, fov = 60 },
	{ t = 5.02, corte = true, pos = { "B", 6.5, 3.8, 7.5 }, mira = { "B", 2, 4.5, 0 }, fov = 55 },
	{ t = 5.35, pos = { "B", 7.0, 3.8, 8.5 }, mira = { "B", 2.5, 4.5, 0 }, fov = 55 },
	{ t = 5.4, corte = true, pos = { "M", 0, 4.5, 18 }, mira = { "M", 0, 3, 0 }, fov = 55 },
	{ t = 5.75, pos = { "M", 0, 4.5, 17 }, mira = { "M", 0, 3, 0 }, fov = 55 },
	{ t = 5.78, corte = true, pos = { "B", 4.5, 1.2, 5.0 }, mira = { "B", 0, 5, 0 }, fov = 55 },
	{ t = 6.0, pos = { "B", 4.8, 1.0, 5.5 }, mira = { "B", 0, 6, 0 }, fov = 60 },
	{ t = 6.05, corte = true, pos = { "W", 0, 8, 26 }, mira = { "W", 0, 4, 0 }, fov = 60 },
	{ t = 6.3, pos = { "W", -4, 6, 24 }, mira = { "W", 1, 4, 0 }, fov = 60 },
	{ t = 6.32, corte = true, pos = { "A", -6, 2.5, 9 }, mira = { "A", 0, 4.5, 0 }, fov = 55 },
	{ t = 6.84, pos = { "A", -7, 3.5, 10 }, mira = { "A", 0, 6, 0 }, fov = 55 },
	{ t = 6.86, corte = true, pos = { "A", 3, 11, 12 }, mira = { "A", 0, 5.5, -1 }, fov = 58 },
	{ t = 7.35, pos = { "A", 5, 11, 11 }, mira = { "A", 0, 5.5, -1 }, fov = 58 },
	{ t = 7.4, corte = true, pos = { "A", -5, 10, -12 }, mira = { "A", 0, 5.5, 1 }, fov = 60 },
	{ t = 7.85, pos = { "A", -7, 9, -12 }, mira = { "A", 0, 6, 0 }, fov = 60 },
	{ t = 7.9, corte = true, pos = { "A", 4.5, 2.5, 8 }, mira = { "A", 0, 8, 0 }, fov = 64 },
	{ t = 8.3, pos = { "A", 5, 2.0, 8.5 }, mira = { "A", 0, 9, 0 }, fov = 64 },
	{ t = 8.32, corte = true, pos = { "A", -10, 5, 11 }, mira = { "A", 0, 3.5, 0 }, fov = 55 },
	{ t = 8.56, pos = { "A", -10, 5, 11 }, mira = { "A", 0, 2, 0 }, fov = 55 },
	{ t = 8.58, corte = true, pos = { "A", 7, 3.5, 8 }, mira = { "A", 0, 1.5, -1 }, fov = 55 },
	{ t = 9.4, pos = { "A", 8, 4.5, 9.5 }, mira = { "A", 0, 1.5, -1 }, fov = 55 },
	{ t = 9.45, corte = true, pos = { "B", -3.0, 4.6, 7.5 }, mira = { "B", 0.5, 4.0, 0 }, fov = 40 },
	{ t = 10.4, pos = { "B", -2.4, 4.8, 6.8 }, mira = { "B", 0.5, 4.2, 0 }, fov = 38 },
	{ t = 10.45, corte = true, pos = { "W", 4, 7, 22 }, mira = { "W", 6, 1.5, -1.5 }, fov = 48 },
	{ t = 11.2, pos = { "W", 4, 9, 26 }, mira = { "W", 6, 1.5, -1.5 }, fov = 48 },
}

-- Cámara lenta y pausas de impacto
G.Lento = {
	{ t0 = 1.75, t1 = 1.83, vel = 0.08 },
	{ t0 = 1.83, t1 = 2.05, vel = 0.4 },
	{ t0 = 2.78, t1 = 2.83, vel = 0.15 },
	{ t0 = 3.85, t1 = 3.98, vel = 0.14 },
	{ t0 = 5.02, t1 = 5.1, vel = 0.1 },
	{ t0 = 6.0, t1 = 6.25, vel = 0.4 },
	{ t0 = 7.1, t1 = 7.16, vel = 0.15 },
	{ t0 = 7.55, t1 = 7.6, vel = 0.15 },
	{ t0 = 8.15, t1 = 8.27, vel = 0.25 },
	{ t0 = 8.55, t1 = 8.8, vel = 0.12 },
}

G.Duracion = 11.2

return G
