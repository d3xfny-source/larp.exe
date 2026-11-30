# Documentación de LARP.EXE

Toda la documentación del proyecto vive en esta carpeta. Si algo cambia en el juego, en el plan o en una decisión, se actualiza aquí en el mismo pull request.

| Documento | Para qué sirve |
| --- | --- |
| [CHANGELOG.md](CHANGELOG.md) | Índice de changelogs por serie. El del prototipo es [changelog/0.1-prototipo.md](changelog/0.1-prototipo.md); todo PR lo actualiza. |
| [versionado.md](versionado.md) | Reglas de versiones `[X.Y.Z]`, nombres de PR y qué revisar antes de hacer merge. |
| [roadmap.md](roadmap.md) | Fases del prototipo, qué está hecho y qué sigue. |
| [juegos/](juegos/) | Fichas de los juegos hechos dentro de LARP.EXE, empezando por [Dexgar's Classic Gun Game](juegos/dexgars-classic-gun-game.md). |
| [mapas/](mapas/) | Fichas de los mapas: [gg_azotea](mapas/gg_azotea.md) y [gg_india](mapas/gg_india.md). |
| [decisiones.md](decisiones.md) | Registro de decisiones de diseño y tecnología, con fecha y motivo. |
| [arte.md](arte.md) | Guía de dirección artística: look Source, paleta, fuentes, límites de modelos y texturas. |
| [CREDITOS.md](CREDITOS.md) | Créditos internos de assets y herramientas de terceros. La ventana Créditos del juego se arma con este archivo. |
| [trucos.md](trucos.md) | TRAMPAS.EXE, el menú externo de trucos para trollear amigos: cómo se usa y cómo se arma. **No va dentro de los zips.** |
| [jugar-con-amigos.md](jugar-con-amigos.md) | Guía para abrir las builds y jugar por internet (playit.gg o Tailscale). Va dentro de cada zip. |

## Reglas rápidas

1. Cada PR empieza su título con la versión: `[0.1.4] Descripción corta`. Todo el prototipo es `0.1.x`.
2. Cada PR agrega su entrada en el changelog de su serie (`changelog/0.1-prototipo.md`) con esa misma versión.
3. Cada PR sube `config/version` en `project.godot` a esa versión.
4. Si el PR agrega algo de terceros (texturas, sonidos, fuentes, código), se anota en `CREDITOS.md`.
5. Si el PR cambia el plan o toma una decisión importante, se actualiza `roadmap.md` o `decisiones.md`.

Las reglas 1 a 3 las comprueba GitHub automáticamente en cada PR (ver [versionado.md](versionado.md)).

> Godot ignora esta carpeta gracias al archivo `.gdignore`, así que no aparece en el editor.
