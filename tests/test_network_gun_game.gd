extends SceneTree
## Prueba del Gun Game FFA en red: este proceso es el host y lanza un cliente
## (tests/net_gun_game_helper.gd). Se comprueba que el host reparte la partida
## (semilla y fase), que los niveles y bajas llegan a todos, que el cuchillo
## baja el nivel de la víctima, que gana quien el host confirma y que la
## partida se reinicia para todos.
##
## Uso: godot --headless --script tests/test_network_gun_game.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const MAP := "res://scenes/maps/test_map.tscn"
const PORT := 27995
const RESULT := "user://prueba_red_gungame_cliente.txt"
const PLAYING := 2
const ENDED := 3

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	var achievements: Node = root.get_node("Achievements")
	settings.save_path = "user://opciones_prueba.cfg"
	settings.reset_to_defaults()
	settings.player_name = "Host"
	achievements.save_path = "user://logros_prueba_host.cfg"
	achievements.reset_progress()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RESULT))

	_check(network.host(PORT) == "", "se abre el servidor")
	change_scene_to_file(MAP)
	await _frames(5)
	var net: Node = current_scene.get_node("NetPlayers")
	var mode: Node = current_scene.get_node("GunGame")
	mode.countdown_time = 0.5
	mode.end_screen_time = 2.0
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/net_gun_game_helper.gd", "--", str(PORT)]
	var pid := OS.create_process(OS.get_executable_path(), args)
	var joined := await _wait(func() -> bool: return net.remote_count() == 1, 25.0)
	_check(joined, "el cliente entra al mapa")
	if not joined:
		_finish(pid)
		return
	var remote: Node = net.get_remote(network.players.keys().filter(func(id: int) -> bool: return id != 1)[0])
	await create_timer(1.0).timeout

	mode.start()
	_check(mode.active, "el host empieza el Gun Game")
	var playing := await _wait(func() -> bool: return mode.phase == PLAYING, 5.0)
	_check(playing, "termina la cuenta atrás")
	var client_in := await _wait(func() -> bool: return mode.remote_stats.has(remote.peer_id), 10.0)
	_check(client_in, "el cliente se suma a la partida y manda su progreso")
	var first_seed: int = mode.round_seed

	# El host mata al cliente: sube al nivel 2.
	var player: Node3D = get_first_node_in_group("player")
	await _wait(func() -> bool: return not remote.is_dead and not remote.is_crouching, 10.0)
	player.global_position = remote.global_position + Vector3(0, 0, 3)
	player.velocity = Vector3.ZERO
	await _frames(3)
	var eye: Vector3 = player.global_position + Vector3(0, 1.2, 0)
	for i in 6:
		if mode.get_total_kills(player) > 0:
			break
		var head: Vector3 = remote.global_position + Vector3(0, 1.3, 0)
		net.send_shot(&"akm", eye, PackedVector3Array([(head - eye).normalized()]), false, false)
		await create_timer(0.4).timeout
	var leveled := await _wait(func() -> bool: return mode.get_level(player) == 1, 5.0)
	_check(leveled and mode.get_total_kills(player) == 1, "la baja al cliente sube al host al nivel 2")
	var rows: Array = current_scene.get_node("HUD/PlayerList").rows_data()
	_check(rows.size() == 2 and rows[0].name == "Host" and rows[0].level == 1 and rows[0].kills == 1, "la lista (Tab) muestra nivel y bajas, con el host primero")

	# El cliente salta a la última arma y viene a acuchillar al host.
	player.health.health = 10.0
	var knifed := await _wait(func() -> bool: return player.is_dead, 20.0)
	_check(knifed, "el cliente acuchilla al host")
	var lost_level := await _wait(func() -> bool: return mode.get_level(player) == 0, 3.0)
	_check(lost_level, "el cuchillo le baja un nivel al host")
	var ended := await _wait(func() -> bool: return mode.phase == ENDED, 5.0)
	_check(ended and mode.winner_name == "Cliente" and mode.winner == null, "gana el cliente y el host lo confirma (%s)" % mode.winner_name)
	var board: Array = mode.get_scoreboard()
	_check(board.size() == 2 and board[0].name == "Cliente", "la tabla de fin pone al cliente primero")
	_check(achievements.get_stat("wins") == 0 and achievements.get_stat("matches") == 1, "al host le cuenta la partida pero no la victoria")

	var restarted := await _wait(func() -> bool: return mode.phase != ENDED and mode.round_seed != first_seed, 8.0)
	_check(restarted, "el host reinicia la partida con otra semilla")

	var done := await _wait(func() -> bool: return FileAccess.file_exists(RESULT), 25.0)
	_check(done, "el cliente terminó su parte")
	if done:
		for line in FileAccess.get_file_as_string(RESULT).strip_edges().split("\n"):
			_check(line.begins_with("OK"), "cliente: " + line.substr(line.find(" ") + 1))
	mode.stop()
	achievements.reset_progress()
	_finish(pid)


func _finish(pid: int) -> void:
	if pid > 0 and OS.is_process_running(pid):
		OS.kill(pid)
	root.get_node("Network").leave(false)
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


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
