# LARP.EXE

Sandbox multijugador con la estética de los juegos de 2000 a 2010. Se juega con amigos en un servidor alojado en la PC de uno de ellos, y los jugadores crean sus propias experiencias (archivos `.larp`).

Proyecto hecho con **Godot 4.7** (se probó con 4.7.2).

## Cómo abrirlo

1. Descarga Godot 4.7.2 (versión estándar, no la de .NET) desde [godotengine.org](https://godotengine.org/download).
2. En el gestor de proyectos de Godot pulsa **Importar** y elige el archivo `project.godot` de esta carpeta.
3. Pulsa **F5** (o el botón de reproducir) para jugar en el mapa de prueba.

## Builds para jugar con amigos

Cada merge a `main` arma el juego para Linux y Windows y sube los zips a **Releases** en GitHub, uno por versión (`v0.1.Z`). También se puede lanzar a mano desde la pestaña **Actions**, workflow **Builds**, con **Run workflow**. Cada zip trae un solo ejecutable y la guía [jugar con amigos](docs/jugar-con-amigos.md) (playit.gg o Tailscale, para Starlink).

Para armarlas en tu PC hacen falta las plantillas de exportación de Godot 4.7.2:

```
tools/build/exportar.sh /ruta/a/godot
```

## Controles

| Tecla | Acción |
| --- | --- |
| WASD | Moverse |
| Espacio | Saltar |
| Shift | Correr |
| Ctrl o C | Agacharse |
| V | Noclip (volar atravesando paredes) |
| Clic izquierdo | Disparar o cortar con el cuchillo |
| Clic derecho | Ataque fuerte con el cuchillo |
| R | Recargar |
| 1-9 o rueda del ratón | Cambiar de arma (0 saca el cuchillo) |
| Q | Volver al arma anterior |
| K | Reaparecer |
| Esc | Menú de pausa y opciones: sensibilidad, campo de visión, volumen, sombras, SSAO y filtro retro |
| F1 | Mostrar u ocultar la ayuda |
| F2 | Activar o quitar el filtro retro |
| F3 | Empezar o terminar el Gun Game contra los blancos de práctica |
| Y | Escribir en el chat (en red) |
| Tab | Ver la lista de jugadores con su ping |
| F5 | Cámara en tercera persona (para ver el cuerpo del jugador) |

### Mando (DualSense de PS5, DualShock 4 o Xbox)

Se conecta por USB o Bluetooth y funciona sin configurar nada. Los nombres son los de PlayStation; en un mando de Xbox, Cruz = A, Círculo = B, Cuadrado = X y Triángulo = Y.

| Botón | Acción |
| --- | --- |
| Stick izquierdo | Moverse |
| Stick derecho | Mirar |
| L3 | Correr |
| Cruz | Saltar |
| Círculo o R3 | Agacharse (en el menú, Círculo lo cierra) |
| R2 | Disparar o cortar con el cuchillo |
| L2 | Ataque fuerte con el cuchillo |
| Cuadrado | Recargar |
| Triángulo | Volver al arma anterior |
| R1 / L1 o cruceta derecha / izquierda | Cambiar de arma |
| Cruceta abajo | Sacar el cuchillo |
| Options | Menú de pausa (la cruceta y Cruz lo manejan) |
| Create | Mostrar u ocultar la ayuda |
| Panel táctil (clic) | Empezar o terminar el Gun Game |

En el menú de pausa, el grupo **Mando** tiene la sensibilidad del stick, invertir la vista vertical y la vibración. Los gatillos adaptativos, la barra de luz y el panel táctil como superficie no se usan (Godot no los soporta).

## Estado actual: fase 1, moverse, mirar y disparar

- Menú principal: elige tu nombre, crea un servidor (puerto 7777, eligiendo el modo de juego) o únete con la dirección del host (IP, nombre de host o dirección de playit.gg). "Practicar" abre el mapa sin red y "2 jugadores" lo abre en pantalla dividida (izquierda teclado y ratón, derecha mando). Todos tienen que jugar con la misma versión: el host rechaza a quien tenga otra, y si el host cierra o se cae, el menú dice por qué.
- Logros: 26 logros (4 ocultos y 9 especiales, como Konami o Rage Quit) que se guardan en tu PC y cuentan solo en partidas de Gun Game. Se ven en "Logros" del menú principal. La lista se edita en `data/achievements/logros.json`.
- Movimiento en primera persona al estilo de los shooters de los 2000: aceleración y fricción clásicas, control en el aire con "strafe", bunny hop solo con arma cuerpo a cuerpo, salto agachado que recoge las piernas, subir escalones y noclip.
- Mapa de prueba con escalera, rampa suave, rampa demasiado empinada, túnel bajo, bloques de parkour, un edificio y cajas que se pueden empujar.
- Vida, daño por caída, zonas de daño, muerte y reaparición en ocho puntos del mapa con protección corta.
- Nueve armas de fuego con disparo instantáneo, recarga y retroceso, un cuchillo con brazos animados (con él funciona el bunny hop), y una galería de tiro con blancos de práctica. Las armas se ajustan en `data/weapons/*.tres` desde el Inspector.
- Texturas de prototipo de 32 px ([Emerald Eel](https://emerald-eel.itch.io/prototyping-textures-32px), CC0) y un filtro de pantalla con viñeta, grano y leve corrimiento de color.

### Ajustar cómo se siente el movimiento

Abre `scenes/player/player.tscn`, selecciona el nodo **Player** y cambia los valores en el Inspector. Están agrupados en Velocidades, Aceleración, Salto y gravedad, Cuerpo y Cámara (la sensibilidad y el campo de visión están en el menú de ESC), y cada uno tiene una descripción al pasar el ratón por encima. Por ejemplo, `jump_velocity` cambia la altura del salto. El bunny hop solo funciona con arma cuerpo a cuerpo; para probarlo sin armas, marca `melee_equipped`.

## Documentación

Toda la documentación está en [`docs/`](docs/README.md): [changelog del prototipo](docs/changelog/0.1-prototipo.md), [reglas de versionado](docs/versionado.md), [roadmap](docs/roadmap.md), [decisiones](docs/decisiones.md) y [créditos](docs/CREDITOS.md).

Todo el prototipo vive en la serie 0.1.x. Cada PR lleva la versión en el título, por ejemplo `[0.1.4] Mi cambio`, y actualiza el changelog. GitHub lo comprueba automáticamente.

## Estructura

| Carpeta | Contenido |
| --- | --- |
| `scenes/player/` | Jugador y su lógica de movimiento |
| `scenes/maps/` | Mapas. `test_map.tscn` es el mapa de prueba |
| `scenes/ui/` | Interfaz (mira, velocímetro, ayuda, filtro retro) |
| `assets/shaders/` | Material de texturas de prototipo y filtro de pantalla |
| `assets/textures/` | Texturas (ver créditos en `docs/CREDITOS.md`) |
| `assets/models/` | Modelos de armas y brazos (ver créditos en `docs/CREDITOS.md`) |
| `scripts/autoload/` | Registro de controles |
| `tools/` | Scripts de apoyo, como el generador del mapa de prueba |
| `tests/` | Pruebas automáticas |
| `docs/` | Documentación del proyecto |
| `tools/ci/` | Comprobaciones automáticas de los PR |

## Para desarrollo

Regenerar el mapa de prueba (borra los cambios hechos a mano en `test_map.tscn`):

```
godot --headless --script tools/build_test_map.gd
```

Ejecutar las pruebas de movimiento, opciones, vida, armas, Gun Game, HUD y sonido:

```
godot --headless --script tests/test_movement.gd
godot --headless --script tests/test_options.gd
godot --headless --script tests/test_health.gd
godot --headless --script tests/test_weapons.gd
godot --headless --script tests/test_gun_game.gd
godot --headless --script tests/test_hud.gd
godot --headless --script tests/test_sound.gd
```
