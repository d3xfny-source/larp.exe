# Roadmap

Plan de prototipado de LARP.EXE. La pregunta que responde el prototipo es: **¿es divertido jugar con amigos en un sandbox con física, en un servidor alojado en la PC de uno de ellos?**

Cada fase termina en algo jugable y un hito que decide si se sigue. Los tiempos son orientativos, a ritmo de hobby. **Todo el prototipo vive en la serie 0.1.x**: las fases no cambian el número de versión, se anotan en el [changelog](changelog/0.1-prototipo.md).

| Fase | Versiones | Contenido | Hito | Estado |
| --- | --- | --- | --- | --- |
| 0. Preparación | — | Repositorio, Godot 4.7, estructura del proyecto | El código se puede abrir y probar | Hecha |
| 1. Moverse y mirar | 0.1.0 – actual | Movimiento en primera persona estilo 2000, mapa de prueba con look de la época | Caminar por el mapa se siente bien | En curso |
| 2. Jugar juntos | 0.1.x | Crear servidor y unirse por IP, jugadores sincronizados, nombres y chat | Tres amigos se ven moverse en el mismo mapa sin tirones | Pendiente |
| 3. Sandbox con física | 0.1.x | Menú para aparecer objetos, agarrar y lanzar, soldar, congelar y borrar | 30 minutos haciendo tonterías con amigos es divertido | Pendiente |
| 4. Editor y experiencias | 0.1.x | Editor interno, archivos `.larp`, el host los envía al conectarse | Un amigo crea un minijuego y los demás lo juegan | Pendiente |
| 5. Prueba y decisión | 0.1.x | Sesiones con amigos, notas de qué funciona y qué frustra | Decidir qué sigue y qué se corta | Pendiente |

## Juego base: Dexgar's Classic Gun Game

El primer juego dentro de LARP.EXE se llama **Dexgar's Classic Gun Game**. Es donde se empieza a trabajar el contenido jugable y tendrá seis modos: FFA, Red vs Blue, Juggernaut, 1v1, Hidden and Seek y FBI. Por ahora todos sus sistemas base se definen y prueban en el mapa de prototipo. La ficha completa está en [juegos/dexgars-classic-gun-game.md](juegos/dexgars-classic-gun-game.md).

## Camino a la alpha (0.1.20 → 0.2.0)

La alpha es Dexgar's Classic Gun Game en red entre amigos, con FFA, Red vs Blue y 1v1, y builds de Windows y Linux. El sandbox, el editor y los demás modos quedan para después. Un PR por versión, siempre sobre main.

| Versión | Qué se hace | Estado |
| --- | --- | --- |
| 0.1.20 | Categorías de armas y orden aleatorio por ronda | Hecho |
| 0.1.21 | Menú principal: crear servidor, unirse por IP, nombre, opciones | Hecho |
| 0.1.22 | Identidad del menú: logo, ícono y fondo | Hecho |
| 0.1.23 | Modelo de jugador en tercera persona con animaciones | Hecho |
| 0.1.24 | Jugadores en red: verse moverse, agacharse y saltar | Hecho |
| 0.1.25 | Chat de texto y lista de jugadores con ping (Tab) | Hecho |
| 0.1.26 | Combate en red: el host valida los disparos | Hecho |
| 0.1.27 | Gun Game FFA en red | Hecho |
| 0.1.28 | Pantalla dividida local para dos | Hecho |
| 0.1.29 | Robustez de la red: versión, salidas y caídas del host | Hecho |
| 0.1.30 | Builds de Windows y Linux, créditos en el juego y guía para jugar con amigos | Hecho |
| — | Prueba 1 con amigos (FFA) | Pendiente |
| 0.1.31 | Sistema de modos: el host elige el modo y se respetan sus jugadores | Hecho |
| 0.1.35 | Mapas de Gun Game: [gg_azotea](mapas/gg_azotea.md) y [gg_india](mapas/gg_india.md) para duelos | Hecho |
| 0.1.36 | Red vs Blue: equipos, set de armas al azar por equipo y meta de bajas | Hecho |
| 0.1.37 | 1v1 al mejor de 3 rondas, el host elige el mapa y arreglo de FPS al disparar | Hecho |
| 0.1.38 | Bots para practicar y para rellenar servidores | Hecho |
| 0.1.39 | TRAMPAS.EXE: menú externo de trucos (wallhack, aimbot, sin recarga, velocidad…) para trollear amigos | Hecho |
| 0.1.40 | Trucos avanzados: radar, spinbot, humanizado y marcar enemigos | Hecho |
| 0.1.41 | Arreglos de la partida con bots: niveles al azar, sonidos de los demás y opciones gráficas | Hecho |
| 0.1.42 | Se borra TRAMPAS.EXE y los docs ya no nombran programas externos al juego | Hecho |
| 0.1.43 – 0.1.44 | Texturas del resto y pulido | Pendiente |
| — | Prueba 2 con los tres modos | Pendiente |
| 0.2.0 | Alpha, con su propio changelog y la etiqueta `v0.2.0-alpha` | Pendiente |

## Fuera del prototipo

Cuentas de usuario, navegador de servidores, scripting para creadores, avatares, workshop dentro del juego, Steam, móvil y chat de voz. Se revisan en la fase 5.

## Pendientes de la fase 1

- [ ] Confirmar con pruebas en la PC de Connie que el movimiento se siente bien.
- [x] Bunny hop: solo con arma cuerpo a cuerpo (D-012).
- [x] Salto más alto: unos 0,97 m (D-012).
- [ ] Menú de opciones gráficas básico (sombras, efectos) para tarjetas modestas.

El plan completo y detallado está en el documento de planificación del proyecto; este archivo es la versión que vive con el código.
