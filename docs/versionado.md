# Versionado

LARP.EXE usa versiones con el formato `X.Y.Z`, inspirado en [Semantic Versioning](https://semver.org/lang/es/).

| Número | Cuándo sube | Ejemplo |
| --- | --- | --- |
| **X** (mayor) | Lanzamientos grandes. Se queda en `0` mientras el juego sea un prototipo. | `0.4.2` → `1.0.0` |
| **Y** (menor) | Al empezar una nueva fase del roadmap o agregar una función grande. Z vuelve a 0. | `0.1.5` → `0.2.0` |
| **Z** (parche) | Cualquier otro cambio: correcciones, ajustes, documentación, assets. | `0.1.1` → `0.1.2` |

Cada PR que se hace merge a `main` es una versión nueva. No hay dos PR con la misma versión.

## Reglas de cada PR

1. **Título:** empieza con la versión entre corchetes, un espacio y la descripción.
   - Bien: `[0.1.2] Sistema de documentación y versionado`
   - Mal: `Sistema de documentación`, `0.1.2 Docs`, `[v0.1.2] Docs`
2. **Changelog:** agrega una sección nueva arriba de todo en [CHANGELOG.md](CHANGELOG.md) con el formato `## [X.Y.Z] - AAAA-MM-DD`.
3. **Versión del juego:** cambia `config/version="X.Y.Z"` en `project.godot`. Es la versión que se ve en el HUD del juego.
4. **Créditos:** si entra cualquier asset o código de terceros, se anota en [CREDITOS.md](CREDITOS.md) con su licencia.
5. **Pruebas:** `godot --headless --script tests/test_movement.gd` tiene que terminar en "TODAS LAS PRUEBAS PASARON".

## Comprobación automática

El workflow `.github/workflows/pr-checks.yml` revisa cada PR y falla si:

- el título no empieza con `[X.Y.Z] `;
- `docs/CHANGELOG.md` no tiene una sección `## [X.Y.Z]` con esa versión;
- `config/version` en `project.godot` no es esa versión;
- la versión no es mayor que la que hay en `main`.

El script que hace la revisión es `tools/ci/check_pr.py`. Si cambias el título del PR, la comprobación se vuelve a ejecutar sola.

## PR que dependen de otros

Si un PR se construyó encima de otro que aún no está en `main`, el de versión menor se hace merge primero. Por ejemplo, `[0.1.1]` antes que `[0.1.2]`.
