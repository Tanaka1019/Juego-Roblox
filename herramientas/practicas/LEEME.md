# Prácticas de entrenamiento (modelado, animación y VFX)

Lo aprendido está en la bóveda de Iván: `proyectos/roblox/conocimiento`.

- `espada2.py`: espada low-poly (990 tris) con UV, textura horneada (degradado + AO + bordes) → GLB.
  `blender -b --factory-startup --python espada2.py -- <carpeta>`
- `glb2luau.py`: GLB → código Luau que lo monta en Studio (Edit) con EditableMesh + SurfaceAppearance,
  para revisar modelos texturizados sin subirlos.
- `combo.lua`: combo R6 de 3 golpes como KeyframeSequence (poses + línea de tiempo + marcadores).
- `sheet_poses.js` / `grid.sh`: rejilla de poses en Edit. `play.js` / `grabar_p.sh`: lo reproduce en Play
  (RegisterKeyframeSequence) con estela, hitstop e impactos, y lo graba.
