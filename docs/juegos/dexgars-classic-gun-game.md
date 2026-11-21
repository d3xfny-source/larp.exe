# Dexgar's Classic Gun Game

Primer juego dentro de LARP.EXE y el lugar donde empieza el trabajo jugable. Por ahora todos sus sistemas base se definen y prueban en el **mapa de prototipo** (`scenes/maps/test_map.tscn`). Los mapas propios del juego llegan después.

> **Supuesto a confirmar:** se toma "Gun Game" como el modo clásico de los shooters de los 2000. Todos empiezan con la primera arma de una lista, cada baja te pasa a la siguiente y gana quien consigue una baja con la última. Si la idea es otra, esta ficha se ajusta.

## Concepto

| Campo | Valor |
| --- | --- |
| Género | Shooter en primera persona, todos contra todos |
| Jugadores | 2 a 8, en el servidor de un jugador (ver roadmap, fase 2) |
| Duración de partida | 5 a 10 minutos |
| Estética | La de LARP.EXE: 2000-2010, texturas de 32 px, filtro retro |
| Mapa actual | Mapa de prototipo |

## Sistemas base

Se definen en el mapa de prototipo en este orden. Cada uno entra en su propio PR `0.1.Z` y se marca aquí cuando está hecho.

| # | Sistema | Qué incluye | Depende de | Estado |
| --- | --- | --- | --- | --- |
| 1 | Vida y daño | Puntos de vida, recibir daño, morir, caída al vacío | — | Pendiente |
| 2 | Reaparición | Puntos de aparición en el mapa, tiempo de espera, protección breve al reaparecer | 1 | Pendiente |
| 3 | Armas | Arma en mano (modelo de vista), disparo instantáneo (hitscan), cadencia, munición y recarga, retroceso de cámara | 1 | Pendiente |
| 4 | Lista de armas | Orden de armas del Gun Game como datos editables, sin tocar código | 3 | Pendiente |
| 5 | Progresión | Cada baja sube un nivel de arma; la baja con cuchillo baja un nivel a la víctima | 3, 4 | Pendiente |
| 6 | Partida | Inicio, condición de victoria (baja con la última arma), pantalla de fin y reinicio | 5 | Pendiente |
| 7 | HUD de juego | Vida, munición, arma actual y siguiente, nivel, registro de bajas | 1, 3, 5 | Pendiente |
| 8 | Sonido | Disparos, impactos, pasos, bajas, con estilo de la época | 3 | Pendiente |
| 9 | Multijugador | Todo lo anterior sincronizado en red; el host decide los impactos | Fase 2 del roadmap | Pendiente |

Hasta que exista el multijugador, los sistemas 1 a 8 se prueban contra **blancos de práctica** (muñecos con vida que reaparecen) en el mapa de prototipo.

## Preguntas abiertas

- [ ] ¿Se confirma el modo Gun Game clásico o es otra idea?
- [ ] ¿Cuántas armas tiene la lista y cuáles? Por ejemplo: pistola, escopeta, subfusil, rifle, francotirador y cuchillo.
- [ ] ¿Armas con disparo instantáneo, proyectiles o una mezcla?
- [ ] ¿Quién es Dexgar? ¿Aparece en el juego, por ejemplo como presentador o en el logo?
