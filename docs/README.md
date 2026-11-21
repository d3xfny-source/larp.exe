# Documentación de LARP.EXE

Toda la documentación del proyecto vive en esta carpeta. Si algo cambia en el juego, en el plan o en una decisión, se actualiza aquí en el mismo pull request.

| Documento | Para qué sirve |
| --- | --- |
| [CHANGELOG.md](CHANGELOG.md) | Registro estricto de cada versión y cada cambio. Todo PR lo actualiza. |
| [versionado.md](versionado.md) | Reglas de versiones `[X.Y.Z]`, nombres de PR y qué revisar antes de hacer merge. |
| [roadmap.md](roadmap.md) | Fases del prototipo, qué está hecho y qué sigue. |
| [decisiones.md](decisiones.md) | Registro de decisiones de diseño y tecnología, con fecha y motivo. |
| [CREDITOS.md](CREDITOS.md) | Créditos internos de assets y herramientas de terceros. Base para la futura pantalla de créditos. |

## Reglas rápidas

1. Cada PR empieza su título con la versión: `[0.1.2] Descripción corta`.
2. Cada PR agrega su entrada en `CHANGELOG.md` con esa misma versión.
3. Cada PR sube `config/version` en `project.godot` a esa versión.
4. Si el PR agrega algo de terceros (texturas, sonidos, fuentes, código), se anota en `CREDITOS.md`.
5. Si el PR cambia el plan o toma una decisión importante, se actualiza `roadmap.md` o `decisiones.md`.

Las reglas 1 a 3 las comprueba GitHub automáticamente en cada PR (ver [versionado.md](versionado.md)).

> Godot ignora esta carpeta gracias al archivo `.gdignore`, así que no aparece en el editor.
