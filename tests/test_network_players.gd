extends SceneTree
## Prueba de jugadores en red: este proceso abre un servidor y lanza otro
## proceso de Godot (tests/net_client_helper.gd) que se une como cliente.
## Se comprueba que cada uno ve al otro, con su nombre, posición y animación,
## que el chat llega en los dos sentidos, que la lista (Tab) muestra el ping y
## que el host valida los disparos: daño, muerte, registro de bajas y reaparición.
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

	_test_geometry()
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
		await _test_combat(net, remote)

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


func _test_geometry() -> void:
	var script: Script = load("res://scripts/game/net_players.gd")
	var feet := Vector3(0, 0, -5)
	var t: float = script.ray_cylinder(Vector3(0, 1.0, 0), Vector3.FORWARD, feet, 0.34, 1.37)
	_check(absf(t - 4.66) < 0.01, "el rayo da en el cilindro a la distancia justa (%.2f)" % t)
	_check(script.ray_cylinder(Vector3(0, 1.6, 0), Vector3.FORWARD, feet, 0.34, 1.37) < 0.0, "un rayo por encima de la cabeza no da")
	_check(script.ray_cylinder(Vector3(1.0, 1.0, 0), Vector3.FORWARD, feet, 0.34, 1.37) < 0.0, "un rayo al costado no da")
	_check(script.ray_cylinder(Vector3(0, 5, -5), Vector3.DOWN, feet, 0.34, 1.37) > 0.0, "un rayo desde arriba da en la cabeza")
	_check(script.zone_for(1.25, 1.37) == &"head" and script.zone_for(0.9, 1.37) == &"body" and script.zone_for(0.3, 1.37) == &"legs", "zonas por altura: cabeza, cuerpo y piernas")


## El host le dispara al cliente: primero un tiro al cuerpo, después a la cabeza
## hasta matarlo. El cliente se aplica el daño y lo confirma.
func _test_combat(net: Node, remote: Node) -> void:
	# Al agacharse, el cliente a veces se levanta un instante y vuelve a
	# agacharse: se espera a que siga de pie medio segundo seguido. Así el
	# historial del host (D-031) también lo tiene de pie y el tiro al pecho
	# no pasa por encima.
	var standing := false
	for attempt in 4:
		if not await _wait(func() -> bool: return not remote.is_crouching, 10.0):
			break
		await create_timer(0.5).timeout
		if not remote.is_crouching:
			standing = true
			break
	_check(standing, "el cliente se levanta para la prueba de combate")
	var player: Node3D = get_first_node_in_group("player")
	var target: Vector3 = remote.global_position
	player.global_position = target + Vector3(0, 0, 3)
	player.velocity = Vector3.ZERO
	# El historial del host se graba en cada cuadro de física: sin esperar
	# uno, el host todavía cree que el tirador está donde estaba antes.
	for i in 3:
		await physics_frame
	var hits := [0]
	var kills := [0]
	player.weapons.hit.connect(func(_t: Variant, _a: float, _i: Variant) -> void: hits[0] += 1)
	player.weapons.killed.connect(func(_t: Variant, _i: Variant) -> void: kills[0] += 1)
	var eye: Vector3 = player.global_position + Vector3(0, 1.2, 0)
	var chest: Vector3 = remote.global_position + Vector3(0, 0.9, 0)
	net.send_shot(&"usp", eye, PackedVector3Array([(chest - eye).normalized()]), false, false)
	var confirmed := await _wait(func() -> bool: return hits[0] >= 1, 5.0)
	_check(confirmed, "el cliente confirma el tiro al cuerpo")
	_check(not remote.is_dead, "un tiro de pistola al cuerpo no lo mata")
	var miss_dir := (chest + Vector3(2.0, 0, 0) - eye).normalized()
	net.send_shot(&"usp", eye, PackedVector3Array([miss_dir]), false, false)
	var far := player.global_position + Vector3(0, 1.2, 30)
	net.send_shot(&"usp", far, PackedVector3Array([(chest - far).normalized()]), false, false)
	await create_timer(1.0).timeout
	_check(hits[0] == 1, "un tiro desviado y uno desde lejos del tirador no cuentan")
	for i in 6:
		if kills[0] > 0:
			break
		var head: Vector3 = remote.global_position + Vector3(0, 1.3, 0)
		net.send_shot(&"akm", eye, PackedVector3Array([(head - eye).normalized()]), false, false)
		await create_timer(0.4).timeout
	var died := await _wait(func() -> bool: return kills[0] == 1, 5.0)
	_check(died, "el host recibe la baja")
	var shown_dead := await _wait(func() -> bool: return remote.is_dead and remote.health.is_dead(), 5.0)
	_check(shown_dead, "el host ve caer al cliente")
	var feed: Node = current_scene.get_node("HUD/KillFeed")
	_check(feed.get_child_count() > 0, "la baja sale en el registro de bajas")
	var back := await _wait(func() -> bool: return not remote.is_dead, 8.0)
	_check(back, "el cliente reaparece")
	var hurt := await _wait(func() -> bool: return player.health.health < 100.0, 12.0)
	_check(hurt, "el host recibe el tiro del cliente (%d de vida)" % player.health.health)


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
