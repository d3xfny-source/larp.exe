extends SceneTree
## Prueba de jugadores en red: este proceso abre un servidor y lanza otro
## proceso de Godot (tests/net_client_helper.gd) que se une como cliente.
## Se comprueba que cada uno ve al otro, con su nombre, posición y animación,
## que el chat llega en los dos sentidos y que la lista (Tab) muestra el ping.
##
## Uso: godot --headless --script tests/test_network_players.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const MAP := "res://scenes/maps/test_map.tscn"
const PORT := 27998
const RESULT := "user://prueba_red_cliente.txt"
## Dónde se para el cliente (lo mismo en net_client_helper.gd).
const CLIENT_SPOT := Vector2(4.0, 10.0)

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	settings.save_path = "user://opciones_prueba.cfg"
	settings.reset_to_defaults()
	settings.player_name = "Host"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RESULT))

	_check(network.host(PORT) == "", "se abre el servidor")
	change_scene_to_file(MAP)
	await _frames(5)
	var net: Node = current_scene.get_node_or_null("NetPlayers")
	_check(net != null, "el mapa tiene NetPlayers")
	if net == null:
		_finish()
		return
	await _frames(2)
	_check(network.players.has(1) and network.players[1].ready, "el host queda listo en el mapa")

	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/net_client_helper.gd", "--", str(PORT)]
	var pid := OS.create_process(OS.get_executable_path(), args)
	_check(pid > 0, "se lanza el cliente")

	var remote: Node = null
	if await _wait(func() -> bool: return net.remote_count() == 1, 25.0):
		remote = net.get_remote(network.players.keys().filter(func(id: int) -> bool: return id != 1)[0])
	_check(remote != null, "el host ve aparecer al cliente")
	if remote != null:
		_check(remote.player_name == "Cliente", "el cliente se llama Cliente en el host")
		var arrived := await _wait(func() -> bool:
			var p: Vector3 = remote.global_position
			return Vector2(p.x, p.z).distance_to(CLIENT_SPOT) < 0.3, 10.0)
		_check(arrived, "el host ve al cliente donde está (%s)" % remote.global_position)
		var crouched := await _wait(func() -> bool: return remote.body.current_animation().begins_with("crouch"), 10.0)
		_check(crouched, "el host ve al cliente agachado")
		_check(not remote.body.get_node("Model").find_children("*", "MeshInstance3D", true, false).is_empty(), "el cliente tiene cuerpo visible")

		# Chat y lista de jugadores.
		var chat: Node = current_scene.get_node("HUD/ChatBox")
		_check("Cliente entró al servidor" in chat.get_lines(), "el chat avisa que entró el cliente")
		_check(network.send_chat("  hola cliente  "), "el host manda un mensaje")
		var got := await _wait(func() -> bool: return "Cliente: hola host" in chat.get_lines(), 10.0)
		_check(got, "al host le llega el mensaje del cliente (%s)" % ", ".join(chat.get_lines()))
		var client_id: int = remote.peer_id
		var pinged := await _wait(func() -> bool: return network.players.get(client_id, {}).has("ping"), 5.0)
		_check(pinged, "el host mide el ping del cliente (%d ms)" % network.ping_of(client_id))
		var rows: Array = current_scene.get_node("HUD/PlayerList").rows_data()
		_check(rows.size() == 2 and rows[0].host and rows[0].me and rows[1].name == "Cliente", "la lista muestra al host y al cliente")

	var done := await _wait(func() -> bool: return FileAccess.file_exists(RESULT), 25.0)
	_check(done, "el cliente terminó su parte")
	if done:
		for line in FileAccess.get_file_as_string(RESULT).strip_edges().split("\n"):
			_check(line.begins_with("OK"), "cliente: " + line.substr(line.find(" ") + 1))
	var gone := await _wait(func() -> bool: return net.remote_count() == 0 and network.players.size() == 1, 10.0)
	_check(gone, "al salir el cliente desaparece del mapa y de la lista")
	if OS.is_process_running(pid):
		OS.kill(pid)
	network.leave(false)
	_finish()


func _finish() -> void:
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


## Espera hasta que se cumpla la condición o pasen los segundos.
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
