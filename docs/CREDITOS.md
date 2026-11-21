# Créditos internos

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
| PSX First Person Arms Free | Drillimpact | Uso comercial permitido sin crédito obligatorio (texto de la página de itch.io) | No, pero se agradece (@Drillimpact_dev en X) | `assets/models/arms/drillimpact_psx_arms/` | [itch.io](https://drillimpact.itch.io/psx-first-person-arms-free) |
| Retro Windows GUI (botones, ventanas, casillas, deslizadores, iconos) | Comp-3 Interactive | Sin licencia escrita en la página. En los comentarios, respondiendo a "¿qué licencia tiene?", el autor (comp3interactive) responde "Just use it however you like, credit isn't required but always appreciated". Connie verificó el 2026-11-21 que el comentario está firmado por el autor | No, pero se agradece | `assets/ui/retro_windows_gui/` (menú de pausa); no se incluyen el `.unitypackage` ni las imágenes de ejemplo | [itch.io](https://comp3interactive.itch.io/retro-windows-gui) |
| Sonidos del prototipo (31 efectos: disparos, recargas, impactos, pasos, interfaz) | Hechos para LARP.EXE | Propios del proyecto, generados por código con `tools/audio/generate_sounds.py` (sin muestras de terceros) | No | `assets/sounds/` | — |
| Pixel Art Cursors (v2, claros y oscuros) | Aspecs Gaming | Uso personal y comercial permitido sin crédito ("It can be used personally and commercially with no crediting required"). El autor pide no revenderlos | No | `assets/ui/cursors/` (cursor del menú) | [itch.io](https://aspecsgaming.itch.io/pixel-art-cursors) |

## Herramientas y motor

| Herramienta | Licencia | ¿Exige crédito? | Enlace |
| --- | --- | --- | --- |
| Godot Engine 4.7 | MIT | Sí, aviso de licencia al distribuir el juego | [godotengine.org/license](https://godotengine.org/license) |
| Jolt Physics (incluido en Godot) | MIT | Incluido en el aviso de licencias de Godot | [github.com/jrouwe/JoltPhysics](https://github.com/jrouwe/JoltPhysics) |

## En espera (no están en el repo)

| Asset | Autor | Motivo |
| --- | --- | --- |
| PSX Subway Station (`train.blend`) | JoeTheBox | La página no indica licencia ni si se permite uso comercial, y en los comentarios el autor dice que usó texturas de textures.com que no son libres. Falta su permiso por escrito. |

## Notas para la pantalla de créditos futura

- Godot exige incluir su aviso de licencia (y el de sus librerías) al distribuir el juego. Se puede mostrar con `Engine.get_license_text()` y `Engine.get_copyright_info()`.
- Los assets CC0 no exigen crédito, pero la idea es mencionarlos igual.
- **Radint exige crédito**: su perfil de itch.io tiene que aparecer en la pantalla de créditos.
- **El repo debe seguir privado** mientras contenga los archivos originales de Archive-94 (su licencia prohíbe redistribuirlos tal cual). Si algún día se hace público, esos archivos se sacan del repo.
