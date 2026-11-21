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

## Herramientas y motor

| Herramienta | Licencia | ¿Exige crédito? | Enlace |
| --- | --- | --- | --- |
| Godot Engine 4.7 | MIT | Sí, aviso de licencia al distribuir el juego | [godotengine.org/license](https://godotengine.org/license) |
| Jolt Physics (incluido en Godot) | MIT | Incluido en el aviso de licencias de Godot | [github.com/jrouwe/JoltPhysics](https://github.com/jrouwe/JoltPhysics) |

## Notas para la pantalla de créditos futura

- Godot exige incluir su aviso de licencia (y el de sus librerías) al distribuir el juego. Se puede mostrar con `Engine.get_license_text()` y `Engine.get_copyright_info()`.
- Los assets CC0 no exigen crédito, pero la idea es mencionarlos igual.
