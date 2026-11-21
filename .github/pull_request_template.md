<!-- El título del PR debe empezar con la versión: [X.Y.Z] Descripción corta -->

## Qué cambia

## Cómo probarlo

## Lista de comprobación

- [ ] El título empieza con `[X.Y.Z]` (ver `docs/versionado.md`).
- [ ] Agregué la entrada `## [X.Y.Z] - AAAA-MM-DD` arriba de todo en el changelog de la serie (`docs/changelog/0.1-prototipo.md` durante el prototipo).
- [ ] Cambié `config/version` en `project.godot` a `X.Y.Z`.
- [ ] Si agregué algo de terceros, lo anoté con su licencia en `docs/CREDITOS.md`.
- [ ] Si cambió el plan o tomé una decisión importante, actualicé `docs/roadmap.md` o `docs/decisiones.md`.
- [ ] Las pruebas pasan: `godot --headless --script tests/test_movement.gd`.
