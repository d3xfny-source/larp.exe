# Registro de decisiones

Decisiones de diseño y tecnología, de la más reciente a la más antigua. Cada entrada dice qué se decidió, por qué y qué alternativas se descartaron. Si una decisión se cambia, no se borra: se agrega una nueva entrada que la reemplaza.

## D-042 · 2026-11-27 · El panel táctil del DualSense no dispara como ratón
**Decisión:** mientras el panel táctil de un mando está apretado, y 250 ms después de soltarlo, el jugador que usa el ratón no dispara ni ataca (`Inputs.touchpad_recent()`). Para que el panel no mueva la mira como un ratón, la guía `docs/jugar-con-amigos.md` explica cómo apagarlo en el sistema.
**Motivo:** Connie vio en pantalla dividida (2026-11-27) que el panel movía la mira del jugador 1 y que al apretarlo disparaba en su mitad. En Linux el controlador del DualSense publica el panel también como touchpad de ratón (y Steam Input hace lo mismo con su configuración de escritorio), así que al juego le llega un ratón de verdad, que no se distingue del ratón del jugador 1. El clic sí se puede reconocer, porque llega junto con el botón del panel del mando.
**Alternativas descartadas:** ignorar el ratón en pantalla dividida mientras se usa el mando (el jugador 1 juega con ratón); leer el panel táctil directo por HID (es parte del addon propio de DualSense, después de la alpha).

## D-041 · 2026-11-27 · Arreglos de la prueba de Connie: FPS al disparar, vibración y temblor en pantalla dividida
**Decisión:** los agujeros de bala (Decal) se cuelgan de un nodo `BulletHoles` de la escena. Solo si la bala pega en algo que se mueve (RigidBody3D, AnimatableBody3D o CharacterBody3D) el agujero va como hijo de ese objeto, para que se mueva con él. Sin un mando fijo (fuera de la pantalla dividida) vibra solo el último mando que se tocó (`Inputs.active_pad()`), no todos los conectados. En pantalla dividida, la cámara de cada mitad copia la posición interpolada de la cámara del jugador (`get_global_transform_interpolated`) y no se interpola ella misma.
**Motivo:** Connie vio caer los FPS de unos 75 a 15-25 al disparar en ráfaga en gg_azotea (2026-11-27). Los mapas están hechos con formas CSG, y agregarle un hijo a una forma CSG la marca para rehacer su malla y su colisión: medido con `tools/bench/medir_fps.gd`, la física pasaba de 1 ms a 50 ms por cuadro disparando con la AKM, y con el cambio queda en 1,6 ms. La vibración: en Practicar no vibraba y en pantalla dividida (que vibra un solo mando) sí; en Linux con Steam abierto el mando aparece dos veces (el de verdad y el virtual de Steam Input), y vibrar los dos a la vez es la causa más probable. El temblor: con la interpolación de física activa, el arma se dibuja en la posición interpolada y la cámara copiada iba a saltos de 66 Hz.
**Alternativas descartadas:** pasar los mapas a mallas y colisiones fijas (es lo correcto para la versión final del mapa, pero es mucho más trabajo y no hacía falta para esto); no dejar agujeros en las paredes (se pierde la respuesta al disparar).

## D-040 · 2026-11-27 · 1v1 al mejor de 3 y el host elige el mapa
**Decisión:** el 1v1 es un modo del Gun Game para exactamente 2 jugadores, al mejor de 3 rondas (`rounds: 3` en `GameModes`). Cada ronda es un Gun Game entero desde el nivel 1. El host cuenta las rondas de cada uno y las reparte con el fin de cada ronda; entre rondas la ventana de fin se ve 4 s en vez de 8, y la partida termina cuando alguien gana 2. Solo ganar el duelo cuenta como ganar para los logros. Si un jugador se va, la partida se corta como en los demás modos. Cada modo trae su lista de mapas (`maps`, el primero es el de siempre): FFA y Red vs Blue en gg_azotea o gg_india, y el 1v1 primero en gg_india, que se hizo para duelos. El host elige el mapa en el menú junto al modo (se recuerda en `Settings.host_map`), y cada cliente lo recibe al entrar (`Network.server_map`). Las rondas solo cuentan en red.
**Motivo:** paso M3 y lo que faltaba del sistema de modos (D-037): la ficha del juego pide el 1v1 al mejor de 3, y gg_india ya estaba hecho para duelos pero solo se podía abrir desde la línea de comandos.
**Alternativas descartadas:** rondas a tiempo fijo (un Gun Game ya termina solo); que el mapa lo elija el modo sin preguntar (en FFA con pocos jugadores también conviene gg_india); votar el mapa entre todos (más pantallas; el host ya decide el modo).

## D-039 · 2026-11-27 · gg_azotea: trazado propio con simetría de giro
**Decisión:** el primer mapa hecho a mano es gg_azotea, de 60 × 60 m y todo cerrado, con simetría de giro de 180 grados (cada rincón tiene su copia girada en el opuesto) y Rojo al oeste, Azul al este. Se genera con `tools/maps/build_gg_azotea.gd` para poder ajustar medidas sin rehacerlo a mano, y una prueba revisa que ninguna aparición de un bando vea las del otro. Las escaleras de mano funcionan como en los shooters de los 2000. Las partidas pasan a gg_azotea y el mapa de prueba queda oculto (`-- --mapa-prueba`), como pidió Connie. Los grafitis son láminas con transparencia pegadas a las paredes en vez de `Decal`, porque los Decal no se ven en el renderizador de compatibilidad y las láminas cuestan menos. Se agrega la tecla **usar** (E) para cosas del mapa; la primera es el grafiti de Claude Code, que da el logro oculto 27, "Vibe Coding Larp". El mapa trae dos luces, nublado de día y noche con luna y ocho faroles, y el nodo `MapLighting` deja solo una; hasta que el host la elija al crear la partida (0.1.31), la noche se prueba con `-- --noche`.
**Motivo:** Connie aprobó el trazado (2026-11-27). La simetría de giro hace justo Red vs Blue sin que el mapa se vea como un espejo, y el ambiente se toma de `ankh_morpork` de leggie sin copiar su diseño, porque su licencia es solo para CS 1.6.
**Alternativas descartadas:** recrear `ankh_morpork` 1:1 (licencia); mapa en espejo (se ve artificial); armarlo a mano en el editor (difícil de ajustar y de revisar en un PR).

## D-038 · 2026-11-27 · Red vs Blue
**Decisión:** Red vs Blue es un modo del Gun Game por equipos, de 4 a 8 jugadores. Para empezar hace falta un número par; una partida empezada sigue aunque queden impares, mientras haya al menos 4. El host reparte a cada jugador al equipo con menos gente cuando entra (el host es rojo) y, al empezar cada partida, pasa al otro equipo a los últimos en entrar si un equipo tiene dos o más jugadores que el otro. No se sube de nivel: al empezar, cada equipo recibe un set sorteado con la semilla de la ronda, un arma principal (subfusil, escopeta, fusil automático o rifle) y una pistola de la lista Clásica, más el cuchillo, y los dos equipos tienen armas principales distintas. El host cuenta las bajas de cada equipo (las suyas y las que le llegan en el progreso de cada cliente) y las reparte. Gana el primer equipo que llega a 10 bajas por jugador del equipo más grande (20 en un 2 contra 2) o, al acabarse el tiempo, el que tiene más; si empatan, no gana nadie. No hay fuego amigo: el host deja pasar las balas a través de los compañeros. Cada uno aparece en los puntos de aparición de su bando (`SpawnPoint.team`, "red" o "blue"), o en los sin bando si el mapa no tiene. La polera roja o azul y el color del nombre muestran el equipo. Los logros de victoria cuentan para todo el equipo ganador.
**Motivo:** paso M2. "Gana el equipo con más bajas" pide un marcador por equipo, y una meta además del tiempo evita esperar diez minutos para saber quién ganó. Un set fijo por partida en vez de la progresión de armas hace que cada equipo tenga un estilo distinto, que es lo que pide la ficha del juego.
**Alternativas descartadas:** la progresión de armas por equipo (es el FFA con colores y no deja ver la diferencia entre sets); fuego amigo activado (con amigos y sin costo por equivocarse, castiga más de lo que suma); elegir equipo a mano (más pantallas; se puede sumar después con el chat o un menú); que los equipos se rearmen al azar cada partida (separa a los que se sentaron a jugar juntos).

## D-037 · 2026-11-27 · Sistema de modos de juego
**Decisión:** los modos viven en `scripts/game/game_modes.gd` (`GameModes`), una lista de reglas para el Gun Game: nombre, cuántos jugadores pide para empezar (`min_players`), cuántos caben (`max_players`), si hay equipos y a cuántas rondas se juega. El host elige el modo en el menú al crear el servidor (se recuerda para la próxima) y se lo manda a cada cliente cuando lo acepta (`Network.mode_id`). El host no deja entrar a nadie si el servidor ya está lleno para ese modo, con un mensaje que lo dice, y F3 no empieza la partida si faltan o sobran jugadores: lo avisa en el chat. Si al terminar una partida ya no se cumple, no empieza otra. El modo sale en el HUD y en la lista Tab. Las reglas solo cuentan en red: practicar y la pantalla dividida se juegan siempre. Por ahora el único modo es **Gun Game FFA** (2 a 8 jugadores); Red vs Blue (0.1.32) y 1v1 (0.1.33) se suman a la lista con sus reglas. La elección de mapa se suma cuando entre la lista de mapas del PR de mapas (D-035): el host elegirá entre los mapas de ese modo.
**Motivo:** paso M1. Los tres modos de la alpha comparten el Gun Game y solo cambian sus reglas, así que una lista de datos alcanza y deja agregar modos sin tocar la red.
**Alternativas descartadas:** una sala de espera aparte antes del mapa (más pantallas para lo mismo; el host ya espera en el mapa y empieza con F3); un script por modo desde ya (se hará si Red vs Blue lo necesita).

## D-036 · 2026-11-27 · Builds de Linux y Windows, créditos en el juego y guía para jugar con amigos
**Decisión:** `export_presets.cfg` entra al repo con dos ajustes, "Linux" y "Windows", que arman un solo ejecutable cada uno (el contenido va dentro), sin `tests/` ni `tools/`, con el ícono `assets/branding/icon.ico` en Windows. `tools/build/exportar.sh` copia `docs/CREDITOS.md` a `data/creditos/` (Godot no exporta `docs/`), exporta las dos builds y las comprime junto con la guía `docs/jugar-con-amigos.md`. El workflow **Builds** de GitHub lo corre en cada merge a `main` y a mano. Desde la 0.1.31 sube los zips a un Release de GitHub por versión, porque los artefactos de Actions llegaron a la cuota del repo privado. El menú principal suma **Créditos**: el equipo, los assets con su autor, licencia y el crédito que pide cada autor (leídos de `CREDITOS.md`) y los avisos de licencia de Godot y sus librerías. La guía explica cómo abrir el juego en cada sistema y cómo conectarse sin abrir puertos (Starlink) con playit.gg (solo el host instala algo) o Tailscale.
**Motivo:** paso C5, lo último antes de la prueba 1 con amigos. La licencia MIT de Godot pide incluir su aviso al repartir el juego, y varios autores (Radint, spzi, Michel Baradari, remaxim) exigen crédito visible. Un solo archivo es lo más fácil de pasar a amigos. Las builds quedan en Actions porque el repo es privado y todavía no hay página de itch.io.
**Alternativas descartadas:** subir las builds a itch.io con butler (falta la cuenta y el visto bueno de Connie; queda para después); un ejecutable con el `.pck` aparte (más fácil de romper al copiar); escribir los créditos a mano en el juego (se desincronizan de `CREDITOS.md`).

## D-035 · 2026-11-27 · gg_india: mapa chico para 1v1 y 2v2
**Decisión:** el segundo mapa es gg_india, de 40 × 28 m, para 1v1 y 2v2 (FFA hasta 4), con la misma simetría de giro que gg_azotea y generado igual (`tools/maps/build_gg_india.gd`). Los pasajes bajo el pabellón quedan corridos y una columna tapa la diagonal, para que no haya una línea recta entre bases; las apariciones quedan detrás del pabellón. El altar va hundido bajo el pabellón, como pidió Connie, y su cuaderno se lee con la tecla usar en una hoja en pantalla, porque escrito sobre el modelo no se alcanzaría a leer. Hasta el sistema de modos, el mapa se elige con `-- --mapa gg_india`, de una lista fija (`Network.MAPS`).
**Motivo:** Connie pidió un mapa para duelos basado en un mapa de CS 1.6 (2026-11-27) y aprobó el trazado. Como con gg_azotea, se toma el ambiente y no el diseño, porque el mapa original es de otro juego y su licencia no se conoce.
**Alternativas descartadas:** pasajes en cruz rectos (se veían las bases por debajo del pabellón); texto de la oración en una textura del cuaderno (ilegible en un modelo de 30 cm); elegir el mapa por ruta libre en la línea de comandos (cualquiera podría cargar escenas que no son mapas).

## D-034 · 2026-11-27 · Robustez de la red: versión, salidas y caídas
**Decisión:** al unirse, el cliente manda su nombre y su versión, y solo carga el mapa cuando el host lo acepta. Si la versión no es la misma, el host lo rechaza con un mensaje que dice las dos versiones y lo corta al segundo. Quien entra a mitad de partida se suma en el nivel 1 (D-032), y quien sale desaparece del mapa, de la lista (Tab) y del marcador del Gun Game, con aviso en el chat, mientras la partida sigue. Si el host cierra, avisa a los clientes y deja el servidor abierto medio segundo para que el aviso llegue. Cada cliente vuelve al menú, que dice "El host cerró el servidor." o, si el host se cayó, "Se perdió la conexión con el servidor.". ENet da por caído a un PC que no responde en unos 8 s (antes eran 30 s), tanto en el host como en los clientes.
**Motivo:** paso C4c, antes de la prueba con amigos. Dos versiones distintas se desincronizan de formas difíciles de entender (armas, mapas, mensajes de red que no existen), y volver al menú sin explicación parece un cierre del juego.
**Alternativas descartadas:** migrar el host a otro jugador cuando el host se cae (mucho trabajo para partidas de amigos; se vuelve a crear el servidor); dejar entrar con otra versión y solo avisar (los errores de red quedarían a la vista en plena partida).

## D-033 · 2026-11-27 · Pantalla dividida local para dos
**Decisión:** "2 jugadores" en el menú principal abre el mapa con la pantalla partida en dos mitades lado a lado: el jugador 1 a la izquierda con teclado y ratón, el jugador 2 a la derecha con el primer mando conectado (pedido de Connie, 2026-11-27). El mapa se carga una vez; cada mitad es un SubViewport que comparte el mundo 3D, con su propia cámara (copia la del jugador cada cuadro) y su propio HUD, y la pantalla principal deja de dibujar 3D. Cada jugador lee sus propias copias de las acciones de juego: `p1_` solo con teclas y ratón y `p2_` solo con los botones y ejes de un mando; el menú de pausa, la ayuda, el filtro retro y F3 siguen siendo de la pantalla entera. Con capas de dibujo, cada cámara esconde las armas en primera persona del otro y el cuerpo de su propio jugador (su sombra sí se ve). Empieza solo un Gun Game entre los dos en el que no cuentan las bajas a los blancos de práctica. Solo vibra el mando del jugador 2. Los logros son del jugador 1, y el jugador 2 cuenta como rival humano. Sin red por ahora.
**Motivo:** jugar de a dos en el mismo PC sin montar un servidor, con el mismo mapa y las mismas reglas del Gun Game. Lado a lado deja cada mitad más alta que ancha, pero sin estirar el campo de visión como lo haría partirla arriba y abajo.
**Alternativas descartadas:** partir arriba y abajo (cada mitad queda muy ancha y el campo de visión horizontal se dispara); cargar el mapa dos veces (doble memoria y dos físicas que no se ven entre sí); dos mandos sin teclado (Connie juega con teclado y ratón; se puede sumar después); pantalla dividida en red (se deja para la serie 0.2 si hace falta).

## D-032 · 2026-11-27 · Gun Game FFA en red
**Decisión:** en red el host manda la partida: F3 la empieza o la termina (en un cliente no hace nada), reparte la semilla del orden de armas y la fase, decide el ganador y reinicia al acabar la pantalla de fin. Quien entra a mitad de partida le pide el estado al host y empieza en el nivel 1. Cada jugador lleva su propio nivel, que sube con las bajas que le confirma el host (D-031), y lo reparte a todos junto con bajas y muertes para la lista (Tab, ahora con nivel y bajas) y la pantalla de fin. Si a alguien lo matan con el cuchillo, se baja él mismo un nivel. Las bajas a los blancos de práctica no cuentan en red. Quien consigue la baja con la última arma se lo avisa al host, y el host anuncia el ganador a todos; si se acaba el tiempo, gana quien va primero según el host. Los logros de ganar (victorias, jedi, Speedrun, Lag Master, sin morir, remontada) piden al menos un rival humano, y Lag Master mira el FPS promedio de toda la partida (pedido de Connie, 2026-11-26).
**Motivo:** paso C4b. Sigue la misma idea de D-029 y D-031: cada PC es dueño de lo suyo (movimiento, vida, nivel) y el host es el árbitro de lo que afecta a los demás (aciertos, ganador, fases).
**Alternativas descartadas:** que el host lleve el nivel de todos (habría que mandarle cada cambio de arma de vuelta al dueño); dejar que los blancos de práctica sumen en red (cualquiera subiría niveles sin pelear).

## D-031 · 2026-11-27 · Combate en red: el host decide los disparos
**Decisión:** quien dispara ve sus efectos al instante (sangre, sonido), pero el daño a otro jugador lo decide el host. El arma manda al host el origen y la dirección de cada perdigón (o de cada rayo del cuchillo). El host guarda medio segundo de historial de dónde estaba cada jugador y rebobina la mitad del ping del tirador, como máximo 200 ms, para ver a los demás como los vio el tirador. Prueba cada rayo contra un cilindro por jugador (0,34 m de radio, alto de pie o agachado) y contra el mapa, y la zona sale de la altura del impacto: cabeza arriba del 80 %, piernas abajo del 45 %. El daño usa los mismos datos del arma que en un jugador (multiplicador por zona y caída por distancia). Se lo manda a la víctima, que se lo aplica a su propia vida (respetando la protección al reaparecer) y le confirma al tirador para el marcador, el Gun Game y los logros. Al morir, la víctima avisa a todos para el registro de bajas. El host descarta disparos de jugadores muertos o con un origen a más de 3 m del tirador.
**Motivo:** paso C4a. Si cada uno decidiera sus propios aciertos, cualquier tiro con lag o trampa contaría; rebobinar compensa el ping sin que el que dispara tenga que "adelantar" el tiro. Que la víctima se aplique el daño mantiene un solo dueño de cada vida, igual que el movimiento de D-029.
**Alternativas descartadas:** sin rebobinado (con 100 ms de ping hay que apuntar por delante); que el host lleve la vida de todos (choca con que cada PC mueve a su jugador y se cae por su cuenta).

## D-030 · 2026-11-27 · Chat de texto y lista de jugadores
**Decisión:** en red, Y abre una línea para escribir abajo a la izquierda (Enter manda, Esc cancela) y mientras se escribe el jugador no se mueve ni dispara. El mensaje va al host, que lo limpia (sin saltos de línea, hasta 120 letras) y lo reparte a todos con el nombre de quien lo mandó; así nadie puede hacerse pasar por otro. El host también avisa en amarillo cuando alguien entra o sale. Los mensajes se borran solos a los 10 s y quedan los últimos 8. Mantener Tab muestra la lista de jugadores con su ping, que el host mide con ENet cada segundo y reparte a todos; el host va primero y uno mismo sale en amarillo. En la 0.1.27 la lista suma bajas y nivel.
**Motivo:** paso C3 del camino a la alpha. Y y Tab son las teclas de siempre en Counter-Strike, que es la referencia del juego.
**Alternativas descartadas:** chat de voz (fuera del prototipo; los amigos usan Discord); filtro de palabrotas (es un juego entre amigos).

## D-029 · 2026-11-27 · Jugadores en red: cada uno manda su movimiento
**Decisión:** cada PC mueve a su propio jugador como siempre (sin esperar al host) y manda su estado unas 20 veces por segundo a los demás: posición, mirada, velocidad y si está agachado, en el suelo o muerto. Va por ENet sin garantía de entrega pero en orden (`unreliable_ordered`), y el host reenvía lo de un cliente a otro. Los demás se ven con el cuerpo de la 0.1.23 (`scenes/player/remote_player.tscn`), con su nombre encima, dibujados 100 ms atrasados para interpolar entre dos estados y que no salten. El host lleva la lista de jugadores (nombre, y si ya cargó el mapa) y la reparte a todos; a un jugador se le manda el estado solo cuando ya está en el mapa. Si dos se llaman igual, el segundo queda como "Nombre (2)". Al entrar, cada uno aparece en el punto libre más alejado de los demás. El nodo `NetPlayers` del mapa hace todo esto y sin red no hace nada.
**Motivo:** paso C2 del camino a la alpha. Que cada uno mande su movimiento es lo más simple y se siente igual que jugar solo, sin retraso al moverse; entre amigos no hace falta que el host valide el movimiento. Lo que sí importa para que sea justo, los disparos y el daño, lo valida el host en la 0.1.26.
**Alternativas descartadas:** que el host simule a todos y los clientes solo manden teclas (más justo, pero se siente con retraso sin predicción, y la predicción es mucho trabajo); `MultiplayerSynchronizer` de Godot (menos control sobre la interpolación y el envío solo a quien ya cargó el mapa).

## D-028 · 2026-11-26 · Cuerpo del jugador con animaciones propias
**Decisión:** el cuerpo del jugador es Character_07 de Characters PSX (elbolilloduro), convertido a `.glb` y escalado a 1,37 m para que la cabeza quede a la altura de los ojos. Como el pack no trae animaciones, las siete (quieto, caminar, correr, agacharse quieto y moviéndose, saltar y morir) se generan por código con `tools/art/build_player_anims.gd`, que escribe las poses en el espacio del personaje y las pasa a cada hueso. El cuerpo (`scenes/player/player_body.tscn`) elige la animación según la velocidad, el suelo y si está agachado, ajusta el ritmo de los pasos a la velocidad, y cambia la polera por equipo (normal, roja o azul) con las texturas del hilo de arte. El jugador local solo ve su sombra; F5 pone la cámara en tercera persona para verlo (como `thirdperson` en Source). Desde la 0.1.24 es el cuerpo que verán los demás en red.
**Motivo:** paso previo a C2 (ver a los demás jugadores). Las animaciones de Quaternius que sugería la guía no se pueden bajar desde el entorno de Claude, y unas propias en estilo PSX bastan para la alpha. Se pueden cambiar después sin tocar el código, porque el cuerpo solo pide animaciones por nombre.
**Alternativas descartadas:** esperar a que Connie baje la Universal Animation Library de Quaternius (frena la versión); ragdoll al morir (más trabajo y difícil de sincronizar en red).

## D-027 · 2026-11-26 · Logo, ícono y fondo del menú propios
**Decisión:** el logo es "LARP.EXE" en Special Elite, "LARP" en blanco hueso y ".EXE" en rojo señal, con desgaste de tinta, sombra gris asfalto y un brochazo de rojo sangre debajo de ".EXE". El ícono es una "L" blanco hueso con ".EXE" en rojo, sobre negro carbón con borde rojo gastado. El fondo del menú es una captura del mapa de prototipo pasada a duotono negro y rojo con grano y líneas de barrido. Todo se genera con `tools/art/make_branding.py` y vive en `assets/branding/` (también una versión del logo sobre negro para Itch.io y Discord, y un `icon.ico` para el ejecutable de Windows en la 0.1.29). La pantalla de arranque provisional (D-020) se queda durante la alpha privada.
**Motivo:** la guía de arte pide marca en negro, rojo y blanco hueso con letras desgastadas, hecha por nosotros con las fuentes elegidas, y un fondo sacado de una captura propia del mapa. Connie pidió que Claude tomara las decisiones de la alpha (2026-11-26).
**Alternativas descartadas:** Rubik Distressed para el logo; dibujar el logo a mano en un editor (no se puede regenerar).

## D-026 · 2026-11-26 · Logros guardados en el PC
**Decisión:** el juego tiene 26 logros: 17 normales (4 ocultos) y 9 especiales que pidió Connie (Konami, Noclip, Error 404, Pantalla azul, Where is my sandwich?, jedi, Speedrun, Rage Quit, Lag Master), que se cumplen una vez y pueden pasar fuera de una partida cuando no dependen de ella (Konami, Noclip, Error 404, Rage Quit). Los normales cuentan estadísticas del jugador local: bajas, bajas con cuchillo, tiros a la cabeza, rachas, niveles subidos, partidas, victorias, ganar sin morir, ganar tras ser acuchillado, que te bajen de nivel y llegar a 500 u/s con bunny hop. La lista vive en `data/achievements/logros.json` y se edita sin código. El progreso se guarda en `user://logros.cfg`, solo en ese PC. Solo cuenta lo que pasa durante una partida de Gun Game en curso. Al conseguir uno sale un aviso estilo Windows retro, y el menú principal tiene una ventana "Logros" con el progreso.
**Motivo:** Connie lo pidió (2026-11-26). Guardarlo en local no necesita cuentas ni servidores, que están fuera del prototipo. Contar solo en partida evita sumar disparando a los blancos sin jugar.
**Alternativas descartadas:** logros de Steam (el juego no está en Steam); proteger el archivo contra trampas (es un juego entre amigos y el archivo es local).

## D-025 · 2026-11-26 · Menú principal y conexión con ENet
**Decisión:** después de la pantalla de arranque se abre un menú principal estilo Windows retro con: nombre del jugador, crear servidor (puerto 7777 por defecto, configurable), unirse por dirección, practicar sin red, opciones y salir. La red usa `ENetMultiplayerPeer` de Godot desde un autoload `Network`, con hasta 8 jugadores. La dirección acepta IPv4, IPv6 entre corchetes y nombres de host con puerto (por ejemplo una dirección de playit.gg), porque Connie hostea con Starlink sin poder abrir puertos. Si el servidor no responde en 8 s, el menú lo avisa y deja volver a intentar. El nombre, la última dirección y el puerto se guardan en `opciones.cfg`. En esta versión solo se conecta; ver a los demás llega en la 0.1.24. El logo es texto en Special Elite hasta la 0.1.22.
**Motivo:** paso C1 del camino a la alpha. ENet viene con Godot, va por UDP y es lo que usan los ejemplos oficiales de multijugador.
**Alternativas descartadas:** WebSocket o WebRTC (más latencia o más complejidad para un listen server); el puerto 27015 de Source (choca con servidores de Source que alguien tenga abiertos).

## D-024 · 2026-11-26 · Soporte de mando (DualSense de PS5)
**Decisión:** el juego se puede jugar entero con mando, empezando por el DualSense de PS5 (también DualShock 4 y Xbox, porque Godot los lee con el mismo esquema estándar). Esquema de shooter de consola: R2 dispara, L2 ataque fuerte del cuchillo, Cruz salta, Círculo o R3 se agacha, L3 corre, Cuadrado recarga, Triángulo arma anterior, R1/L1 cambian de arma, cruceta abajo saca el cuchillo, Options abre el menú. El stick derecho mira con curva cuadrática (giro máximo 200°/s, vertical al 70 %). Hay vibración al disparar (más fuerte con armas de más retroceso), al recibir daño y al morir. Sensibilidad, invertir vertical y vibración se cambian en el menú de pausa.
**Motivo:** Connie lo pidió (2026-11-26). Con todo pasando por acciones del InputMap, añadir el mando no cambia la lógica de juego y en red cada jugador usa lo que quiera.
**Alternativas descartadas:** asistencia de puntería (en un juego en red entre amigos con ratón es injusta; se puede revisar tras la prueba 1); gatillos adaptativos y barra de luz (Godot no los soporta sin una extensión).

## D-023 · 2026-11-26 · El cuchillo siempre es el último nivel
**Decisión:** en el Gun Game el cuchillo es siempre el último nivel de la ronda (categoría Melee al final del orden), además de llevarse siempre en mano y de bajar un nivel a la víctima.
**Motivo:** es el remate clásico del modo y ya era así en la lista provisional. Connie pidió que Claude tomara esta decisión (2026-11-26).
**Alternativas descartadas:** sortear el cuchillo como un arma más.

## D-022 · 2026-11-26 · Orden de armas aleatorio por categorías
**Decisión:** cada arma tiene categoría (Pistol, SMG, Shotgun, Automatic Rifle, Rifle o Melee). En cada ronda el Gun Game sortea el orden: las categorías van siempre de Pistol a Melee y dentro de cada una el orden es al azar; salen todas las armas una vez. El sorteo usa una semilla que guarda el modo (`round_seed`), para que en red el host la mande a los clientes. Se puede apagar en la lista (`shuffle_each_round`).
**Motivo:** Connie quiere un orden aleatorio por ronda (2026-11-21) y pidió que Claude decidiera el resto (2026-11-26). Seguir las categorías mantiene la curva clásica de lo fácil a lo difícil y nadie empieza con un rifle.
**Alternativas descartadas:** orden totalmente al azar; sortear un subconjunto de armas por ronda.

## D-021 · 2026-11-21 · Fuentes del juego
**Decisión:** el juego deja la fuente por defecto de Godot y usa las elegidas en `docs/arte.md`: Oswald en el HUD, el registro de bajas y los menús estilo Windows; Oswald Bold en la vida, la munición y la cuenta atrás; VT323 en los datos (versión, FPS, velocidad); Special Elite solo en títulos cortos (por ahora el ganador en la ventana de fin de partida). Courier Prime entra para las futuras tarjetas tipo diccionario. Todas se cargan desde `scripts/ui/ui_fonts.gd`, y cada carpeta lleva su licencia. Rubik Distressed queda fuera del repo hasta que haga falta.
**Motivo:** Connie eligió las fuentes al revisar la guía de arte. Son OFL o Apache 2.0, que permiten incluirlas en un juego comercial.
**Alternativas descartadas:** Rubik Distressed para los títulos; seguir con la fuente de Godot.

## D-020 · 2026-11-21 · Splash estilo Half-Life 2, provisional
**Decisión:** el juego arranca con el video "Powered by Godot" estilo Half-Life 2 de enderprism, que se puede saltar con cualquier tecla. Es provisional hasta encontrar o hacer un reemplazo.
**Motivo:** encaja con la estética de la era Source y su licencia permite usarlo con crédito. Connie sabe que la música es un remix de un tema de Valve y acepta el riesgo mientras el repo sea privado; otros juegos ya lo usan sin problemas según los comentarios de itch.io. Se deja un contacto para pedidos de retiro.
**Alternativas descartadas:** usar solo la imagen sin audio; esperar a tener un splash propio.

## D-019 · 2026-11-21 · Primeros sonidos de terceros, solo con licencia confirmada
**Decisión:** se reemplazan los disparos, las recargas, el aterrizaje, el daño, la muerte y los avisos de partida por grabaciones de OpenGameArt (The Free Firearm Sound Library, Gun reload sounds, Jump Landing Sound y Kenney Voiceover Pack: Fighter, todos CC0; 11 male pain/death sounds de Michel Baradari, CC-BY 3.0). Otros packs con licencia confirmada quedan anotados como "aprobados, sin usar" hasta que haga falta. El generador de D-018 sigue haciendo el resto y ya no pisa los sonidos reemplazados.
**Motivo:** grabaciones reales suenan mucho más a la época de Source que los sonidos sintetizados. Connie confirmó en OpenGameArt la licencia de cada página antes de que entrara (regla de `CREDITOS.md`). CC-BY obliga a dar crédito, que queda anotado.
**Alternativas descartadas:** meter todos los packs de una vez aunque no tengan uso todavía.

## D-018 · 2026-11-21 · Sonidos provisionales generados por código
**Decisión:** los 31 sonidos del prototipo (disparos por tipo de arma, recargas, impactos, pasos, daño, interfaz y avisos del Gun Game) se generan con `tools/audio/generate_sounds.py`, un script de Python sin dependencias, a 22 050 Hz en mono para que suenen ásperos como en la época. Cada arma elige su sonido en su `.tres`, así que cambiarlos por sonidos mejores no requiere tocar código. Hay un control de volumen general en el menú de pausa.
**Motivo:** no hay ningún pack de sonidos con licencia clara aún, y la regla del repo es que lo que no tiene licencia clara no entra. Generarlos da sonidos 100 % propios ya mismo.
**Alternativas descartadas:** dejar el juego en silencio hasta encontrar un pack; usar bancos de sonidos gratuitos sin revisar su licencia.

## D-017 · 2026-11-21 · Armas de disparo instantáneo definidas como datos
**Decisión:** todas las armas de fuego usan disparo instantáneo (hitscan) y sus valores viven en archivos `data/weapons/*.tres` que se editan desde el Inspector. La reserva de balas es infinita (`reserve = -1`). El arma en primera persona se dibuja a un cuarto de su tamaño y a un cuarto de distancia de la cámara para que no atraviese paredes.
**Motivo:** es como funcionaban los shooters de la época, es lo más fácil de sincronizar en red (el host solo comprueba un rayo) y permite ajustar daño, cadencia o retroceso sin programar. En Gun Game nadie se queda sin balas.

## D-016 · 2026-11-21 · Reaparecer en el punto más lejano, con protección corta
**Decisión:** se reaparece en uno de los puntos más alejados de los demás jugadores (al azar entre la mitad más lejana), con 2 s de protección que se pierde al disparar. Reaparecer a mano pasa a la tecla K; la R será recargar, como en los shooters de la época.
**Motivo:** en Gun Game la partida es rápida y aparecer al lado de alguien es frustrante. La protección evita bajas al aparecer sin servir de escudo para atacar.

## D-015 · 2026-11-21 · Vida como componente y zonas de golpe por colisionador
**Decisión:** la vida es un nodo `Health` que se agrega a cualquier cosa que pueda recibir daño. Cada golpe viaja como `DamageInfo`. Las zonas de golpe (cabeza, cuerpo, piernas) se marcan en cada colisionador con el metadato `hit_zone`, y cada arma decidirá cuánto multiplica cada zona. El daño por caída usa la fórmula clásica de la época (sin daño hasta 11 m/s, mortal a 19,5 m/s).
**Motivo:** el mismo sistema sirve para jugadores, blancos de práctica y NPC civiles, y en red el host solo tiene que aplicar `DamageInfo` en un sitio.

## D-014 · 2026-11-21 · Menú de pausa que no detiene el juego
**Decisión:** ESC abre un menú de opciones con estilo Windows de los 2000. El mundo sigue corriendo; solo se bloquea el control del jugador. Las opciones se guardan en `user://opciones.cfg` y las maneja el autoload `Settings`.
**Motivo:** en una partida en red no se puede pausar el mundo para los demás, así que conviene que funcione así desde ahora. El estilo Windows encaja con la estética de la época y con el nombre LARP.EXE.

## D-013 · 2026-11-21 · Primeros assets de armas y brazos
**Decisión:** entran al repo Radint's PSX Gun Pack 1, PSX Knives A (Archive-94) y PSX First Person Arms (Drillimpact), solo en los formatos que usa Godot (glb y obj, sin fbx ni blend). La textura de los cuchillos se reduce de 2048 a 512 px, que encaja con el estilo PSX y ocupa menos. Los modelos de armas del pack vienen todos del mismo tamaño, así que la escala se calcula a partir del largo real de cada arma.
**En espera:** PSX Subway Station, hasta tener licencia clara del autor (ver [CREDITOS.md](CREDITOS.md)).
**Condición:** el repo se mantiene privado mientras contenga archivos originales de Archive-94.

## D-012 · 2026-11-21 · Bunny hop solo con arma cuerpo a cuerpo y salto más alto
**Decisión:** el bunny hop solo funciona con un arma cuerpo a cuerpo en la mano. El salto sube de unos 0,89 m a unos 0,97 m (`jump_velocity` 5.1 → 5.45).
**Motivo:** pedido de Connie tras probar el movimiento: el salto se sentía corto, y el bunny hop libre rompería el equilibrio de los tiroteos.

## D-011 · 2026-11-21 · Modos de Dexgar's Classic Gun Game
**Decisión:** el juego tendrá seis modos: FFA (Gun Game clásico), Red vs Blue, Juggernaut, 1v1, Hidden and Seek y FBI. Detalle en [juegos/dexgars-classic-gun-game.md](juegos/dexgars-classic-gun-game.md).
**Orden:** primero FFA (no necesita equipos), después los modos que dependen de equipos, roles y NPC.

## D-010 · 2026-11-21 · Juego base "Dexgar's Classic Gun Game"
**Decisión:** el primer juego dentro de la plataforma se llama "Dexgar's Classic Gun Game". Sus sistemas base se definen y prueban primero en el mapa de prototipo (`scenes/maps/test_map.tscn`), antes de tener mapas propios.
**Motivo:** tener un juego concreto donde probar armas, daño y partidas mientras se construye la plataforma.

## D-009 · 2026-11-21 · Todo el prototipo vive en la serie 0.1.x
**Decisión:** mientras dure el prototipo, todas las versiones son `0.1.Z`. Las fases del roadmap ya no suben el segundo número; se anotan en cada entrada del changelog. El changelog se divide por series: el del prototipo es `docs/changelog/0.1-prototipo.md`.
**Reemplaza:** la regla de D-007 que subía Y al empezar cada fase.

## D-008 · 2026-11-21 · Texturas de prototipo de Emerald Eel
**Decisión:** los mapas de prueba usan el pack "Prototyping Textures 32px" (CC0), a 2 m por repetición (cuadrícula de 1 m), proyectado en coordenadas de mundo.
**Motivo:** 32 px encaja con la estética retro, la cuadrícula de 1 m sirve para medir y la licencia permite cualquier uso. Ver [CREDITOS.md](CREDITOS.md).
**Reemplaza:** el material de cuadrícula procedural de la versión 0.1.0.

## D-007 · 2026-11-20 · Documentación centralizada y versionado estricto
**Decisión:** toda la documentación vive en `docs/`. Cada PR lleva `[X.Y.Z]` en el título, actualiza `docs/CHANGELOG.md` y la versión de `project.godot`, y GitHub lo comprueba automáticamente.
**Motivo:** poder seguir cada cambio y tener la historia del proyecto ordenada desde el principio.

## D-006 · 2026-11-20 · Collider del jugador en forma de cilindro
**Decisión:** el jugador usa un cilindro y no una cápsula.
**Motivo:** con la base redonda de la cápsula el jugador resbalaba en los bordes y no subía escalones. Los juegos de la época usaban una caja, y el cilindro da la misma sensación de pararse bien en los bordes.

## D-005 · 2026-11-20 · Física Jolt a 66 ticks con interpolación
**Decisión:** motor de física Jolt, 66 ticks por segundo e interpolación de física activada.
**Motivo:** Jolt es más estable con muchos objetos apilados. 66 ticks es un guiño a los shooters de la época, y la interpolación evita tirones en monitores de 120 Hz o más.

## D-004 · 2026-11-20 · Godot 4.7
**Decisión:** el proyecto usa Godot 4.7, versión estándar (no .NET), con GDScript. Se prueba con 4.7.2.
**Motivo:** es la última versión estable y Connie ya conoce GDScript.

## D-003 · 2026-11-20 · Las experiencias `.larp` solo contienen datos
**Decisión:** los archivos de experiencia no pueden incluir código ejecutable.
**Motivo:** cargar código de desconocidos permitiría ejecutar cualquier cosa en la PC de quien juega. Un scripting futuro tendría que ir aislado.

## D-002 · 2026-11-20 · Nombre LARP.EXE y extensión `.larp`
**Decisión:** el juego se llama LARP.EXE y las experiencias se guardan como `.larp`.
**Alternativas descartadas:** MODROT, DEAD SERVER, LAGBOX, NULL CITY, BRUSHWORK, WELDBOX, OVERCLOCK REDUX.

## D-001 · 2026-11-20 · Servidor en la PC de un jugador
**Decisión:** las partidas se alojan en la PC de un jugador y los amigos se conectan por IP. No hay servidores centrales.
**Motivo:** es un proyecto hobby para jugar con amigos y no necesita infraestructura ni costos.
