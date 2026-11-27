# Créditos internos

**¿Eres autor de un recurso usado aquí y quieres que se retire?** Escribe a dexgarteam@gmail.com y lo sacamos en la siguiente versión.

Registro de todo lo que no hicimos nosotros: assets, herramientas y código de terceros, con su licencia. Sirve para cumplir las licencias y para armar la pantalla de créditos cuando el juego se publique (por ahora no hace falta esa pantalla).

**Regla:** todo PR que agregue algo de terceros lo anota aquí en el mismo PR, con enlace y licencia. Si la licencia no está clara, no entra al repo.

## Equipo

| Persona | Rol |
| --- | --- |
| Connie (Dexgar) | Idea, dirección y diseño |

## Assets de terceros

| Asset | Autor | Licencia | ¿Exige crédito? | Dónde se usa | Enlace |
| --- | --- | --- | --- | --- | --- |
| Prototyping Textures 32px | Emerald Eel | CC0 / dominio público | No, pero se agradece | `assets/textures/prototype/` (mapas de prueba) | [itch.io](https://emerald-eel.itch.io/prototyping-textures-32px) · [autor](https://emerald-eel.itch.io/) |
| Radint's PSX Gun Pack 1 (9 armas, 4 tipos de munición) | Radint | Uso permitido **con crédito obligatorio** a su perfil de itch.io (`LEEME_autor.txt`) | **Sí** | `assets/models/weapons/radint_psx_guns/` | [itch.io](https://radint.itch.io/radints-psx-gun-pack-1) · [autor](https://radint.itch.io/) |
| PSX Knives A (4 cuchillos) | Archive-94 | Archive-94 Asset License (`LICENCIA_Archive-94.pdf`): uso comercial y modificación permitidos; prohibido redistribuir los archivos originales | No, pero se agradece: "Assets by Archive-94" | `assets/models/weapons/archive94_knives/` (textura reducida a 512 px) | [itch.io](https://archive94.itch.io/psx-knives-a) · [autor](https://archive94.itch.io/) |
| Characters PSX 1.2 (Character_07, con poleras roja y azul teñidas para los equipos) | elbolilloduro | Uso comercial permitido sin crédito; **prohibido volver a subirlo**, aunque esté modificado (por eso el repo sigue privado). Convertido de `.fbx` a `.glb` | No | `assets/models/characters/character_07/` (cuerpo del jugador) | — |
| PSX First Person Arms Free | Drillimpact | Uso comercial permitido sin crédito obligatorio (texto de la página de itch.io) | No, pero se agradece (@Drillimpact_dev en X) | `assets/models/arms/drillimpact_psx_arms/` | [itch.io](https://drillimpact.itch.io/psx-first-person-arms-free) |
| Retro Windows GUI (botones, ventanas, casillas, deslizadores, iconos) | Comp-3 Interactive | Sin licencia escrita en la página. En los comentarios, respondiendo a "¿qué licencia tiene?", el autor (comp3interactive) responde "Just use it however you like, credit isn't required but always appreciated". Connie verificó el 2026-11-21 que el comentario está firmado por el autor | No, pero se agradece | `assets/ui/retro_windows_gui/` (menú de pausa); no se incluyen el `.unitypackage` ni las imágenes de ejemplo | [itch.io](https://comp3interactive.itch.io/retro-windows-gui) |
| The Free Firearm Sound Library (disparos) | Ben Jaszczak, Brian Nelson, Kevin Heras, Matthew Nanney | CC0 / dominio público ("CC0 NO RIGHTS RESERVED") | No, pero se agradece | `assets/sounds/shot_*.wav` (recortados a un tiro, mono 44,1 kHz) | [OpenGameArt](https://opengameart.org/content/the-free-firearm-sound-library) |
| Voiceover Pack: Fighter | Kenney | CC0 (`License.txt` del pack) | No, pero se agradece: "Kenney.nl" | `assets/sounds/voice_1..5.wav`, `go.wav`, `win.wav`, `lose.wav` | [OpenGameArt](https://opengameart.org/content/voiceover-pack-fighter-40-taunts) · [kenney.nl](https://kenney.nl) |
| Jump Landing Sound | MentalSanityOff (subido a OpenGameArt por qubodup) | CC0 | No | `assets/sounds/land.wav` | [OpenGameArt](https://opengameart.org/content/jump-landing-sound) · [Freesound](https://freesound.org/people/MentalSanityOff/sounds/148796/) |
| Gun reload sounds (grabados con armas de airsoft) | SpringySpringo | CC0 | No, pero se agradece | `assets/sounds/reload.wav`, `reload_rifle.wav`, `pump.wav` | [OpenGameArt](https://opengameart.org/content/gun-reload-sounds) |
| 11 male human pain/death sounds | Michel Baradari (subido por qubodup) | CC-BY 3.0 | **Sí**: "Michel Baradari" | `assets/sounds/hurt_1..6.wav`, `death_1..2.wav` | [OpenGameArt](https://opengameart.org/content/11-male-human-paindeath-sounds) |
| Postive Sounds (`positive 1.mp3`) | remaxim | CC-BY-SA 3.0 (o GPL 2/3, a elegir); se usa bajo CC-BY-SA 3.0 | **Sí**: "remaxim". El sonido recortado sigue bajo CC-BY-SA 3.0 | `assets/sounds/level_up.wav` (recortado a 1,25 s, mono 44,1 kHz) | [OpenGameArt](https://opengameart.org/content/postive-sounds) |
| Source-like Godot Logos (`GodotColorWhite.png`) | spzi | Tipo CC-BY (`License-Read-Me.txt`, incluido); prohíbe usarlos para entrenar IA o como entrada de IA generativa | **Sí**: "Source-like Godot Engine Logo Redesign: spzi.net" | `assets/logos/godot_source_like/` (recortado y reducido a 512 px; franja de logos del menú principal) | [itch.io](https://spzi.itch.io/godotsource) |
| Bullet Decal (agujero de bala) | musdasch | CC0 | No | `assets/textures/decals/bullet_hole.png` (reducido a 128 px) | [OpenGameArt](https://opengameart.org/content/bullet-decal) |
| Half-Life 2-like Godot Engine splash screen (**provisional**) | enderprism (con el logo de spzi y música de vandoorea) | Tipo CC-BY según `License-Read-Me.txt`; prohíbe usarlo para entrenar IA. **Ojo:** la música es "Half-Life - Hazardous Environments [Remix]", un remix de un tema de Valve, así que su licencia no está clara. Connie decidió usarlo hasta encontrar reemplazo (2026-11-21) | **Sí**: "Half-Life 2-like Godot Engine splash screen: enderprism.codeberg.page", "Source-like Godot Engine Logo Redesign: spzi.net", "Half-Life - Hazardous Environments [Remix]: vandoorea.bandcamp.com" | `assets/video/splash_godot_hl2.ogv` (pantalla de arranque) | [itch.io](https://endxrprism.itch.io/hl2-godot-splash-screen) · [música](https://vandoorea.bandcamp.com/track/t1-2) |
| Tiny Texture Pack 1, 2 y 3 (15 texturas) y Seamless Sky Backgrounds (2 cielos, retocados) | Screaming Brain Studios | CC0 / dominio público (`LICENCIA_SBS.txt`) | No, pero se agradece | `assets/textures/world/` (mapa gg_azotea); la lista de qué textura es cuál está en `LEEME.txt` | [itch.io](https://screamingbrainstudios.itch.io/) |
| Logo de Godot (versión en spray dibujada por código) | Andrea Calabró | CC BY 4.0 | **Sí**: "Godot logo by Andrea Calabró, CC BY 4.0" | `assets/textures/decals/graffiti/godot_logo.png` (grafiti en gg_azotea) | [godotengine.org/press](https://godotengine.org/press/) |
| Grafitis de gg_azotea (frases, dibujos, logo de LARP.EXE, grafiti de Claude Code) y jingle del grafiti secreto | Hechos para LARP.EXE | Propios del proyecto, generados con `tools/art/make_graffiti.py` (con las fuentes del juego) y `tools/audio/make_vibe_jingle.py`. El de Claude Code es un dibujo propio, no el logo oficial | No | `assets/textures/decals/graffiti/` | — |
| Inspiración del mapa gg_azotea: `ankh_morpork` (Counter-Strike 1.6, 2017) | leggie | No se usa ningún archivo del mapa original (su licencia es solo para CS 1.6); se toma el ambiente, con trazado propio | Sí, como inspiración: "Inspirado en ankh_morpork de leggie" | `scenes/maps/gg_azotea.tscn` | — |
| Inspiración del mapa gg_india: mapa de Counter-Strike 1.6 de las capturas de Connie (probablemente `awp_india`) | Autor por confirmar | No se usa ningún archivo del mapa original; se toma el ambiente, con trazado propio | Sí, como inspiración, cuando se confirme el autor | `scenes/maps/gg_india.tscn` | — |
| Textura de arena de gg_india | Hecha para LARP.EXE | Propia del proyecto, generada con `tools/art/make_sand.py` | No | `assets/textures/world/own/arena.jpg` | — |
| Modelo del altar de la Santa Muerte (gg_india) y sus texturas | Hecho para LARP.EXE | Propio del proyecto, generado con `tools/art/build_altar_santa_muerte.gd` a partir de una foto de Connie (no se copió ningún modelo) | No | `assets/models/altar/` | — |
| Sonidos del prototipo (impactos, pasos, interfaz) | Hechos para LARP.EXE | Propios del proyecto, generados por código con `tools/audio/generate_sounds.py` (sin muestras de terceros) | No | `assets/sounds/` (el resto) | — |
| Animaciones del jugador (quieto, caminar, correr, agacharse, saltar, morir) | Hechas para LARP.EXE | Propias del proyecto, generadas por código con `tools/art/build_player_anims.gd` | No | `assets/models/characters/character_07/animaciones.tres` | — |
| Logo, ícono y fondo del menú | Hechos para LARP.EXE | Propios del proyecto, generados con `tools/art/make_branding.py` (usa Special Elite, ya anotada arriba) | No | `assets/branding/` | — |
| Special Elite | Brian J. Bonislawsky (Astigmatic) | Apache 2.0 (`LICENSE.txt`) | No; se incluye la licencia | `assets/fonts/special_elite/` (títulos cortos, ventana de fin de partida) | [Google Fonts](https://fonts.google.com/specimen/Special+Elite) |
| Oswald (Regular, Medium, Bold) | The Oswald Project Authors (Vernon Adams y otros) | SIL Open Font License 1.1 (`OFL.txt`) | No; se incluye la licencia | `assets/fonts/oswald/` (HUD, registro de bajas, menús) | [Google Fonts](https://fonts.google.com/specimen/Oswald) |
| VT323 | The VT323 Project Authors (Peter Hull) | SIL Open Font License 1.1 (`OFL.txt`) | No; se incluye la licencia | `assets/fonts/vt323/` (datos del HUD; consola más adelante) | [Google Fonts](https://fonts.google.com/specimen/VT323) |
| Courier Prime (Regular, Bold) | The Courier Prime Project Authors (Quote-Unquote Apps) | SIL Open Font License 1.1 (`OFL.txt`) | No; se incluye la licencia | `assets/fonts/courier_prime/` (todavía sin usar: tarjetas tipo diccionario) | [Google Fonts](https://fonts.google.com/specimen/Courier+Prime) |
| Pixel Art Cursors (v2, claros y oscuros) | Aspecs Gaming | Uso personal y comercial permitido sin crédito ("It can be used personally and commercially with no crediting required"). El autor pide no revenderlos | No | `assets/ui/cursors/` (cursor del menú) | [itch.io](https://aspecsgaming.itch.io/pixel-art-cursors) |

## Herramientas y motor

| Herramienta | Licencia | ¿Exige crédito? | Enlace |
| --- | --- | --- | --- |
| Godot Engine 4.7 | MIT | Sí, aviso de licencia al distribuir el juego | [godotengine.org/license](https://godotengine.org/license) |
| Jolt Physics (incluido en Godot) | MIT | Incluido en el aviso de licencias de Godot | [github.com/jrouwe/JoltPhysics](https://github.com/jrouwe/JoltPhysics) |

## Aprobados, todavía sin usar (no están en el repo)

| Asset | Autor | Licencia | ¿Exige crédito? | Para qué | Enlace |
| --- | --- | --- | --- | --- | --- |
| Big Explosion (`DeathFlash.flac`, del juego Yo Frankie!) | Blender Foundation | CC-BY 3.0 | **Sí** | Explosiones, cuando haya | [OpenGameArt](https://opengameart.org/content/big-explosion) |
| Nature Sounds Pack | Antoinemax (Antoine Goumain) | CC-BY 4.0 | **Sí** | Pasos en pasto y ambiente de mapas abiertos | [OpenGameArt](https://opengameart.org/content/nature-sounds-pack) |
| 13 Ambient Machine Sounds | Michael Brigida y alumnos de Berklee | CC-BY 3.0 | **Sí** (texto completo en la página) | Ambiente de mapas | [OpenGameArt](https://opengameart.org/content/13-ambient-machine-sounds) |
| Blood Splatter | ExileGL | CC0 | No | Manchas de sangre | [OpenGameArt](https://opengameart.org/content/blood-splatter) |
| Plants Textures Pack 03 | Yughues | CC0 | No | Plantas (texturas con normal y especular) | [OpenGameArt](https://opengameart.org/content/plants-textures-pack-03) |
| Female Hurt Grunts & Groans | Nocturnal_Vanguard (voz de AuraVoice) | CC0 | No | Personajes femeninos | [OpenGameArt](https://opengameart.org/content/female-hurt-grunts-groans) |

## En espera (no están en el repo)

| Asset | Autor | Motivo |
| --- | --- | --- |
| Menu selection click, pasos de jute, 100 CC0 SFX #2, heartbeat, picked coin, voz de computadora (cydark), lava loop | Varios | No se pudo leer la página para confirmar la licencia. |
| PSX Subway Station (`train.blend`) | JoeTheBox | La página no indica licencia ni si se permite uso comercial, y en los comentarios el autor dice que usó texturas de textures.com que no son libres. Falta su permiso por escrito. |

## Notas para la pantalla de créditos

La ventana **Créditos** del menú principal (desde la 0.1.30, D-036) lee este archivo: muestra las tablas "Equipo", "Assets de terceros" y "Herramientas y motor" (nombre, autor y la licencia hasta la primera nota), el texto entre comillas de la columna "¿Exige crédito?" cuando dice **Sí**, o sus enlaces si no hay texto, y los avisos de licencia de Godot. Al agregar un asset, escribe la licencia primero y las notas después de un paréntesis, punto y coma o coma, y el crédito pedido entre comillas.

- Godot exige incluir su aviso de licencia (y el de sus librerías) al distribuir el juego. La ventana lo muestra con `Engine.get_license_text()`, `Engine.get_copyright_info()` y `Engine.get_license_info()`.
- Los assets CC0 no exigen crédito, pero la idea es mencionarlos igual.
- **Radint exige crédito**: su perfil de itch.io tiene que aparecer en la pantalla de créditos.
- **Pedidos de retiro:** si un autor pide sacar un recurso, se retira en el siguiente PR. Contacto: **dexgarteam@gmail.com**.
- **Michel Baradari exige crédito** (CC-BY 3.0) por los sonidos de daño y muerte.
- **remaxim exige crédito** (CC-BY-SA 3.0) por el sonido de subir de nivel.
- **El repo debe seguir privado** mientras contenga los archivos originales de Archive-94 (su licencia prohíbe redistribuirlos tal cual). Si algún día se hace público, esos archivos se sacan del repo.
