extends SceneTree
## Ayudante de tests/test_network_gun_game.gd: cliente "Cliente" que recibe la
## partida del host, muere una vez, salta a la última arma, acuchilla al host
## para ganar y espera el reinicio. Escribe el resultado en
## user://prueba_red_gungame_cliente.txt. No se corre solo.

const MAP := "res://scenes/maps/test_map.tscn"
const RESULT := "user://prueba_red_gungame_cliente.txt"
const PLAYING := 2
const ENDED := 3

var _lines: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var port := int(args[0]) if args.size() > 0 else 27995
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	var achievements: Node = root.get_node("Achievements")
	settings.save_path = "user://opciones_prueba_cliente.cfg"
	settings.reset_to_defaults()
	settings.player_name = "Cliente"
	achievements.save_path = "user://logros_prueba_cliente.cfg"
	achievements.reset_progress()

	network.join("127.0.0.1:%d" % port)
	var connected := await _wait(func() -> bool: return network.is_online(), 10.0)
	_check(connected, "se conecta al host")
	if connected:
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
	var mode: Node = current_scene.get_node("GunGame")
	var net: Node = current_scene.get_node("NetPlayers")
	var achievements: Node = root.get_node("Achievements")
	var started := await _wait(func() -> bool: return mode.active and mode.phase == PLAYING, 20.0)
	_check(started, "recibe la partida del host")
	var player: Node3D = get_first_node_in_group("player")
	var died := await _wait(func() -> bool: return player.is_dead, 20.0)
	_check(died, "el host lo mata")
	var host_stats := await _wait(func() -> bool: return mode.remote_stats.get(1, {}).get("level", 0) == 1, 5.0)
	_check(host_stats, "ve al host en el nivel 2")
	var alive := await _wait(func() -> bool: return not player.is_dead, 8.0)
	_check(alive, "reaparece")
	var first_seed: int = mode.round_seed

	# Salta a la última arma (el cuchillo) y acuchilla al host desde cerca.
	var last: int = mode.round_ladder.level_count() - 1
	mode._set_level(player, last)
	_check(mode.round_ladder.weapon_at(last).id == &"knife", "la última arma es el cuchillo")
	var host_body: Node3D = net.get_remote(1)
	await create_timer(0.5).timeout
	player.global_position = host_body.global_position + Vector3(0, 0, -1.2)
	player.velocity = Vector3.ZERO
	await create_timer(1.0).timeout
	var eye: Vector3 = player.global_position + Vector3(0, 1.2, 0)
	var chest: Vector3 = host_body.global_position + Vector3(0, 0.9, 0)
	net.send_shot(&"knife", eye, PackedVector3Array([(chest - eye).normalized()]), true, true)
	var won := await _wait(func() -> bool: return mode.phase == ENDED, 10.0)
	_check(won and mode.winner == player and mode.winner_name == "Cliente", "gana la partida")
	_check(achievements.get_stat("wins") == 1, "le cuenta la victoria (hay rival humano)")
	var restarted := await _wait(func() -> bool: return mode.phase != ENDED and mode.round_seed != first_seed, 8.0)
	_check(restarted and mode.get_level(player) == 0, "el host reinicia y vuelve al nivel 1")


func _wait(condition: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await process_frame
	return condition.call()


func _check(condition: bool, label: String) -> void:
	_lines.append(("OK " if condition else "FALLO ") + label)
