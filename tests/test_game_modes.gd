extends SceneTree
## Prueba del sistema de modos (D-037): reglas de cada modo, requisitos de
## jugadores, el host abre el servidor con un modo y el menú lo elige.
##
## Uso: godot --headless --script tests/test_game_modes.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const MENU := "res://scenes/ui/main_menu.tscn"
const PORT := 27996

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings: Node = root.get_node("Settings")
	settings.save_path = "user://opciones_prueba_modos.cfg"
	settings.reset_to_defaults()
	_test_rules()
	_test_network()
	await _test_menu()
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_rules() -> void:
	var modes: GDScript = load("res://scripts/game/game_modes.gd")
	var ids: Array = modes.ids()
	_check(&"ffa" in ids, "existe el modo FFA")
	for id: StringName in ids:
		var rules: Dictionary = modes.info(id)
		var complete := true
		for key in ["name", "short", "description", "min_players", "max_players", "teams", "rounds"]:
			complete = complete and rules.has(key)
		_check(complete, "el modo %s tiene todas sus reglas" % id)
		_check(rules.min_players >= 1 and rules.min_players <= rules.max_players, "el modo %s pide entre %d y %d jugadores" % [id, rules.min_players, rules.max_players])
	_check(modes.info(&"no_existe") == modes.info(&"ffa"), "un modo que no existe cae en FFA")
	_check("al menos 2" in modes.start_problem(&"ffa", 1), "FFA no empieza con 1 jugador")
	_check(modes.start_problem(&"ffa", 2) == "", "FFA empieza con 2")
	_check(modes.start_problem(&"ffa", 9) != "", "FFA no empieza con más de 8")
	_check(modes.join_problem(&"ffa", 7) == "", "en FFA entra el octavo")
	_check("lleno" in modes.join_problem(&"ffa", 8), "en FFA no entra el noveno")


func _test_network() -> void:
	var network: Node = root.get_node("Network")
	_check("no existe" in network.host(PORT, &"inventado").to_lower() or "No existe" in network.host(PORT, &"inventado"), "no se abre un servidor con un modo que no existe")
	_check(network.host(PORT, &"ffa") == "", "se abre un servidor FFA")
	_check(network.mode_id == &"ffa" and "FFA" in network.describe(), "el servidor dice su modo (%s)" % network.describe())
	network.leave(false)
	_check(network.mode_id == &"ffa" and network.describe() == "", "al salir vuelve al modo por defecto")


func _test_menu() -> void:
	change_scene_to_file(MENU)
	await _frames(3)
	var menu := current_scene
	var picker: OptionButton = menu.find_child("Mode", true, false)
	_check(picker != null and picker.item_count == load("res://scripts/game/game_modes.gd").ids().size(), "el menú lista los modos")
	if picker != null:
		_check(menu.selected_mode() == &"ffa", "por defecto se elige FFA")
		_check("Gun Game FFA" in picker.get_item_text(0) and "2-8" in picker.get_item_text(0), "cada modo muestra cuántos jugadores pide (%s)" % picker.get_item_text(0))


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
