extends SceneTree
## Ayudante de tests/test_duel.gd: el rival del host en un 1v1. Recibe el
## modo y el mapa, gana la segunda ronda y ve que el host gana el duelo.
## Escribe el resultado en user://prueba_duelo_cliente.txt. No se corre solo.

const MAP := "res://scenes/maps/test_map.tscn"
const RESULT := "user://prueba_duelo_cliente.txt"
const PLAYING := 2
const ENDED := 3

var _lines: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var port := int(args[0]) if args.size() > 0 else 27991
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	var achievements: Node = root.get_node("Achievements")
	settings.save_path = "user://opciones_prueba_duelo.cfg"
	settings.reset_to_defaults()
	settings.player_name = "Rival"
	achievements.save_path = "user://logros_prueba_duelo.cfg"
	achievements.reset_progress()

	network.join("127.0.0.1:%d" % port)
	var connected := await _wait(func() -> bool: return network.is_online(), 10.0)
	_check(connected, "se conecta al host")
	if connected:
		_check(network.mode_id == &"1v1", "recibe el modo 1v1")
		_check(network.server_map == "gg_india", "recibe el mapa que eligió el host (gg_india)")
		change_scene_to_file(MAP)
		await _wait(func() -> bool: return current_scene != null and current_scene.has_node("GunGame"), 5.0)
		await _play()
	var file := FileAccess.open(RESULT, FileAccess.WRITE)
	file.store_string("\n".join(_lines))
	file.close()
	achievements.reset_progress()
	network.leave(false)
	await create_timer(0.5).timeout
	quit()


func _play() -> void:
	var network: Node = root.get_node("Network")
	var mode: Node = current_scene.get_node("GunGame")
	var hud: Node = current_scene.get_node("HUD")
	# Los mismos tiempos cortos que usa el host en la prueba.
	mode.countdown_time = 0.5
	mode.round_end_time = 1.5
	mode.end_screen_time = 2.0
	var started := await _wait(func() -> bool: return mode.active and mode.phase == PLAYING, 30.0)
	_check(started and mode.rounds == 3 and mode.round_number == 1, "recibe la ronda 1 de 3 (%s, %d de %d)" % [started, mode.round_number, mode.rounds])
	var first := await _wait(func() -> bool: return mode.phase == ENDED, 20.0)
	await _frames(2)
	_check(first and mode.get_round_wins(1) == 1 and not mode.match_over, "el host gana la ronda 1, la partida sigue (%s %s %s)" % [first, mode.round_wins, mode.match_over])
	_check(hud.get_node("MatchEnd")._winner_label.text == "Ronda para Host", "la ventana dice Ronda para Host")
	_check("Siguiente ronda" in hud.get_node("MatchEnd")._restart_label.text, "y que viene la siguiente ronda")

	var second := await _wait(func() -> bool: return mode.phase == PLAYING and mode.round_number == 2, 15.0)
	_check(second, "empieza la ronda 2")
	await _frames(2)
	_check("RONDA 2 DE 3  //  0 - 1" in hud.get_node("GunGame").text, "el HUD dice ronda 2 y 0 - 1")
	var player: Node = get_first_node_in_group("player")
	mode._end(player)
	var won := await _wait(func() -> bool: return mode.phase == ENDED and mode.get_round_wins(network.my_id()) == 1, 10.0)
	await _frames(2)
	_check(won and hud.get_node("MatchEnd")._winner_label.text == "¡Ganaste la ronda!", "gana la ronda 2")

	var third := await _wait(func() -> bool: return mode.phase == PLAYING and mode.round_number == 3, 15.0)
	_check(third, "empieza la ronda 3")
	var over := await _wait(func() -> bool: return mode.phase == ENDED and mode.match_over, 20.0)
	await _frames(2)
	_check(over and mode.get_round_wins(1) == 2, "el host gana 2 a 1 (%s %s %s %d)" % [over, mode.round_wins, mode.match_over, mode.phase])
	_check(hud.get_node("MatchEnd")._winner_label.text == "Ganó el duelo: Host", "la ventana dice Ganó el duelo: Host")
	var again := await _wait(func() -> bool: return mode.phase == PLAYING and mode.round_number == 1, 15.0)
	_check(again and mode.round_wins.is_empty(), "empieza otro duelo desde 0 a 0")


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
	_lines.append(("OK " if condition else "FALLO ") + label)
