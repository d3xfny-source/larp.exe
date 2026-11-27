# gg_azotea

Primer mapa de Dexgar's Classic Gun Game hecho a mano. Trazado aprobado por Connie el 2026-11-27 ([plano interactivo](https://claude.ai/artifact/PBS8wzemjyvXfRoffj6nZj)).

**Inspiración:** el ambiente de `ankh_morpork` de leggie para Counter-Strike 1.6 (2017): patio de concreto, bodegas bajas con azoteas, escaleras rojas, andamio de madera, contenedores azules, charcos y rascacielos de fondo. El trazado es propio: no se copió el diseño de niveles ni se usa ningún archivo del mapa original. Crédito a leggie en [CREDITOS.md](../CREDITOS.md).

## Ficha

| Cosa | Valor |
| --- | --- |
| Escena | `scenes/maps/gg_azotea.tscn`, generada con `tools/maps/build_gg_azotea.gd` |
| Tamaño | 60 × 60 m (58 × 58 jugables), todo cerrado |
| Jugadores | 3 a 8. No es para 1v1 |
| Modos | FFA (16 apariciones) y Red vs Blue (8 por bando, Rojo al oeste, Azul al este) |
| Alturas | azoteas a 4 m, cubierta alta a 6 m, andamio a 2,2 y 4,4 m, muros bajos de 1,2 m |
| Luz | nublado de día y noche con faroles (`-- --noche` hasta la 0.1.31) |
| Meta de rendimiento | 60 FPS estables en una GTX 1050 Ti |

## Cómo está armado

- Simetría de giro de 180 grados: lo que hay en un rincón está girado en el rincón opuesto, así ningún bando tiene ventaja. Los materiales cambian de lado a lado para orientarse.
- Tres caminos entre bases: azoteas norte (bodega de estuco y edificio blanco unidos por una pasarela de vigas), patio con el andamio y azoteas sur (lo mismo girado).
- Ninguna aparición de Rojo ve una de Azul: el núcleo de cajas del andamio, las pilas de cajas y los contenedores (abiertos por un solo lado) cortan las vistas. Lo comprueba `tests/test_gg_azotea.gd`.
- Escaleras de mano (`scripts/game/ladder.gd`): adelante sube, mirando hacia abajo baja, saltar te suelta.
- Escalera interior en cada bodega de estuco.

## Easter eggs hechos

- 18 grafitis con tinta chorreando (`tools/art/make_graffiti.py`), ubicados en la lista `GRAFFITI` del generador del mapa.
- Grafiti de Claude Code detrás del estanque de la cubierta alta (plano x 47, y 1, a 7,2 m): hay que mirarlo de cerca y apretar usar (E). La pintura brilla, saltan chispas, suena un jingle y se desbloquea el logro oculto "Vibe Coding Larp" (`scripts/game/secret_graffiti.gd`). La pista es "soy claude y me revelaré mañana", junto a la escalera que sube ahí.

- Altar de la Santa Muerte en un cuarto escondido de la bodega blanca del sur (plano x 21 a 25,7, y 53 a 58,7). Se entra agachado por una ventila de 85 cm desde el pasaje sur, bajo el grafiti "NO LE TEMO ALA MUERTE…". Modelos propios hechos con figuras simples. La bodega blanca del norte tiene el mismo cuarto girado, con cajas, para que el mapa siga parejo.

## Mapa de prueba

`scenes/maps/test_map.tscn` sigue en el juego como mapa oculto para probar mecánicas. Se abre lanzando el juego con `-- --mapa-prueba` (en red, todos tienen que usarlo).

## Easter eggs

Todos los grafitis tienen tinta chorreando, en estilo spray (`tools/art/make_graffiti.py`):

  - Logo oficial de Godot (CC BY 4.0, Andrea Calabró) en la fachada de la bodega que da al patio.
  - Logos de LARP.EXE (andamio, contenedor norte, muro de la base azul).
  - Frases de Connie: "Penis", "dexgar estuvo aqui", "soy claude y me revelaré mañana", "fuck police", "habibi musulini", "kilian mbape dictador", "cristiano Ronaldo te amo siuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu", "Mo Money Call Record", "NO LE TEMO ALA MUERTE PUES ES LA QUE VA CONMIGO", "Ando tan ofendiendo k yano cé si me qoketean o me qieren tender una trampa alv", "zi tuviera un pezo por kda shaketa ke me ago ya tubiera mi kuarenta i zinco bañanda en oro con mi nombre en la kazhaz".
  - Pedidos de Connie del 2026-11-27, dibujados por nosotros (sin copiar las imágenes de referencia): "pensando en hacer puro dinero aunque lo único que haga en el día sea pajiame. ATT: Tony Mostasa"; un diablito rojo propio con "del infierno que tú hablas, soy el satanass"; un dinosaurio sentado en un inodoro con un volcán atrás; y una referencia a Vice City de GTA 6 ("VICE DALE" con palmeras y atardecer en rosa y celeste, sin logos de Rockstar).
- Grafiti propio de Claude Code en la cubierta alta, detrás del estanque: se mira de cerca y se aprieta **usar** (E) para el logro oculto Vibe Coding Larp.
- Altar de la Santa Muerte en la bodega blanca del sur, entrando agachado por la ventila.

## Pendiente (siguientes commits de este mismo PR)

- Más props con física que reaccionan a disparos (cajas y botellas, además de los barriles).
