extends SceneTree
## Prueba de robustez de la red (D-034): este proceso abre un servidor y lanza
## clientes (tests/net_robustness_helper.gd) que se unen con otra versión, se
## van a mitad de partida, se cuelgan o esperan a que el host cierre.
##
## Uso: godot --headless --script tests/test_network_robustness.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const MAP := "res://scenes/maps/test_map.tscn"
const PORT := 27997

var _failures := 0
var _network: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings: Node = root.get_node("Settings")
	_network = root.get_node("Network")
	settings.save_path = "user://opciones_prueba.cfg"
	settings.reset_to_defaults()
	settings.player_name = "Host"
	for mode in ["old", "leave", "crash", "stay"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://prueba_robustez_%s.txt" % mode))

	_check(_network.host(PORT) == "", "se abre el servidor")
	change_scene_to_file(MAP)
	await _frames(5)
	var net: Node = current_scene.get_node("NetPlayers")
	var mode: Node = current_scene.get_node("GunGame")
	var chat: Node = current_scene.get_node("HUD/ChatBox")
	# Solo, el host no puede empezar el FFA (D-037).
	mode.start()
	_check(not mode.active, "solo no se puede empezar el FFA")
	_check(Array(chat.get_lines()).any(func(line: String) -> bool: return "al menos 2 jugadores" in line), "el chat dice que faltan jugadores")

	# 1. Otra versión: el host lo rechaza y no entra a la lista.
	var old_pid := _launch("old")
	var old_seen := [false]
	_network.roster_changed.connect(func() -> void: old_seen[0] = old_seen[0] or _network.players.size() > 1)
	await _read_client("old", await _wait_file("old", 20.0))
	_check(not old_seen[0] and _network.players.size() == 1, "el cliente de otra versión nunca entra a la lista")
	_check(await _wait(func() -> bool: return _network.multiplayer.get_peers().is_empty(), 5.0), "el host corta al cliente rechazado")
	OS.kill(old_pid)

	# 2. Entra, empieza la partida y se va a la mitad.
	_launch("leave")
	var joined := await _wait(func() -> bool: return net.remote_count() == 1, 25.0)
	_check(joined, "entra un cliente")
	if joined:
		mode.start()
		_check(mode.active, "con dos jugadores el host empieza la partida")
		var id: int = _network.players.keys().filter(func(i: int) -> bool: return i != 1)[0]
		_check(await _wait(func() -> bool: return mode.remote_stats.has(id), 10.0), "el cliente aparece en la partida")
		var gone := await _wait(func() -> bool: return net.remote_count() == 0 and _network.players.size() == 1, 15.0)
		_check(gone, "al irse desaparece del mapa y de la lista")
		_check(not mode.remote_stats.has(id) and mode.get_scoreboard().size() == 1, "y del marcador del Gun Game")
		_check("Cliente salió del servidor" in chat.get_lines(), "el chat avisa que salió")
		_check(mode.active, "la partida sigue")
	await _read_client("leave", await _wait_file("leave", 15.0))

	# 3. Un cliente se cuelga (se mata el proceso): el host lo saca solo.
	var crash_pid := _launch("crash")
	var crash_in := await _wait(func() -> bool: return net.remote_count() == 1, 25.0)
	_check(crash_in, "entra un cliente que se va a colgar")
	await _wait_file("crash", 15.0)
	OS.kill(crash_pid)
	var started := Time.get_ticks_msec()
	var dropped := await _wait(func() -> bool: return net.remote_count() == 0 and _network.players.size() == 1, 20.0)
	var seconds := (Time.get_ticks_msec() - started) / 1000.0
	_check(dropped and seconds <= _network.PEER_TIMEOUT_MS / 1000.0 + 8.0, "el host saca al cliente colgado en %.1f s" % seconds)

	# 4. El host cierra: el cliente vuelve al menú con el motivo.
	_launch("stay")
	var stay_in := await _wait(func() -> bool: return net.remote_count() == 1, 25.0)
	_check(stay_in, "entra un cliente que se queda")
	await create_timer(1.0).timeout
	_network.leave(false)
	await _read_client("stay", await _wait_file("stay", 20.0))
	_check(_network.disconnect_reason == "", "el host no se muestra un aviso a sí mismo")

	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _launch(mode: String) -> int:
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/net_robustness_helper.gd", "--", str(PORT), mode]
	var pid := OS.create_process(OS.get_executable_path(), args)
	_check(pid > 0, "se lanza el cliente (%s)" % mode)
	return pid


func _wait_file(mode: String, seconds: float) -> bool:
	var path := "user://prueba_robustez_%s.txt" % mode
	return await _wait(func() -> bool: return FileAccess.file_exists(path), seconds)


func _read_client(mode: String, done: bool) -> void:
	_check(done, "el cliente (%s) terminó su parte" % mode)
	if not done:
		return
	await create_timer(0.2).timeout
	for line in FileAccess.get_file_as_string("user://prueba_robustez_%s.txt" % mode).strip_edges().split("\n"):
		_check(line.begins_with("OK"), "cliente %s: %s" % [mode, line.substr(line.find(" ") + 1).strip_edges()])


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
