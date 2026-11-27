class_name MapLighting
extends Node
## Elige la luz del mapa: deja el hijo "Day" (nublado) o "Night" (noche) y
## borra el otro. Hasta que el host elija la luz al crear la partida (0.1.31),
## la noche se prueba lanzando el juego con `-- --noche`.

enum Mode { DAY, NIGHT }

## Luz fija para pruebas; AUTO usa la línea de comandos.
@export_enum("Auto", "Día", "Noche") var force := 0


func _ready() -> void:
	apply(current_mode())


func current_mode() -> Mode:
	if force == 1:
		return Mode.DAY
	if force == 2:
		return Mode.NIGHT
	return Mode.NIGHT if OS.get_cmdline_user_args().has("--noche") else Mode.DAY


func apply(mode: Mode) -> void:
	var keep := "Night" if mode == Mode.NIGHT else "Day"
	for child in get_children():
		if child.name != keep:
			remove_child(child)
			child.queue_free()
