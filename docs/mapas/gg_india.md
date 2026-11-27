# gg_india

Segundo mapa de Dexgar's Classic Gun Game hecho a mano, pensado para **1v1 y 2v2**. Trazado aprobado por Connie el 2026-11-27 ([plano interactivo](https://claude.ai/artifact/2ghDz8DdnV4Wk73HxRzkSU)), con un cambio que pidió ella: un altar hundido bajo el pabellón.

**Inspiración:** el ambiente de un mapa clásico de Counter-Strike 1.6 que mandó Connie en capturas (probablemente `awp_india`; autor por confirmar): un patio de arena dentro de una muralla de arenisca, cajas, muros bajos y una plataforma al centro con arcos. El trazado es propio: no se copió el diseño de niveles ni se usa ningún archivo del mapa original.

## Ficha

| Cosa | Valor |
| --- | --- |
| Escena | `scenes/maps/gg_india.tscn`, generada con `tools/maps/build_gg_india.gd` |
| Tamaño | 40 × 28 m (38 × 26 jugables), todo cerrado |
| Jugadores | 1v1 y 2v2 (FFA hasta 4) |
| Modos | Red vs Blue (4 apariciones por bando, Rojo al oeste, Azul al este) y FFA (8) |
| Alturas | pabellón a 2,4 m con cúpula, adarves a 2,4 m, muralla de 6 m, muros bajos de 1,1 m |
| Luz | sol fuerte de tarde, cielo despejado |
| Objetos con física | 6 cajas chicas, 10 cántaros y 6 botellas |
| Cómo abrirlo | lanzar el juego con `-- --mapa gg_india` (en red, todos), hasta que el host elija el mapa al crear la partida |

## Cómo está armado

- Simetría de giro de 180 grados, igual que gg_azotea.
- Pabellón central de 8 × 8 m a 2,4 m, con parapetos, cuatro columnas y una cúpula. Se sube por una escalera que da a cada base.
- Bajo el pabellón hay una sala de norte a sur con una columna al centro y dos pasajes con bóveda, uno desde cada base. Los pasajes quedan corridos (el del oeste más al norte, el del este más al sur) y la columna tapa la diagonal, así no hay una línea recta de base a base por debajo.
- Adarves sobre la muralla norte y sur, con escalera de mano. Vigilan los flancos.
- Cobertura: cajas grandes y chicas, muros bajos, pozos y puestos con toldo. Torreones redondos en las esquinas, almenas, y puertas y ventanas con arco que no se abren.
- Ninguna aparición de Rojo ve una de Azul: lo comprueba `tests/test_gg_india.gd`.

## Altar hundido

Pedido de Connie (2026-11-27) con fotos de referencia: bajo el pabellón, en el bloque noreste, hay un cuarto medio metro más abajo que el suelo, con una puerta desde la sala.

El altar es un modelo propio (`assets/models/altar/altar_santa_muerte.scn`, unos 21 000 triángulos en 8 mallas), armado por código con `tools/art/build_altar_santa_muerte.gd` siguiendo la foto de Connie y la iconografía de la Santa Muerte:

- Nicho negro con arco ojival, borde plateado con remaches, fondo calado plateado detrás de la figura, arco interior con alas y una R y una P a los lados de la cabeza, sobre una base plateada calada con cuatro columnas.
- La Santa Muerte de pie, alta y angosta como la de la foto: manto negro brillante que cae casi recto desde la capucha en punta y se abre adelante sobre la túnica, calavera gris de cara alargada, corona plateada alta con un rubí, el puño derecho agarrando el asta de la guadaña contra el pecho, el globo en la mano izquierda y la balanza colgando del cinturón.
- Un cuervo parado sobre una lápida gris con cruz, calavera y "RIP", y otra lápida negra de punta ojival con "RIP".
- Tres calaveras apiladas en una columna, con manos huesudas: arriba se tapa la boca, al medio los oídos y abajo los ojos. Además una daga clavada y velas negras y blancas.

Segunda vuelta (2026-11-27), con lo que pidió Connie: la estatua rehecha para que se parezca a la de la foto, las calaveras más grandes y marcadas, el cuervo parado sobre la lápida (antes flotaba) y la lápida de la derecha sin el fantasma.

Para cambiarlo se edita el script y se corre `godot --headless --script tools/art/build_altar_santa_muerte.gd`. La primera vez hay que importar las texturas (`--import`) y correrlo de nuevo.

Sobre el altar hay un **cuaderno abierto**. Mirándolo de cerca y apretando usar (E) se abre en pantalla con la oración escrita a mano (`scripts/game/altar_notebook.gd`); se cierra con E, Esc o alejándose:

> LA SANTA MUERTE / ESTÁ CONMIGO / COMO PODEROSA / GIGANTE / LOS ENEMIGOS / LOS MALOS AMIGOS / LOS QUE ME TIENEN / ENVIDIA / LOS QUE ME PERSIGUEN / TROPEZARÁN / Y NO PREVALECERÁN / SERÁN AVERGONZADOS / HASTA EN LA JUSTICIA / DIVINA

En la pared de la sala, frente a la puerta del altar, está el grafiti "NO LE TEMO ALA MUERTE…".

## Grafitis

Reutiliza cuatro de gg_azotea: logo de LARP.EXE sobre el adarve norte, logo de Godot en el pabellón, "dexgar estuvo aqui" en la muralla sur y "NO LE TEMO ALA MUERTE…" en la sala.
