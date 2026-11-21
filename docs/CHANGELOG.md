# Changelog

Registro estricto de todos los cambios de LARP.EXE. **Cada PR agrega su entrada aquí**, arriba de todo, con la misma versión que lleva en el título. Las reglas están en [versionado.md](versionado.md).

Formato de cada entrada:

```
## [X.Y.Z] - AAAA-MM-DD
PR: #N · Título del PR

### Agregado      (funciones o contenido nuevo)
### Cambiado      (cambios en algo que ya existía)
### Corregido     (errores arreglados)
### Eliminado     (cosas quitadas)
### Documentación (solo docs)
```

Solo se incluyen las secciones que apliquen.

## [0.1.3] - 2026-11-21
PR: #4 · Texturas de prototipo en el mapa de prueba

### Agregado
- Pack "Prototyping Textures 32px" de Emerald Eel (CC0) en `assets/textures/prototype/`, con mipmaps y sin compresión.
- Shader `proto_texture.gdshader`: proyecta la textura en coordenadas de mundo (sin UVs), con opción de pegarla al objeto para las cajas con física.

### Cambiado
- El mapa de prueba usa las texturas nuevas: cada tipo de elemento tiene su color (escalera ocre, rampa azul, rampa empinada roja, túnel a cuadros, edificio blanco, cajas amarillas).

### Eliminado
- El material de cuadrícula procedural (`dev_grid.gdshader`), reemplazado por las texturas.

## [0.1.2] - 2026-11-20
PR: #3 · Sistema de documentación y versionado

### Agregado
- Carpeta `docs/` centralizada con índice, changelog, reglas de versionado, roadmap, registro de decisiones y créditos internos.
- Comprobación automática en cada PR (`.github/workflows/pr-checks.yml`): título con `[X.Y.Z]`, entrada en el changelog y versión en `project.godot`.
- Plantilla de pull request con la lista de comprobación.
- Versión del juego en `project.godot` (`config/version`) y visible en el HUD.

## [0.1.1] - 2026-11-20
PR: #2 · Suavizar la cámara al subir y bajar escalones

### Corregido
- La cámara daba un tirón en cada escalón, como si la posición se reiniciara. Ahora sube y baja escalones de forma suave.

### Agregado
- Prueba automática que comprueba que la cámara no baja al subir la escalera.

## [0.1.0] - 2026-11-20
PR: #1 · Fase 1: movimiento en primera persona y mapa de prueba

### Agregado
- Proyecto de Godot 4.7 con física Jolt a 66 ticks e interpolación.
- Jugador con movimiento estilo shooter de los 2000: aceleración y fricción clásicas, control en el aire, bunny hop opcional, salto agachado, escalones, empujar objetos, noclip y reaparecer.
- Mapa de prueba con escalera, rampas, túnel, parkour, edificio y cajas con física.
- Material de cuadrícula procedural, niebla, cielo de atardecer y filtro retro de pantalla.
- HUD con mira, velocímetro y ayuda de controles.
- Pruebas automáticas de movimiento.
