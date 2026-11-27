extends SceneTree
## Prueba del 1v1 y de la elección de mapa (D-040). Primero las reglas sin red
## (jugadores, rondas, mapas de cada modo, selector del menú) y después un
## duelo de verdad: este proceso es el host y lanza al rival
## (tests/net_duel_helper.gd). Se juegan tres rondas: el host gana la 1, el
## rival la 2 y el host la 3 y con ella el duelo.
##
## Uso: godot --headless --script tests/test_duel.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const MAP := "res://scenes/maps/test_map.tscn"
const MENU := "res://scenes/ui/main_menu.tscn"
const PORT := 27991
const RESULT := "user://prueba_duelo_cliente.txt"
const PLAYING := 2
const ENDED := 3

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_rules()
	await _menu()
	await _match()
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _rules() -> void:
	var network: Node = root.get_node("Network")
	_check(GameModes.has(&"1v1"), "existe el modo 1v1")
	_check("al menos 2" in GameModes.start_problem(&"1v1", 1) and GameModes.start_problem(&"1v1", 2) == "", "se juega con 2")
	_check(GameModes.join_problem(&"1v1", 2) != "", "no entra un tercero")
	_check(GameModes.info(&"1v1").rounds == 3 and GameModes.rounds_to_win(&"1v1") == 2, "al mejor de 3: gana quien gana 2")
	_check(GameModes.rounds_to_win(&"ffa") == 1, "el FFA es a una ronda")
	_check(GameModes.default_map(&"1v1") == "gg_india" and GameModes.default_map(&"ffa") == "gg_azotea", "el 1v1 se juega en gg_india y el FFA en gg_azotea")
	for id: StringName in GameModes.ids():
		var ok := true
		for map: String in GameModes.maps_for(id):
			ok = ok and map in network.MAPS and ResourceLoader.exists("res://scenes/maps/%s.tscn" % map)
		_check(ok, "los mapas de %s existen" % id)
	var end_window: GDScript = load("res://scenes/ui/match_end_window.gd")
	_check(end_window.round_result(1, 1, "Host", false) == "¡Ganaste la ronda!", "fin de ronda propia")
	_check(end_window.round_result(2, 1, "Rival", false) == "Ronda para Rival", "fin de ronda ajena")
	_check(end_window.round_result(1, 1, "Host", true) == "¡Ganaste el duelo!", "fin del duelo propio")
	_check(end_window.round_result(2, 1, "Rival", true) == "Ganó el duelo: Rival", "fin del duelo ajeno")


func _menu() -> void:
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	settings.save_path = "user://opciones_prueba.cfg"
	settings.reset_to_defaults()
	settings.host_mode = "ffa"
	settings.host_map = ""
	change_scene_to_file(MENU)
	await _frames(5)
	var menu: Node = current_scene
	var mode_picker: OptionButton = menu.find_child("Mode", true, false)
	var map_picker: OptionButton = menu.find_child("Map", true, false)
	_check(map_picker != null and map_picker.item_count == 2 and menu.selected_map() == "gg_azotea", "el menú ofrece los mapas del FFA, gg_azotea primero")
	for i in mode_picker.item_count:
		if mode_picker.get_item_metadata(i) == &"1v1":
			mode_picker.select(i)
			mode_picker.item_selected.emit(i)
	_check(menu.selected_mode() == &"1v1" and menu.selected_map() == "gg_india", "al elegir 1v1 el mapa pasa a gg_india")
	map_picker.select(1)
	map_picker.item_selected.emit(1)
	_check(settings.host_map == "gg_azotea", "se recuerda el mapa elegido")
	settings.host_mode = "ffa"
	settings.host_map = ""

	_check(network.host(PORT, &"1v1", "no_existe") != "", "un mapa que no existe da error")
	_check(network.host(PORT, &"ffa") == "" and network.server_map == "gg_azotea", "sin elegir, el servidor usa el mapa del modo")
	_check(network.map_path() == "res://scenes/maps/gg_azotea.tscn", "y lo carga")
	network.leave(false)
	_check(network.server_map == "", "al salir se olvida")
	await _frames(2)


func _match() -> void:
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	var achievements: Node = root.get_node("Achievements")
	settings.player_name = "Host"
	achievements.save_path = "user://logros_prueba_host.cfg"
	achievements.reset_progress()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RESULT))

	_check(network.host(PORT, &"1v1", "gg_india") == "", "se abre un servidor de 1v1 en gg_india")
	_check("1V1  gg_india" in network.describe(), "el HUD dice modo y mapa")
	change_scene_to_file(MAP)
	await _frames(5)
	var net: Node = current_scene.get_node("NetPlayers")
	var mode: Node = current_scene.get_node("GunGame")
	mode.countdown_time = 0.5
	mode.round_end_time = 1.5
	mode.end_screen_time = 2.0
	var wins := [0]
	mode.player_won.connect(func(_p: Node) -> void: wins[0] += 1)

	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/net_duel_helper.gd", "--", str(PORT)]
	var pid := OS.create_process(OS.get_executable_path(), args)
	var joined := await _wait(func() -> bool: return net.remote_count() == 1, 25.0)
	_check(joined, "entra el rival")
	if not joined:
		_finish(pid)
		return
	var rival: int = network.players.keys().filter(func(id: int) -> bool: return id != 1)[0]
	await create_timer(1.0).timeout

	mode.start()
	_check(mode.active and mode.rounds == 3 and mode.round_number == 1, "empieza la ronda 1 de 3")
	_check(await _wait(func() -> bool: return mode.phase == PLAYING, 5.0), "termina la cuenta atrás")
	await _wait(func() -> bool: return mode.remote_stats.has(rival), 10.0)
	await create_timer(0.5).timeout

	mode._finish_online(1)
	_check(mode.phase == ENDED and mode.get_round_wins(1) == 1 and not mode.match_over, "el host gana la ronda 1 y la partida sigue")
	_check(is_equal_approx(mode.phase_time_left, mode.round_end_time), "entre rondas se espera menos")
	_check(wins[0] == 0, "ganar una ronda no cuenta como ganar la partida")

	_check(await _wait(func() -> bool: return mode.phase == PLAYING and mode.round_number == 2, 8.0), "empieza la ronda 2")
	_check(mode.get_level(get_first_node_in_group("player")) == 0, "todos vuelven al nivel 1")
	_check(await _wait(func() -> bool: return mode.phase == ENDED, 15.0), "el rival gana la ronda 2 (%d %d %s)" % [mode.phase, mode.round_number, mode.round_wins])
	_check(mode.get_round_wins(rival) == 1 and mode.winner_id == rival and not mode.match_over, "va 1 a 1")

	_check(await _wait(func() -> bool: return mode.phase == PLAYING and mode.round_number == 3, 8.0), "empieza la ronda 3")
	await create_timer(0.5).timeout
	mode._finish_online(1)
	_check(mode.match_over and mode.get_round_wins(1) == 2 and mode.winner_id == 1, "el host gana 2 a 1 y el duelo")
	_check(wins[0] == 1, "ahora sí cuenta como ganar la partida")
	await _frames(2)
	_check(current_scene.get_node("HUD/MatchEnd")._winner_label.text == "¡Ganaste el duelo!", "la ventana dice ¡Ganaste el duelo!")

	_check(await _wait(func() -> bool: return mode.phase == PLAYING, 8.0), "empieza otro duelo")
	_check(mode.round_number == 1 and mode.round_wins.is_empty(), "desde la ronda 1 y 0 a 0")

	var done := await _wait(func() -> bool: return FileAccess.file_exists(RESULT), 30.0)
	_check(done, "el rival terminó su parte")
	if done:
		await create_timer(0.2).timeout
		for line in FileAccess.get_file_as_string(RESULT).strip_edges().split("\n"):
			_check(line.begins_with("OK"), "rival: %s" % line.substr(line.find(" ") + 1).strip_edges())
	_finish(pid)


func _finish(pid: int) -> void:
	root.get_node("Network").leave(false)
	OS.kill(pid)


func _wait(condition: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await process_frame
	return condition.call()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
