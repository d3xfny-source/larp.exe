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

## Fuera del prototipo

Cuentas de usuario, navegador de servidores, scripting para creadores, avatares, workshop dentro del juego, Steam, móvil y chat de voz. Se revisan en la fase 5.

## Pendientes de la fase 1

- [ ] Confirmar con pruebas en la PC de Connie que el movimiento se siente bien.
- [x] Bunny hop: solo con arma cuerpo a cuerpo (D-012).
- [x] Salto más alto: unos 0,97 m (D-012).
- [ ] Menú de opciones gráficas básico (sombras, efectos) para tarjetas modestas.

El plan completo y detallado está en el documento de planificación del proyecto; este archivo es la versión que vive con el código.
