# LARP.EXE · Guía de dirección artística

Aprobada por Connie el 2026-11-21. Fuente editable: [Claude Doc](https://claude.ai/artifact/6YukrKzJUKq2YjoDZ32Cig); si cambias una, cambia la otra.

LARP.EXE se ve como un juego de Source de 2004 a 2010 jugado en un monitor viejo, con la capa grunge roja y negra de hoy que imita esa época.

## Pilares visuales

1. **Juego de PC de la era Source, no de PSX.** Geometría de bloques tipo mapa de mod (brushes), texturas nítidas de resolución media con filtrado, luz suave y modelos de pocos polígonos, como un shooter de PC de 2004 a 2010. Muchos packs dicen "PSX" porque es lo más parecido a Source que se encuentra con licencia libre; los usamos y los ajustamos al look Source, no al revés. No copiamos assets ni mapas de Valve: solo el espíritu.
2. **Interfaz de Windows 2000 y cultura de servidor.** Menús con ventanas grises y barra azul (ya en el menú de pausa), consola, listas de servidores, sprays y registro de bajas.
3. **Grunge rojo y negro para la marca.** Logo, pantallas de carga, menú principal y material de Itch.io y Discord usan negro, rojo y blanco hueso, letras desgastadas y alto contraste.
4. **Filtro retro encima de todo.** El postproceso que ya existe (viñeta, grano, desaturación leve y corrimiento de color) es el look por defecto; se puede apagar con F2.
5. **Legible antes que bonito.** En combate el jugador siempre distingue enemigos, vida y munición, aunque haya grano y poca resolución.

## Paleta

Ocho colores cubren marca, HUD y menús. Los marcados "ya en el juego" salen del código actual (`hud.gd`, `retro_theme.gd`, `weapon_holder.gd`); el resto son propuestos.

| Nombre | Hex | Uso | Origen |
| --- | --- | --- | --- |
| Negro carbón | `#0B0B0C` | Fondos de marca, pantallas de carga, barras del HUD | Propuesto |
| Gris asfalto | `#2A2A2D` | Paneles oscuros, sombras de texto | Propuesto |
| Blanco hueso | `#E8E2D4` | Texto sobre negro, papel de las tarjetas tipo diccionario | Propuesto |
| Rojo señal | `#F23333` | Avisos, vida baja, muerte, acentos del logo | Ya en el juego (HUD) |
| Rojo sangre | `#B30D0D` | Sangre, impactos en jugadores, grunge del logo | Ya en el juego (impactos) |
| Gris Windows | `#D4D0C8` | Ventanas y botones de menú | Ya en el juego (menú de pausa) |
| Azul barra de título | `#000080` | Barra de título de ventanas | Ya en el juego (menú de pausa) |
| Celeste protección | `#80CCFF` | Vida con protección al reaparecer, equipo azul | Ya en el juego (HUD) |

Regla: en la marca solo negro, rojo y blanco hueso; el gris y el azul de Windows quedan para las ventanas de menú. Para Red vs Blue se usan rojo señal y celeste protección, que se distinguen también con daltonismo rojo-verde.

## Tipografías y UI

Estas son las fuentes del juego (en `assets/fonts/` desde 0.1.19, cargadas con `scripts/ui/ui_fonts.gd`), todas de Google Fonts con licencia libre para juegos comerciales (OFL o Apache 2.0, que permiten incluir el archivo en el juego).

| Rol | Fuente elegida | Alternativa | Licencia | Dónde |
| --- | --- | --- | --- | --- |
| Títulos y logo (desgastada) | [Special Elite](https://fonts.google.com/specimen/Special+Elite) (máquina de escribir), elegida | [Rubik Distressed](https://fonts.google.com/specimen/Rubik+Distressed) | Apache 2.0 / OFL | Logo, menú principal, pantalla de fin |
| HUD y carteles (condensada, alto contraste) | [Oswald](https://fonts.google.com/specimen/Oswald), elegida | [Anton](https://fonts.google.com/specimen/Anton) o [Bebas Neue](https://fonts.google.com/specimen/Bebas+Neue) | OFL | Vida, munición, arma, reloj, registro de bajas |
| Consola y datos (monoespaciada) | [VT323](https://fonts.google.com/specimen/VT323), elegida | [Share Tech Mono](https://fonts.google.com/specimen/Share+Tech+Mono) | OFL | Consola, chat, lista de servidores, IP |
| Tarjetas tipo diccionario (opcional) | [Courier Prime](https://fonts.google.com/specimen/Courier+Prime), elegida | [Libre Baskerville](https://fonts.google.com/specimen/Libre+Baskerville) | OFL | Pantallas de carga con "definiciones" de modos y armas |

Reglas de UI:

- Ventanas de menú: tema Windows retro actual (Comp-3), con filtro nearest y cursores de Aspecs.
- HUD: texto blanco hueso o rojo señal sobre sombra de 1 px gris asfalto; nunca texto sobre texto sin fondo.
- Tamaños mínimos a 1080p: 14 px en texto de menú, 16 px en HUD, 20 px en números grandes (vida, munición).
- La fuente desgastada solo va en títulos cortos; nunca en números ni en textos de más de una línea.
- Cada fuente entra al repo con su `OFL.txt` o `LICENSE.txt` y se anota en `CREDITOS.md`.

## Modelos y texturas

El objetivo es el nivel de detalle de un juego de Source, no el de PSX. Los límites parten de lo que ya tenemos (armas de Radint de 700 a 1.400 triángulos, brazos de Drillimpact de 1.176) y dejan margen para subir detalle, siempre que corra bien en una GTX 1050 Ti.

| Tipo | Triángulos | Textura | Notas |
| --- | --- | --- | --- |
| Arma en primera persona | 700 – 3.000 | 512 – 1.024 px | Los de Radint valen; los nuevos pueden tener más detalle. Escala por largo real |
| Brazos en primera persona | 1.000 – 3.000 | 512 px | Mismo esqueleto para todas las animaciones |
| Personaje (jugador, NPC) | 2.000 – 6.000 | 512 – 1.024 px | Un material principal; colores de equipo por tinte |
| Prop chico (caja, botella, cono) | 50 – 800 | 128 – 256 px | Colisión simple (caja o cápsula) |
| Prop grande (auto, mueble, contenedor) | 800 – 4.000 | 256 – 512 px | Colisión con pocas formas convexas |
| Superficie de mapa | — | 256 – 512 px | Unos 128 – 256 px por metro, como las texturas de mapas de Source |
| Decal (impacto, spray, grafiti) | — | 64 – 256 px | PNG con transparencia |

Reglas generales:

- **Filtrado:** texturas de mundo y modelos con filtro lineal y mipmaps, como en Source. El filtro nearest (pixelado) queda solo para la UI en pixel art y los cursores. Las texturas de prototipo de 32 px se reemplazan en la etapa D.
- **Material:** textura de color más normal map opcional (Source usaba bump maps). Sin PBR completo ni reflejos en tiempo real; brillo con un mapa especular simple si hace falta.
- **Assets PSX:** si una textura viene muy pixelada, se prueba con filtro lineal; si se ve mal así, se rehace o se busca otra. No se agrega temblor de vértices ni texturas "afines" de PSX.
- **Formatos:** `.glb` para modelos y `.png` para texturas; sin `.fbx`, `.blend` ni `.unitypackage` en el repo (decisión ya tomada en 0.1.6).
- **Escala:** 1 unidad = 1 metro; jugador de 1,8 m. El origen del modelo va en la base (props) o en la empuñadura (armas).
- **Texturas grandes se reducen** al máximo de la tabla antes de entrar.
- **Carpetas:** `assets/<tipo>/<autor>_<pack>/` con el archivo de licencia del autor dentro; nombres de archivo en minúsculas con guion bajo.

## Assets que ya tenemos

Resumen de `docs/CREDITOS.md` (0.1.19); la lista completa y los créditos exactos están ahí. Dos cosas obligan: Radint exige crédito y Archive-94 obliga a que el repo siga privado.

| Asset | Autor | Condición que importa |
| --- | --- | --- |
| Texturas de prototipo 32 px | Emerald Eel | CC0, sin condiciones |
| PSX Gun Pack 1 (9 armas, munición) | Radint | **Crédito obligatorio** en la pantalla de créditos |
| PSX Knives A (4 cuchillos) | Archive-94 | **No redistribuir originales**: repo privado o sacarlos antes de hacerlo público |
| PSX First Person Arms | Drillimpact | Uso comercial sin crédito obligatorio |
| Retro Windows GUI | Comp-3 Interactive | Permiso del autor en comentario de itch.io (verificado por Connie) |
| Pixel Art Cursors | Aspecs Gaming | Libre sin crédito; no revenderlos |
| Sonidos generados | Propios | Generados por código (`tools/audio/generate_sounds.py`) |
| Disparos, recargas, pasos, voces de cuenta atrás, dolor y muerte | Varios (OpenGameArt, Kenney, itch.io) | CC0 o CC-BY; ver `CREDITOS.md` |
| Agujero de bala | musdasch (OpenGameArt) | CC0 |
| Splash Godot estilo Half-Life 2 | enderprism, spzi, vandoorea | **Provisional**: crédito obligatorio; se cambia si alguien lo pide (dexgarteam@gmail.com) |
| PSX Subway Station | JoeTheBox | **En espera**: sin licencia y con texturas de textures.com |

## Biblioteca de itch.io (todavía no en el repo)

Packs que juntaste el 21 de noviembre, revisados contra su página. Entran al repo cuando una etapa los use, con su línea en `CREDITOS.md`. La base de texturas de mapas serán los packs de Screaming Brain Studios: CC0 y a 512 px, justo lo que pide la guía.

| Pack | Autor | Licencia | Encaja con la guía | Para qué | Estado |
| --- | --- | --- | --- | --- | --- |
| Photorealistic Texture Pack 1 y 2 | Screaming Brain Studios | CC0 | Sí, 512 px | Superficies de mapa (concreto, metal, ladrillo) | Listo para usar |
| Tiny Texture Pack 1, 2 y 3 | Screaming Brain Studios | CC0 (License.txt) | Sí, 512 px | Superficies y detalles | Listo para usar |
| Noise Texture Pack | Screaming Brain Studios | CC0 | Sí | Mezclar suciedad y desgaste | Listo para usar |
| Free Modular Building Kit | ALEX (apfelgarten) | CC0 | Sí, texturas de 1.024–1.280 px que hay que bajar a 512 | Edificios del primer mapa | Listo para usar |
| RetroUrban Free | Binbun3D | CC-BY 4.0, **crédito obligatorio** | A medias: 128 px, pero trae normal maps | Fachadas de fondo | Listo para usar |
| PS1 Fire | Limphands | CC0 | Sí | Fuego y explosiones | Listo para usar |
| PSX Style Cars | GGBot | CC0 | A medias: texturas de 128 px y en `.obj` | Autos de decorado | Listo para usar |
| PSX Retro Style Tree Pack | Elegant Crow | CC0 (fotos de Pixabay transformadas) | A medias: 128 px | Árboles | Listo para usar |
| N64 Stair Texture Template | Emerald Eel | CC0 | No: es un truco para escaleras planas | Solo si hace falta ahorrar polígonos | Opcional |
| PSX MED PACK | Retro Assets Library | Propia: uso comercial sí; **no se puede redistribuir ni modificado** | Sí, 1.024 px | Botiquines y vida | Usable, pero obliga a que el repo siga privado, como Archive-94 |
| Trash and Debris | MCSTEEG | Propia: uso comercial sí; no redistribuirlo como propio | — | Basura y escombros | Usable; archivo recibido |
| Dieselpunk Tanks | chilly-durango | CC0 (dos texturas son fotos de dominio público de pixnio y piqsels) | — | Decorado | Listo para usar |
| Characters PSX y Extras | elbolilloduro | Propia: uso comercial sin crédito; **no se puede volver a subir** | Texturas de 512 px | **Modelo de jugador (etapa C2)** | Usable: uso comercial sí, sin crédito; prohibido volver a subirlo aunque esté modificado, así que el repo sigue privado. Trae 137 personajes con y sin esqueleto (policías, civiles, bomberos, médicos, trajes de materiales peligrosos, asesinos) |
| PSX Style Walls & Fences | valsekamerplant | CC0 (texturas CC0) | 256 px | Rejas y muros | Listo para usar |
| PSX Style Opulent Office | valsekamerplant | CC0 (texturas CC0 o fotos propias) | 64–512 px | Interior de oficina | Listo para usar |
| Experimental Quake-like Textures | potassifier | CC0 (confirmado por el autor en comentarios) | 128 px | Paredes de metal | Listo para usar |

También en OpenGameArt, todos CC0: Bullet Decal (ya en el juego desde 0.1.18), Blood Splatter, Seamless Sky Backgrounds (cielos de los mapas) y Plants Textures Pack 03. Los logos de Godot estilo Source de spzi piden crédito y sirven para el arranque. El splash estilo Half-Life 2 se usa de forma provisional desde 0.1.18 hasta encontrar reemplazo; su música es un remix de un tema de Valve, así que es lo primero que se retira si llega una queja.

## Assets que faltan

Lo más urgente es el modelo de jugador y el logo, porque la etapa C (red) necesita ver a los demás y un menú principal. Ordenado por la etapa del roadmap que lo pide.

| Asset | Para qué | Etapa | Dónde buscar primero |
| --- | --- | --- | --- |
| Logo e ícono de LARP.EXE | Menú principal, ejecutable, Itch.io, Discord | C1 | **Hecho en 0.1.22** (`assets/branding/`, D-027) |
| Fondo del menú principal | Pantalla de crear servidor o unirse | C1 | **Hecho en 0.1.22** (captura del mapa en duotono, D-027) |
| Modelo de jugador con animaciones (quieto, caminar, correr, agacharse, saltar, morir) | Ver a los demás jugadores | C2 | **Hecho en 0.1.23**: Character_07 de Characters PSX con animaciones propias (`assets/models/characters/character_07/`, D-028). Se pueden cambiar por las de Quaternius más adelante |
| Variantes de equipo (rojo y azul) | Red vs Blue | Después de C | Tinte del mismo modelo |
| Íconos de armas | Registro de bajas y HUD | C4 | Dibujados por nosotros a partir de los modelos |
| Texturas de mapa reales (concreto, ladrillo, metal, madera, asfalto) | Primer mapa de Gun Game | D | ambientCG, Poly Haven, reducidas a 256 – 512 px |
| Props con física (cajas, barriles, conos, sillas) | Sandbox | D | Kenney, Quaternius |
| Decals: sangre, grafiti, sprays (el agujero de bala ya está) | Impactos y cultura de servidor | D | Blood Splatter (OGA, CC0) o propios |
| Cielo (skybox) | Mapas abiertos | D | Seamless Sky Backgrounds (OGA, CC0) o Poly Haven |
| Partículas: chispas, humo, casquillos | Disparos e impactos | D | Propios o CC0 |
| NPC civiles | Hidden and Seek | Después de F | Mismo modelo de jugador con otras texturas |
| Agentes FBI e insurgentes | Modo FBI | Después de F | Quaternius o encargo |
| Juggernaut (armadura pesada) | Modo Juggernaut | Después de F | Variante del modelo de jugador |

## Fuentes con licencia segura

Regla: entra al repo solo lo que tenga licencia escrita que permita uso comercial y modificación. Lo ideal es CC0; CC-BY vale anotándolo en créditos.

| Sitio | Qué tiene | Licencia |
| --- | --- | --- |
| [Kenney](https://kenney.nl/assets) | Props, personajes, UI, partículas | CC0 |
| [Quaternius](https://quaternius.com) | Personajes animados, armas, props | CC0 |
| [ambientCG](https://ambientcg.com) | Texturas de superficie | CC0 |
| [Poly Haven](https://polyhaven.com) | Texturas, cielos HDRI, modelos | CC0 |
| [Google Fonts](https://fonts.google.com) | Tipografías | OFL o Apache 2.0 |
| [OpenGameArt](https://opengameart.org) | De todo | Varía: solo CC0, CC-BY u OFL |
| [itch.io](https://itch.io/game-assets/tag-psx) | Packs low poly y "PSX" como los que ya usamos (lo más cercano al estilo Source) | Varía: leer la página y el archivo de licencia |

Qué no entra:

- Nada sacado de juegos de Valve u otros (modelos, texturas, sonidos, mapas de Source), aunque la estética sea esa.
- Licencias NC (no comercial) o ND (sin modificar), porque cierran la puerta a vender o a ajustar el asset.
- Packs sin licencia escrita, como PSX Subway Station, salvo permiso del autor por escrito.
- Texturas de textures.com u otros sitios de pago dentro de packs gratis.

Para cada asset nuevo: guardar la licencia en su carpeta, reducir texturas a la tabla de arriba, convertir a `.glb` y `.png`, y anotarlo en `CREDITOS.md` en el mismo PR.
