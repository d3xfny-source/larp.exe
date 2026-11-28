extends SceneTree
## Prueba de los bots en red (D-043). Este proceso es el host, que rellena
## hasta 3 jugadores con bots, y lanza a un cliente (tests/net_bots_helper.gd).
## Se comprueba que el bot le deja el sitio al que entra, que el cliente ve al
## bot moverse, que el bot le hace daño al cliente, que el cliente puede matar
## al bot (lo decide el host) y que el bot vuelve cuando el cliente se va.
##
## Uso: godot --headless --script tests/test_network_bots.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const MAP := "res://scenes/maps/test_map.tscn"
const PORT := 27993
const RESULT := "user://prueba_bots_cliente.txt"
const PLAYING := 2

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _match()
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _match() -> void:
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	var achievements: Node = root.get_node("Achievements")
	settings.save_path = "user://opciones_prueba_bots.cfg"
	settings.reset_to_defaults()
	settings.player_name = "Host"
	achievements.save_path = "user://logros_prueba_bots_host.cfg"
	achievements.reset_progress()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RESULT))

	_check(network.host(PORT, &"ffa", "", 3, 0) == "", "se abre un servidor que rellena hasta 3 con bots fáciles")
	change_scene_to_file(MAP)
	var spawned := await _wait(func() -> bool: return get_nodes_in_group(&"bot").size() == 2, 5.0)
	_check(spawned, "con el host solo hay 2 bots (%d)" % get_nodes_in_group(&"bot").size())
	var net: Node = current_scene.get_node("NetPlayers")
	var mode: Node = current_scene.get_node("GunGame")
	mode.countdown_time = 0.5
	var host_player: Node = get_first_node_in_group("player")
	# El host se aparta para que los bots se ocupen del cliente.
	host_player.set_noclip(true)
	host_player.global_position = Vector3(0, 300, 0)

	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/net_bots_helper.gd", "--", str(PORT)]
	var pid := OS.create_process(OS.get_executable_path(), args)
	var joined := await _wait(func() -> bool: return net.remote_count() == 1, 25.0)
	_check(joined, "entra el cliente")
	if not joined:
		_finish(pid)
		return
	await _frames(3)
	_check(get_nodes_in_group(&"bot").size() == 1 and network.bot_ids().size() == 1, "sale un bot para dejarle el sitio")
	_check(network.players.size() == 3, "quedan 3 jugadores: host, cliente y un bot")
	var bot: Node = get_nodes_in_group(&"bot")[0]
	var bot_deaths := [0]
	var killed_by_client := [false]
	bot.health.died.connect(func(info: DamageInfo) -> void:
		bot_deaths[0] += 1
		killed_by_client[0] = killed_by_client[0] or (info.attacker != null and info.attacker.is_in_group(&"remote_player")))
	await create_timer(1.0).timeout
	mode.start()
	_check(await _wait(func() -> bool: return mode.phase == PLAYING, 5.0), "empieza el Gun Game con el bot")
	_check(mode.is_playing(bot), "el bot juega")

	var done := await _wait(func() -> bool: return FileAccess.file_exists(RESULT), 60.0)
	_check(done, "el cliente terminó su parte")
	if done:
		await create_timer(0.2).timeout
		for line in FileAccess.get_file_as_string(RESULT).strip_edges().split("\n"):
			_check(line.begins_with("OK"), "cliente: %s" % line.substr(line.find(" ") + 1).strip_edges())
	_check(bot_deaths[0] >= 1 and killed_by_client[0], "el host le aplicó al bot el disparo del cliente")
	var rows: Array = mode.get_scoreboard()
	var bot_row: Array = rows.filter(func(row: Dictionary) -> bool: return row.id == bot.net_id)
	_check(bot_row.size() == 1 and not bot_row[0].me and bot_row[0].deaths >= 1, "la tabla del host tiene al bot con sus muertes")
	var back := await _wait(func() -> bool: return get_nodes_in_group(&"bot").size() == 2, 15.0)
	_check(back, "al irse el cliente vuelve el segundo bot")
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
