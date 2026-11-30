# Puente de trucos

El juego trae un puente para que un programa externo controle trucos **en tu PC** (ves a todos a través de las paredes, tu mira va sola hacia los enemigos, no te quedas sin balas, corres más rápido…). El host sigue decidiendo los impactos y las bajas, y los demás jugadores no ven ningún menú. Decisiones: [D-044](decisiones.md), [D-045](decisiones.md) y [D-047](decisiones.md). El juego no trae ningún programa que lo use: el cliente vive fuera de este repo.

## Cómo se enciende

Está **apagado**. Solo escucha si el juego se abre con `-- --trucos` (por ejemplo `./LARP.EXE.x86_64 -- --trucos`). Entonces abre el puerto `27961` solo en `127.0.0.1` y exige un saludo antes de aceptar órdenes. Sin ese argumento no abre ningún puerto y no hace nada distinto, aunque alguien tenga la misma build.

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
| Radar | El puente manda cada 0,1 s la posición, mirada, equipo y vida de todos a quien se suscribe (`subscribe: radar`). |
| Órdenes por jugador | `teleport_to` (ir junto a él) y `lock` (**marcarlo**: el aimbot lo persigue aunque esté fuera del campo). |
| Objetivo del aimbot | El más cercano a la mira o el más cercano a ti. |
| Humanizado | El aimbot tarda en reaccionar, gira con velocidad limitada y tiembla un poco. |
| Spinbot / anti-aim | Los demás te ven girando sin parar o mirando al cielo y al suelo. Tú ves normal. |
| Bunny hop automático, salto en el aire, sin daño de caída, velocidad del noclip | Movimiento. |
| Chat | `say`: escribir un mensaje en el chat. |

## Cómo se habla con el puente

Líneas de JSON terminadas en `\n` por TCP. La primera línea del cliente debe ser el saludo `LARP-TRUCOS 1`; el juego lo devuelve y, si no coincide, corta la conexión.

- `{"set": {"speed": 2.0, "wallhack": true}}` cambia opciones (las desconocidas se ignoran y los números se ajustan a su rango). `{"reset": true}` deja todo en reposo.
- `{"do": "teleport"}` ejecuta una acción de una vez (`teleport`, `refill`, `heal`, `noclip`, `teleport_to`, `lock`, `say`); los argumentos van en `"args"`.
- `{"subscribe": "radar"}` pide el radar; `{"subscribe": false}` lo apaga.
- El juego responde a cada orden con `{"ok": true, "state": {...}}` y manda `{"event": "state", ...}` cada segundo y `{"event": "radar", ...}` si hay suscripción.

Las opciones y sus rangos están en `CheatBridge.DEFAULTS` y `CheatBridge.LIMITS` (`scripts/autoload/cheat_bridge.gd`).

## Reglas

- Mientras haya algún truco puesto, **los logros no cuentan**. Si se apagan todos, vuelven a contar.
- Los bots y los demás jugadores no reciben los trucos: solo el jugador humano de este PC.
- Para agregar un truco: la opción va en `CheatBridge.DEFAULTS` (y en `LIMITS` si es un número), se aplica donde corresponda (jugador, arma o `CheatBridge`) y se prueba en `tests/test_cheats.gd`.
