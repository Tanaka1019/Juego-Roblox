--!strict
-- Coreografia: la pelea entre el Caballero de Aurora (A) y el Caballero del Eclipse (B).
--
-- Tiempo de escena en segundos (la cámara lenta lo estira, ver Lento).
-- A empieza a la izquierda (x negativa) mirando hacia +X; B a la derecha mirando hacia -X.
--
-- Cada fotograma clave de un luchador: t, x, z, h (altura de la pelvis), yaw (grados),
-- up (pose de tronco y brazos), st (postura de piernas), ease (cómo llega a este fotograma)
-- y o (ángulos sueltos que sustituyen a los de la pose). Lo que falta se hereda del anterior.

local C = {}

----------------------------------------------------------------------
-- Poses de tronco y brazos (ángulos en grados {X, Y, Z})
-- RS/RE/RW: hombro, codo y muñeca derechos (brazo de la espada); LS/LE/LW: izquierdos
----------------------------------------------------------------------
C.Poses = {
	relajado = { Waist = { 0, 0, 0 }, Neck = { 0, 0, 0 }, RS = { 8, 0, 8 }, RE = { 18, 0, 0 }, RW = { -8, 0, 0 }, LS = { 4, 0, 8 }, LE = { 14, 0, 0 } },
	guardia = { Waist = { 6, -18, 0 }, Neck = { -4, 18, 0 }, RS = { 42, 10, 12 }, RE = { 52, 0, 0 }, RW = { -38, 0, 0 }, LS = { 38, -10, 16 }, LE = { 75, 0, 0 } },
	-- tajo diagonal de arriba-derecha a abajo-izquierda
	diag_prep = { Waist = { -6, -38, 0 }, Neck = { 0, 32, 0 }, RS = { 150, -55, 12 }, RE = { 35, 0, 0 }, RW = { -70, 0, 0 }, LS = { 60, 30, 20 }, LE = { 70, 0, 0 } },
	diag_fin = { Waist = { 16, 34, 0 }, Neck = { -8, -30, 0 }, RS = { 45, 62, 0 }, RE = { 8, 0, 0 }, RW = { -62, 0, 0 }, LS = { -15, 0, 30 }, LE = { 30, 0, 0 } },
	-- espadas trabadas en X
	trabado = { Waist = { 10, 8, 0 }, Neck = { -6, -6, 0 }, RS = { 72, 28, 8 }, RE = { 22, 0, 0 }, RW = { -40, 0, 0 }, LS = { 50, 30, 15 }, LE = { 80, 0, 0 } },
	-- tajo vertical desde arriba
	alto_prep = { Waist = { -14, -10, 0 }, Neck = { 6, 10, 0 }, RS = { 168, 0, 8 }, RE = { 35, 0, 0 }, RW = { -60, 0, 0 }, LS = { 70, 0, 25 }, LE = { 50, 0, 0 } },
	alto_fin = { Waist = { 22, 0, 0 }, Neck = { -16, 0, 0 }, RS = { 62, 0, 4 }, RE = { 4, 0, 0 }, RW = { -78, 0, 0 }, LS = { -20, 0, 25 }, LE = { 30, 0, 0 } },
	-- tajo horizontal de derecha a izquierda
	horiz_prep = { Waist = { 0, -50, 0 }, Neck = { 0, 44, 0 }, RS = { 82, -95, 8 }, RE = { 22, 0, 0 }, RW = { -98, 0, 0 }, LS = { 70, 45, 0 }, LE = { 60, 0, 0 } },
	horiz_fin = { Waist = { 4, 45, 0 }, Neck = { 0, -40, 0 }, RS = { 82, 75, 0 }, RE = { 10, 0, 0 }, RW = { -88, 0, 0 }, LS = { -15, 0, 35 }, LE = { 25, 0, 0 } },
	-- estocada
	esto_prep = { Waist = { 0, -32, 0 }, Neck = { 0, 30, 0 }, RS = { 25, -10, 12 }, RE = { 100, 0, 0 }, RW = { -120, 0, 0 }, LS = { 70, 20, 10 }, LE = { 40, 0, 0 } },
	esto_fin = { Waist = { 8, 18, 0 }, Neck = { -4, -18, 0 }, RS = { 88, 8, 0 }, RE = { 0, 0, 0 }, RW = { -88, 0, 0 }, LS = { -35, 0, 25 }, LE = { 20, 0, 0 } },
	-- tajo ascendente (de abajo arriba)
	asc_prep = { Waist = { 18, -30, 0 }, Neck = { -10, 28, 0 }, RS = { -25, -20, 25 }, RE = { 25, 0, 0 }, RW = { -10, 0, 0 }, LS = { 50, 20, 20 }, LE = { 60, 0, 0 } },
	asc_fin = { Waist = { -16, 20, 0 }, Neck = { 10, -15, 0 }, RS = { 172, 20, 5 }, RE = { 2, 0, 0 }, RW = { -82, 0, 0 }, LS = { -20, 0, 35 }, LE = { 20, 0, 0 } },
	-- bloqueos
	bloq_alto = { Waist = { -6, 0, 0 }, Neck = { -12, 0, 0 }, RS = { 150, 15, 15 }, RE = { 25, 0, 0 }, RW = { 0, 90, 0 }, LS = { 150, -15, 20 }, LE = { 40, 0, 0 } },
	bloq_medio = { Waist = { 2, 12, 0 }, Neck = { 0, -10, 0 }, RS = { 48, 38, 8 }, RE = { 48, 0, 0 }, RW = { -6, 0, 0 }, LS = { 45, -30, 10 }, LE = { 85, 0, 0 } },
	-- espada al cielo (cargar)
	cielo = { Waist = { -12, 0, 0 }, Neck = { -20, 0, 0 }, RS = { 176, 0, 5 }, RE = { 0, 0, 0 }, RW = { -86, 0, 0 }, LS = { 35, 0, 40 }, LE = { 25, 0, 0 } },
	-- carga baja hacia atrás (espada a un lado, lista para salir disparado)
	carga_baja = { Waist = { 22, -55, 0 }, Neck = { -18, 50, 0 }, RS = { 20, -100, 20 }, RE = { 30, 0, 0 }, RW = { -55, 0, 0 }, LS = { 60, 60, 10 }, LE = { 50, 0, 0 } },
	-- desequilibrado (le han apartado la espada)
	tambaleo = { Waist = { -20, 25, 0 }, Neck = { 20, -10, 0 }, RS = { 150, 60, 40 }, RE = { 10, 0, 0 }, RW = { -40, 0, 0 }, LS = { 40, 0, 60 }, LE = { 30, 0, 0 } },
	-- de rodillas con la espada clavada
	rendido = { Waist = { 28, 0, 0 }, Neck = { 30, 0, 0 }, RS = { 55, 20, 8 }, RE = { 15, 0, 0 }, RW = { -160, 0, 0 }, LS = { 20, 10, 20 }, LE = { 40, 0, 0 } },
	-- remate: espada extendida hacia un lado, de espaldas al rival
	remate = { Waist = { 8, 30, 0 }, Neck = { 0, -20, 0 }, RS = { 70, 95, 0 }, RE = { 4, 0, 0 }, RW = { -78, 0, 0 }, LS = { 10, 0, 40 }, LE = { 20, 0, 0 } },
}

----------------------------------------------------------------------
-- Posturas de piernas: pies en el espacio del luchador (X derecha, Z hacia atrás; -Z es
-- delante), altura de la pelvis h e inclinación Root. aire = pies colgando (Y relativa a la pelvis)
----------------------------------------------------------------------
C.Posturas = {
	firme = { L = { -0.42, 0, 0.05 }, R = { 0.42, 0, -0.05 }, h = 2.72, Root = { 0, 0, 0 } },
	guardia = { L = { -0.4, 0, -0.75 }, R = { 0.46, 0, 0.75 }, h = 2.45, Root = { 6, 0, 0 } },
	estocada = { L = { -0.4, 0, -1.55 }, R = { 0.5, 0, 1.3 }, h = 2.0, Root = { 14, 0, 0 } },
	ancho = { L = { -0.95, 0, -0.45 }, R = { 0.95, 0, 0.55 }, h = 2.2, Root = { 4, 0, 0 } },
	agachado = { L = { -0.6, 0, -0.85 }, R = { 0.6, 0, 0.95 }, h = 1.75, Root = { 18, 0, 0 } },
	aire = { L = { -0.4, -1.9, -0.55 }, R = { 0.45, -1.7, 0.45 }, h = 0, Root = { 0, 0, 0 }, aire = true },
	rodilla = { L = { -0.42, 0, -0.95 }, R = { 0.45, 0, 1.35 }, h = 1.45, Root = { 10, 0, 0 } },
}

local A, B = -90, 90 -- hacia dónde mira cada uno (yaw)

----------------------------------------------------------------------
-- Fotogramas clave
----------------------------------------------------------------------
C.A = {
	{ t = 0, x = -7, z = 0, yaw = A, up = "relajado", st = "firme" },
	{ t = 1.6, up = "guardia", st = "guardia" },
	{ t = 2.6, up = "guardia", st = "guardia", o = { Waist = { 8, -20, 0 } } },
	{ t = 3.05, x = -6.6, up = "diag_prep", st = "agachado" },
	{ t = 3.45, x = -2.9, up = "diag_prep", st = "estocada", ease = "in" },
	{ t = 3.6, x = -2.5, up = "trabado", st = "estocada", ease = "out" },
	{ t = 4.4, x = -2.4, up = "trabado", st = "estocada" },
	{ t = 4.75, x = -2.15, up = "trabado", st = "estocada", o = { Waist = { 16, 4, 0 } } },
	{ t = 5.0, x = -2.6, up = "guardia", st = "guardia", ease = "out" },
	{ t = 5.2, x = -3.1, h = 3.4, up = "guardia", st = "aire" },
	{ t = 5.45, x = -4.3, up = "guardia", st = "guardia", ease = "in" },
	-- B ataca: A bloquea arriba, en medio y esquiva la estocada
	{ t = 5.95, x = -4.3, up = "guardia", st = "guardia" },
	{ t = 6.12, up = "bloq_alto", st = "ancho", ease = "out" },
	{ t = 6.35, up = "bloq_alto", st = "ancho" },
	{ t = 6.62, up = "bloq_medio", st = "guardia", ease = "out" },
	{ t = 6.9, up = "bloq_medio", st = "guardia" },
	{ t = 7.12, x = -4.1, z = 1.7, up = "guardia", st = "guardia", ease = "out", o = { Root = { 6, 0, -14 } } },
	{ t = 7.35, x = -4.0, z = 1.5, up = "horiz_prep", st = "guardia" },
	{ t = 7.6, x = -3.5, z = 1.1, up = "horiz_fin", st = "estocada", ease = "out" },
	{ t = 7.9, x = -4.2, z = 0.6, up = "guardia", st = "guardia" },
	{ t = 8.3, x = -5.0, z = 0.0, up = "guardia", st = "guardia" },
	-- llega la onda de B: bloquea y le empuja hacia atrás
	{ t = 9.25, x = -5.0, up = "bloq_medio", st = "ancho", ease = "out" },
	{ t = 9.75, x = -5.0, up = "bloq_medio", st = "ancho" },
	{ t = 10.2, x = -7.0, up = "bloq_medio", st = "agachado", ease = "out" },
	-- A carga su técnica y lanza el combo
	{ t = 10.4, x = -7.0, up = "carga_baja", st = "agachado" },
	{ t = 10.95, x = -7.0, up = "carga_baja", st = "agachado" },
	{ t = 11.15, x = 0.8, up = "horiz_prep", st = "estocada", ease = "in" },
	{ t = 11.25, x = 1.0, up = "horiz_fin", st = "estocada", ease = "out" },
	{ t = 11.42, x = 1.1, up = "diag_prep", st = "guardia" },
	{ t = 11.55, x = 1.3, up = "diag_fin", st = "estocada", ease = "out" },
	{ t = 11.72, x = 1.2, up = "asc_prep", st = "agachado" },
	{ t = 11.88, x = 1.4, up = "asc_fin", st = "estocada", ease = "out" },
	-- salto final y choque en el aire
	{ t = 12.1, x = 1.2, up = "guardia", st = "agachado" },
	{ t = 12.45, x = 2.0, z = 0.5, h = 6.0, up = "alto_prep", st = "aire", ease = "out" },
	{ t = 12.7, x = 2.35, z = 0.45, h = 6.3, up = "trabado", st = "aire", ease = "out" },
	{ t = 13.05, x = 3.6, z = 0.8, h = 5.0, up = "horiz_fin", st = "aire" },
	{ t = 13.35, x = 5.6, z = 0.8, up = "remate", st = "estocada", ease = "in" },
	{ t = 14.6, x = 5.6, up = "remate", st = "estocada" },
	{ t = 15.3, x = 5.6, up = "relajado", st = "firme" },
	{ t = 16.5, x = 5.6, up = "relajado", st = "firme" },
}

C.B = {
	{ t = 0, x = 7, z = 0, yaw = B, up = "relajado", st = "firme" },
	{ t = 1.7, up = "guardia", st = "guardia" },
	{ t = 2.6, up = "guardia", st = "guardia" },
	{ t = 3.05, x = 6.6, up = "diag_prep", st = "agachado" },
	{ t = 3.45, x = 2.9, up = "diag_prep", st = "estocada", ease = "in" },
	{ t = 3.6, x = 2.5, up = "trabado", st = "estocada", ease = "out" },
	{ t = 4.4, x = 2.4, up = "trabado", st = "estocada" },
	{ t = 4.75, x = 2.65, up = "trabado", st = "estocada", o = { Waist = { 4, 12, 0 } } },
	{ t = 5.0, x = 3.0, up = "guardia", st = "guardia", ease = "out" },
	{ t = 5.3, x = 2.0, up = "guardia", st = "guardia" },
	-- B avanza y ataca tres veces
	{ t = 5.75, x = 0.2, up = "alto_prep", st = "guardia" },
	{ t = 6.12, x = -0.2, up = "alto_fin", st = "estocada", ease = "out" },
	{ t = 6.35, x = -0.2, up = "horiz_prep", st = "guardia" },
	{ t = 6.62, x = -0.4, up = "horiz_fin", st = "estocada", ease = "out" },
	{ t = 6.95, x = -0.6, up = "esto_prep", st = "guardia" },
	{ t = 7.2, x = -2.2, up = "esto_fin", st = "estocada", ease = "out" },
	{ t = 7.42, x = -1.9, up = "bloq_medio", st = "guardia", yaw = 110 },
	{ t = 7.6, x = -1.8, up = "bloq_medio", st = "guardia" },
	{ t = 7.9, x = 0.5, up = "guardia", st = "guardia", yaw = B },
	{ t = 8.3, x = 3.8, up = "guardia", st = "guardia" },
	-- B carga y lanza una onda
	{ t = 8.55, up = "cielo", st = "ancho" },
	{ t = 9.15, up = "cielo", st = "ancho" },
	{ t = 9.32, x = 3.4, up = "alto_fin", st = "estocada", ease = "out" },
	{ t = 10.2, up = "alto_fin", st = "estocada" },
	{ t = 10.6, x = 3.6, up = "guardia", st = "guardia" },
	-- recibe el combo de A
	{ t = 11.1, up = "bloq_medio", st = "guardia", ease = "out" },
	{ t = 11.25, up = "bloq_medio", st = "ancho" },
	{ t = 11.45, x = 3.8, up = "bloq_alto", st = "ancho", ease = "out" },
	{ t = 11.55, up = "bloq_alto", st = "ancho" },
	{ t = 11.88, x = 4.3, up = "tambaleo", st = "guardia", ease = "out" },
	{ t = 12.1, x = 4.0, up = "guardia", st = "agachado" },
	{ t = 12.45, x = 3.3, z = -0.5, h = 6.0, up = "alto_prep", st = "aire", ease = "out" },
	{ t = 12.7, x = 2.95, z = -0.45, h = 6.3, up = "trabado", st = "aire", ease = "out" },
	{ t = 13.05, x = 1.7, z = -0.8, h = 5.0, up = "horiz_fin", st = "aire" },
	{ t = 13.35, x = -0.3, z = -0.8, up = "remate", st = "estocada", ease = "in" },
	{ t = 14.1, x = -0.3, up = "remate", st = "estocada" },
	{ t = 14.4, up = "tambaleo", st = "guardia" },
	{ t = 15.0, x = -0.3, up = "rendido", st = "rodilla", ease = "out" },
	{ t = 16.5, up = "rendido", st = "rodilla" },
}

----------------------------------------------------------------------
-- Efectos en el tiempo
--   choque: chispas donde se cruzan las hojas (tam = tamaño)
--   polvo: polvo en los pies de un luchador · carga/fincarga: energía en su espada
--   onda: onda cortante de B a A · blanco: destello en pantalla · temblor: sacudida
--   titulo: texto grande en pantalla
----------------------------------------------------------------------
C.Eventos = {
	{ t = 0.3, tipo = "titulo", texto = "AURORA   VS   ECLIPSE", dur = 2.2 },
	{ t = 3.05, tipo = "polvo", quien = "A" },
	{ t = 3.05, tipo = "polvo", quien = "B" },
	{ t = 3.6, tipo = "choque", tam = 1.6 },
	{ t = 3.6, tipo = "temblor", fuerza = 0.6 },
	{ t = 3.6, tipo = "blanco", fuerza = 0.35 },
	{ t = 4.0, tipo = "choque", tam = 0.5 },
	{ t = 4.4, tipo = "choque", tam = 0.5 },
	{ t = 4.75, tipo = "choque", tam = 0.9 },
	{ t = 5.45, tipo = "polvo", quien = "A" },
	{ t = 6.12, tipo = "choque", tam = 1.1 },
	{ t = 6.12, tipo = "temblor", fuerza = 0.35 },
	{ t = 6.12, tipo = "polvo", quien = "A" },
	{ t = 6.62, tipo = "choque", tam = 1.0 },
	{ t = 6.62, tipo = "temblor", fuerza = 0.25 },
	{ t = 7.12, tipo = "polvo", quien = "A" },
	{ t = 7.6, tipo = "choque", tam = 1.0 },
	{ t = 7.6, tipo = "temblor", fuerza = 0.25 },
	{ t = 8.3, tipo = "polvo", quien = "B" },
	{ t = 8.5, tipo = "carga", quien = "B" },
	{ t = 9.28, tipo = "fincarga", quien = "B" },
	{ t = 9.3, tipo = "onda", dur = 0.45 },
	{ t = 9.32, tipo = "polvo", quien = "B" },
	{ t = 9.75, tipo = "choque", tam = 2.0, solo = "A" },
	{ t = 9.75, tipo = "temblor", fuerza = 0.9 },
	{ t = 9.75, tipo = "blanco", fuerza = 0.5 },
	{ t = 9.8, tipo = "polvo", quien = "A" },
	{ t = 10.4, tipo = "carga", quien = "A" },
	{ t = 10.95, tipo = "fincarga", quien = "A" },
	{ t = 10.95, tipo = "polvo", quien = "A" },
	{ t = 11.25, tipo = "choque", tam = 1.0 },
	{ t = 11.25, tipo = "temblor", fuerza = 0.3 },
	{ t = 11.55, tipo = "choque", tam = 1.1 },
	{ t = 11.55, tipo = "temblor", fuerza = 0.35 },
	{ t = 11.88, tipo = "choque", tam = 1.5 },
	{ t = 11.88, tipo = "temblor", fuerza = 0.6 },
	{ t = 12.1, tipo = "polvo", quien = "A" },
	{ t = 12.1, tipo = "polvo", quien = "B" },
	{ t = 12.7, tipo = "choque", tam = 2.6 },
	{ t = 12.7, tipo = "temblor", fuerza = 1.0 },
	{ t = 12.7, tipo = "blanco", fuerza = 0.85 },
	{ t = 13.35, tipo = "polvo", quien = "A" },
	{ t = 13.35, tipo = "polvo", quien = "B" },
	{ t = 14.15, tipo = "choque", tam = 0.7, solo = "B" },
	{ t = 15.0, tipo = "polvo", quien = "B" },
	{ t = 15.2, tipo = "titulo", texto = "VENCE  AURORA", dur = 1.6 },
}

----------------------------------------------------------------------
-- Cámara: posición y punto de mira relativos al punto medio entre los dos luchadores
----------------------------------------------------------------------
C.Camara = {
	{ t = 0, pos = { 0, 4, 19 }, mira = { 0, 2, 0 }, fov = 50 },
	{ t = 2.2, pos = { -2, 3, 13 }, mira = { 0, 2.5, 0 }, fov = 50 },
	{ t = 2.9, pos = { -13, 3, 5 }, mira = { 3, 3, 0 }, fov = 55 },
	{ t = 3.4, pos = { 0, 3, 10 }, mira = { 0, 3, 0 }, fov = 55 },
	{ t = 3.6, pos = { 2.5, 3, 6.5 }, mira = { 0, 3.3, 0 }, fov = 45 },
	{ t = 4.6, pos = { -3, 2.6, 6 }, mira = { 0, 3.3, 0 }, fov = 45 },
	{ t = 5.3, pos = { 0, 3.5, 13 }, mira = { 0, 2.6, 0 }, fov = 50 },
	{ t = 6.0, pos = { 1.5, 3, 9 }, mira = { 0, 3, 0 }, fov = 50 },
	{ t = 7.0, pos = { -1, 3, 9.5 }, mira = { 0, 2.8, 0 }, fov = 52 },
	{ t = 7.9, pos = { 0, 4, 13 }, mira = { 0, 2.8, 0 }, fov = 52 },
	{ t = 8.5, pos = { 8, 2.5, 6 }, mira = { 3, 4, 0 }, fov = 45 },
	{ t = 9.2, pos = { 0, 3, 13 }, mira = { 0, 2.8, 0 }, fov = 55 },
	{ t = 9.8, pos = { -2.5, 3, 11 }, mira = { -2, 2.8, 0 }, fov = 50 },
	{ t = 10.4, pos = { -4, 2, 6 }, mira = { -6, 2.5, 0 }, fov = 45 },
	{ t = 10.95, pos = { -4, 2, 6 }, mira = { -6, 2.5, 0 }, fov = 45 },
	{ t = 11.15, pos = { 0, 3, 10 }, mira = { 0, 3, 0 }, fov = 55 },
	{ t = 11.9, pos = { 2, 2.5, 8 }, mira = { 0, 3.2, 0 }, fov = 50 },
	{ t = 12.3, pos = { 0, 1, 12 }, mira = { 0, 4.5, 0 }, fov = 55 },
	{ t = 12.7, pos = { 2, 6.5, 7 }, mira = { 0, 7, 0 }, fov = 45 },
	{ t = 13.2, pos = { -3.5, 6, 6.5 }, mira = { 0, 6.5, 0 }, fov = 45 },
	{ t = 13.5, pos = { 0, 3.5, 13 }, mira = { 0, 2.5, 0 }, fov = 52 },
	{ t = 14.3, pos = { -3, 2.5, 8 }, mira = { -2, 2.2, 0 }, fov = 48 },
	{ t = 15.3, pos = { 0, 4, 15 }, mira = { 0, 2.4, 0 }, fov = 50 },
	{ t = 16.5, pos = { 0, 6, 20 }, mira = { 0, 2.4, 0 }, fov = 50 },
}

-- Cámara lenta: entre t0 y t1 la escena va a "vel" (1 = normal)
C.Lento = {
	{ t0 = 3.57, t1 = 4.35, vel = 0.22 },
	{ t0 = 6.1, t1 = 6.22, vel = 0.4 },
	{ t0 = 9.7, t1 = 10.05, vel = 0.3 },
	{ t0 = 11.85, t1 = 12.0, vel = 0.35 },
	{ t0 = 12.62, t1 = 13.2, vel = 0.15 },
}

C.Duracion = 16.5

return C
