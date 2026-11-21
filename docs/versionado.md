# Versionado

LARP.EXE usa versiones con el formato `X.Y.Z`, inspirado en [Semantic Versioning](https://semver.org/lang/es/).

| Número | Cuándo sube | Ejemplo |
| --- | --- | --- |
| **X** (mayor) | Lanzamientos grandes. Se queda en `0` mientras el juego no se publique. | `0.4.2` → `1.0.0` |
| **Y** (serie) | Al cambiar de etapa del proyecto. **Todo el prototipo es la serie `0.1`**, incluidas sus cinco fases. | `0.1.57` → `0.2.0` |
| **Z** (cambio) | Cada PR. Sube de uno en uno, sin límite (`0.1.9` → `0.1.10`). | `0.1.3` → `0.1.4` |

## El prototipo vive en 0.1.x

Mientras dure el prototipo, todas las versiones son `0.1.Z`. Pasar de una fase del [roadmap](roadmap.md) a otra **no** cambia el segundo número: la fase se anota en cada entrada del changelog (`Fase N`). La serie `0.2` se abrirá solo cuando se decida la siguiente etapa al terminar el prototipo.

Cada PR que se hace merge a `main` es una versión nueva. No hay dos PR con la misma versión.

## Reglas de cada PR

1. **Título:** empieza con la versión entre corchetes, un espacio y la descripción.
   - Bien: `[0.1.4] Changelog del prototipo y juego base`
   - Mal: `Sistema de documentación`, `0.1.2 Docs`, `[v0.1.2] Docs`
2. **Changelog:** agrega una sección nueva arriba de todo en el changelog de su serie, con el formato `## [X.Y.Z] - AAAA-MM-DD`. Para el prototipo es [changelog/0.1-prototipo.md](changelog/0.1-prototipo.md). El índice de series está en [CHANGELOG.md](CHANGELOG.md).
3. **Versión del juego:** cambia `config/version="X.Y.Z"` en `project.godot`. Es la versión que se ve en el HUD del juego.
4. **Créditos:** si entra cualquier asset o código de terceros, se anota en [CREDITOS.md](CREDITOS.md) con su licencia.
5. **Pruebas:** `godot --headless --script tests/test_movement.gd` `godot --headless --script tests/test_options.gd` `godot --headless --script tests/test_health.gd` `godot --headless --script tests/test_weapons.gd` `godot --headless --script tests/test_gun_game.gd` `godot --headless --script tests/test_hud.gd` y `godot --headless --script tests/test_sound.gd` tienen que terminar en "TODAS LAS PRUEBAS PASARON".

## Comprobación automática

El workflow `.github/workflows/pr-checks.yml` revisa cada PR y falla si:

- el título no empieza con `[X.Y.Z] `;
- la primera entrada de `docs/changelog/X.Y-*.md` no es `## [X.Y.Z]` con esa versión;
- `config/version` en `project.godot` no es esa versión;
- la versión no es mayor que la que hay en `main`.

El script que hace la revisión es `tools/ci/check_pr.py`. Si cambias el título del PR, la comprobación se vuelve a ejecutar sola.

## PR que dependen de otros

Si un PR se construyó encima de otro que aún no está en `main`, el de versión menor se hace merge primero. Por ejemplo, `[0.1.1]` antes que `[0.1.2]`.
