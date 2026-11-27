# Dexgar's Classic Gun Game

Primer juego dentro de LARP.EXE y el lugar donde empieza el trabajo jugable. Por ahora todos sus sistemas base se definen y prueban en el **mapa de prototipo** (`scenes/maps/test_map.tscn`). Los mapas propios del juego llegan después.

"Dexgar" es el sobrenombre de Connie, creadora del juego.

## Concepto

| Campo | Valor |
| --- | --- |
| Género | Shooter en primera persona con varios modos |
| Jugadores | 2 a 8, en el servidor de un jugador (ver roadmap, fase 2) |
| Duración de partida | 5 a 10 minutos |
| Estética | La de LARP.EXE: 2000-2010, texturas de 32 px, filtro retro |
| Mapa actual | Mapa de prototipo |

## Modos de juego

| Modo | Jugadores | Equipos | Resumen | Victoria |
| --- | --- | --- | --- | --- |
| **FFA** (Gun Game clásico) | 2 o más | Todos contra todos | Todos empiezan con la primera arma de la lista; cada baja da la siguiente | Primera baja con la última arma |
| **Red vs Blue** | Número par mayor que 2 (4, 6, 8) | Rojo contra azul | Cada equipo recibe un set de armas aleatorio (arma principal y pistola, más el cuchillo), sin fuego amigo (D-038) | El primer equipo en llegar a 10 bajas por jugador, o el que tiene más al acabarse el tiempo |
| **Juggernaut** | 3 o más | Uno contra todos | Un jugador es el Juggernaut (más vida, arma propia) contra el resto | Por definir |
| **1v1** | Exactamente 2 | Uno contra uno | Duelo de Gun Game, en gg_india por defecto (D-040) | Al mejor de 3 rondas: gana quien gana dos |
| **Hidden and Seek** | Por definir | Buscadores contra escondidos | El mapa se llena de NPC civiles con comportamiento simple. Los escondidos imitan a los civiles; los buscadores los cazan y pierden vida si matan a un civil | Escondidos: sobrevivir hasta que acabe el tiempo, que depende del número de jugadores. Buscadores: eliminar a todos antes |
| **FBI** | Por definir | Agentes del FBI contra insurgentes | Como Red vs Blue, pero con armamento distinto para cada bando | Por definir |

El modo se elige al crear la partida, y el juego avisa si el número de jugadores no cumple sus requisitos.

## Movimiento propio del juego

- **Bunny hop solo con arma cuerpo a cuerpo:** saltar conserva la velocidad solo si el arma en mano es cuerpo a cuerpo. Con cualquier otra arma, cada salto limita la velocidad a la de correr. Está implementado desde 0.1.5 (`melee_equipped` en el jugador) y desde 0.1.11 lo activa el cuchillo.

## Sistemas base

Se definen en el mapa de prototipo en este orden. Cada uno entra en su propio PR `0.1.Z` y se marca aquí cuando está hecho.

| # | Sistema | Qué incluye | Depende de | Estado |
| --- | --- | --- | --- | --- |
| 1 | Vida y daño | Puntos de vida, recibir daño, morir, caída al vacío | — | Hecho (0.1.8) |
| 2 | Reaparición | Puntos de aparición en el mapa, tiempo de espera, protección breve al reaparecer | 1 | Hecho (0.1.9) |
| 3 | Armas | Arma en mano (modelo de vista), disparo instantáneo (hitscan), cadencia, munición y recarga, retroceso de cámara | 1 | Hecho (0.1.10 armas de fuego, 0.1.11 cuchillo) |
| 4 | Lista de armas | Orden de armas del Gun Game como datos editables, sin tocar código | 3 | Hecho (0.1.12); orden aleatorio por categorías en 0.1.20 |
| 5 | Progresión | Cada baja sube un nivel de arma; la baja con cuchillo baja un nivel a la víctima | 3, 4 | Hecho (0.1.13) |
| 6 | Partida | Inicio, condición de victoria (baja con la última arma), pantalla de fin y reinicio | 5 | Hecho (0.1.14) |
| 7 | HUD de juego | Vida, munición, arma actual y siguiente, nivel, registro de bajas | 1, 3, 5 | Hecho (0.1.15) |
| 8 | Sonido | Disparos, impactos, pasos, bajas, con estilo de la época | 3 | Hecho (0.1.16), sonidos provisionales |
| 9 | Multijugador | Todo lo anterior sincronizado en red; el host decide los impactos | Fase 2 del roadmap | Pendiente |
| 10 | Modos y reglas | Reglas de cada modo como piezas intercambiables, requisitos de jugadores, selección al crear partida | 6, 9 | Pendiente |
| 11 | Equipos | Bandos, colores, aparición por bando, fuego amigo; armamento distinto por bando (FBI) | 9, 10 | Pendiente |
| 12 | Juggernaut | Rol especial con más vida y arma propia | 10 | Pendiente |
| 13 | NPC civiles | Civiles con comportamiento simple (caminar, detenerse, sentarse, huir), penalización al buscador que mata a uno | 1, 10 | Pendiente |
| 14 | Hidden and Seek | Roles buscador y escondido, tiempo según jugadores, condición de victoria | 11, 13 | Pendiente |

Hasta que exista el multijugador, los sistemas 1 a 8 se prueban contra **blancos de práctica** (muñecos con vida que reaparecen) en el mapa de prototipo.

## Lista de armas

La lista vive en `data/gun_game/clasica.tres`. Para cambiarla, ábrela en Godot y, en el Inspector, arrastra armas de `data/weapons/` a **Weapons** y ordénalas. Quien consigue una baja con la última arma gana. También se puede cambiar cuántas bajas hacen falta para subir de nivel, el arma cuerpo a cuerpo que se lleva siempre y si una baja con ella baja un nivel a la víctima.

Cada arma tiene una **categoría** (campo *Category* en su `.tres`): Pistol, SMG, Shotgun, Automatic Rifle, Rifle o Melee. Con **Shuffle Each Round** activo, cada ronda sortea un orden nuevo (D-022 y D-023):

- Las categorías siguen siempre el orden de **Category Order**: Pistol → SMG → Shotgun → Automatic Rifle → Rifle → Melee.
- Dentro de cada categoría, el orden es al azar. Salen todas las armas de la lista, cada una una vez.
- El cuchillo es siempre el último nivel, además de llevarse siempre en mano.
- El sorteo usa una semilla: la misma semilla da el mismo orden, así el host podrá mandarlo a los clientes en red.

Con *Shuffle Each Round* apagado se usa el orden de **Weapons** tal cual.

| Categoría | Armas |
| --- | --- |
| Pistol | USP, USP Táctica |
| SMG | MAC-10 |
| Shotgun | Escopeta M1897 |
| Automatic Rifle | XM8, M4A1, AUG, AKM |
| Rifle | SCAR-H |
| Melee | Cuchillo |

## Cómo probarlo ahora

En el mapa de prototipo, **F3** empieza el Gun Game contra los blancos de práctica:

1. Todos reaparecen y hay una cuenta atrás de 3 s sin poder disparar.
2. Se sortea el orden de armas de la ronda. Se lleva el arma del nivel y el cuchillo; cada baja sube un nivel y suena el aviso de subir de nivel.
3. Una baja con la última arma gana. Si se acaban los 10 minutos, gana quien vaya más alto (y si empatan, quien tenga más bajas).
4. Sale la ventana de fin con el ganador, el tiempo y una tabla de nivel, bajas y muertes. A los 8 s empieza otra partida, con un orden de armas nuevo.

F3 otra vez termina el Gun Game y devuelve todas las armas. La cuenta atrás, el límite de tiempo y la pantalla de fin se ajustan en el nodo **GunGame** del mapa.

## Preguntas abiertas

- [x] ¿Cuántas armas tiene la lista y en qué orden? Las 10 armas, en orden aleatorio por categorías y el cuchillo al final (D-022, D-023).
- [ ] ¿Armas con disparo instantáneo, proyectiles o una mezcla? Por ahora todas son de disparo instantáneo (D-017).
- [x] Red vs Blue: set de armas aleatorio por equipo, gana el equipo con más bajas. 1v1: al mejor de 3 rondas de Gun Game.
- [ ] Juggernaut y FBI: ¿siguen la progresión de armas del Gun Game o usan armas fijas? ¿Cómo se gana?
- [ ] Juggernaut: ¿cuánta vida y qué arma tiene? ¿Quien mata al Juggernaut pasa a serlo?
- [ ] Hidden and Seek: ¿cuántos buscadores por jugadores?, ¿cuánta vida pierde un buscador al matar a un civil?, ¿cuánto tiempo por jugador?
- [ ] FBI: ¿qué armas tiene cada bando?
