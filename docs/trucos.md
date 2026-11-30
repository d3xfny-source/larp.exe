# TRAMPAS.EXE: trucos para trollear amigos

TRAMPAS.EXE es un programa externo, aparte del juego, que cambia lo que pasa **en tu PC**: ves a todos a través de las paredes, tu mira va sola hacia los enemigos, no te quedas sin balas, corres más rápido. El host sigue decidiendo los impactos y las bajas, y los demás jugadores no ven ningún menú. Decisión: [D-044](decisiones.md).

> **No va dentro de los zips del juego ni en los Releases.** Se arma a mano en tu PC (ver abajo) para que los amigos no lo tengan.

## Cómo se usa

1. Arma los ejecutables (una vez por versión): `tools/build/exportar_trucos.sh /ruta/a/godot`. Salen en `build/trucos/linux/TRAMPAS.EXE.x86_64` y `build/trucos/windows/TRAMPAS.EXE.exe`.
2. Abre TRAMPAS.EXE. La primera vez, elige con «…» el archivo del juego (`LARP.EXE.x86_64` en Linux, `LARP.EXE.exe` en Windows). Si dejas TRAMPAS.EXE en la misma carpeta que el juego, lo encuentra solo.
3. Aprieta **ABRIR LARP.EXE CON TRUCOS**. Eso abre el juego con `-- --trucos`; a mano sería `./LARP.EXE.x86_64 -- --trucos`.
4. Cuando arriba diga **● CONECTADO AL JUEGO**, marca lo que quieras. Cada cambio llega al instante y sirve en Practicar, en pantalla dividida y en cualquier servidor.

Sin `--trucos` el juego no abre ningún puerto y no hace nada distinto, aunque alguien tenga la misma build.

## Qué hace cada cosa

| Opción | Efecto |
| --- | --- |
| Wallhack | Un contorno rojo (o del color del equipo) sobre cada enemigo, visible a través de paredes, y su nombre también. |
| Aimbot | La mira se va sola al enemigo visible más cercano a tu mira, dentro del campo que elijas. Por defecto solo mientras disparas; con «Apuntar sin disparar» siempre. Cabeza o pecho. «Suavizado» lo hace menos obvio (0 = salta de golpe). Compensa el retroceso del arma. |
| Triggerbot | Dispara solo cuando tu mira ya está sobre un enemigo. |
| Sin recarga | El cargador nunca se gasta. |
| Sin retroceso ni dispersión | Las balas van justo al centro de la mira y la cámara no salta. |
| Disparo rápido | Mucho menos tiempo entre disparos, también con armas de uno en uno y con el cuchillo. |
| Velocidad, salto, gravedad | Multiplicadores (1 = normal). |
| Bunny hop | Saltar sin perder velocidad con cualquier arma. |
| Modo dios | No recibes daño. |
| Acciones | Teletransportarte junto al enemigo más cercano, llenar munición, curarte, noclip (volar). |

## Opciones avanzadas (0.1.40, programa ONYX)

El programa nuevo vive en [onyxengine](https://github.com/d3xfny-source/onyxengine) y usa el mismo puente. Estas opciones solo las trae él:

| Opción | Efecto |
| --- | --- |
| Radar | Mapa 2D de todos los jugadores (posición, mirada, equipo, vida), girando contigo si quieres. |
| Lista de jugadores | Vida, distancia y bando de cada uno, con botones para teletransportarte junto a él o **marcarlo**: el aimbot lo persigue aunque esté fuera del campo. |
| Objetivo del aimbot | El más cercano a la mira o el más cercano a ti. |
| Humanizado | El aimbot tarda en reaccionar, gira con velocidad limitada y tiembla un poco. |
| Spinbot / anti-aim | Los demás te ven girando sin parar o mirando al cielo y al suelo. Tú ves normal. |
| Bunny hop automático, salto en el aire, sin daño de caída, velocidad del noclip | Movimiento. |
| Chat | Escribir un mensaje en el chat desde el programa. |

## Reglas

- Mientras haya algún truco puesto, **los logros no cuentan**. Si apagas todos, vuelven a contar.
- Los bots y los demás jugadores no reciben los trucos: solo el jugador humano de este PC.
- El puente escucha solo en `127.0.0.1:27961` y corta a quien no empiece con el saludo `LARP-TRUCOS 1`.
- Para agregar un truco nuevo: la opción va en `CheatBridge.DEFAULTS`, se aplica donde corresponda (jugador, arma o `CheatBridge`) y se agrega a `SECTIONS` de `trucos/main.gd`. `tests/test_cheats.gd` revisa que el puerto, el saludo y los nombres de las opciones coincidan en los dos lados.
