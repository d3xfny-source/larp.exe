extends SceneTree
## Prueba del puente de trucos (D-044): opciones y límites, los trucos de
## movimiento y armas, wallhack, aimbot, triggerbot, modo dios, las órdenes
## de una sola vez, los logros bloqueados y la conversación por TCP con el
## programa externo (carpeta `trucos/`).
##
## Uso: godot --headless --script tests/test_cheats.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const BOT_MANAGER := "res://scripts/game/bot_manager.gd"
const TEST_PORT := 27971

var _failures := 0
var _bridge: Node
var _player: CharacterBody3D  # Player (sin tipo de clase: el script usa autoloads)
var _bot: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("Settings").save_path = "user://test_cheats_opciones.cfg"
	root.get_node("Achievements").save_path = "user://test_cheats_logros.cfg"
	_bridge = root.get_node("CheatBridge")
	_check(not _bridge.enabled, "sin --trucos el puente está apagado")
	_check(not _bridge.cheating(), "apagado no hay trucos")
	_check(_bridge.speed_factor(null) == 1.0 and not _bridge.infinite_ammo(null), "apagado no cambia nada")
	await _test_protocol_files()
	_check(_bridge.start(TEST_PORT), "el puente abre el puerto de prueba")
	await _load_map()
	_test_settings()
	await _test_movement_and_weapons()
	await _test_wallhack()
	await _test_aimbot()
	await _test_triggerbot_and_god()
	_test_actions()
	await _test_tcp()
	_bridge.stop()
	_check(not _bridge.enabled and not _bridge.cheating(), "al parar, el puente vuelve a estar apagado")
	print("")
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _load_map() -> void:
	load(BOT_MANAGER).practice_override = 1
	change_scene_to_file("res://scenes/maps/gg_azotea.tscn")
	for i in 4:
		await process_frame
	await _frames(30)
	_player = get_first_node_in_group(&"player")
	var bots := get_nodes_in_group(&"bot")
	_check(_player != null and bots.size() == 1, "hay un jugador y un bot")
	_bot = bots[0]
	# El bot se queda quieto para poder apuntarle.
	_bot.set_physics_process(false)
	_player.start_spawn_protection()


## Pone al bot y al jugador en el mismo lugar libre, `distance` metros separados.
func _arrange(distance: float) -> void:
	_player.set_noclip(false)
	var spawn: Vector3 = _player.global_position
	_player.velocity = Vector3.ZERO
	_bot.global_position = spawn + Vector3(0.0, 0.0, 0.0)
	_bot.velocity = Vector3.ZERO
	# Se prueba a campo abierto: el bot flota en el aire y el jugador mira de frente.
	_player.global_position = spawn + Vector3(0.0, 30.0, 0.0)
	_bot.global_position = _player.global_position + Vector3(distance, -1.0, 0.0)
	_player.velocity = Vector3.ZERO
	_player.set_noclip(true)
	_player.reset_physics_interpolation()
	_bot.reset_physics_interpolation()
	_look_at_yaw(0.0)


func _look_at_yaw(yaw: float) -> void:
	_player.set_look(yaw, 0.0)
	_player._punch = Vector2.ZERO
	_player._update_head(0.0)


func _angle_to_bot() -> float:
	var camera: Camera3D = _player.get_camera()
	var point: Vector3 = _bridge.aim_point(_bot, true)
	return rad_to_deg((-camera.global_basis.z).angle_to((point - camera.global_position).normalized()))


func _test_protocol_files() -> void:
	var source := FileAccess.get_file_as_string("res://trucos/main.gd")
	_check(source.contains('"%s"' % _bridge.HELLO), "el programa externo usa el mismo saludo")
	_check(source.contains("= %d" % _bridge.PORT), "el programa externo usa el mismo puerto")
	for key: String in _bridge.DEFAULTS:
		_check(source.contains('"%s"' % key), "el programa externo conoce la opción %s" % key)


func _test_settings() -> void:
	var changed: Array = _bridge.apply_settings({"speed": 99, "nada": true, "wallhack": "si", "god": true})
	_check(changed.has("speed") and _bridge.settings.speed == 6.0, "la velocidad se ajusta al máximo (6)")
	_check(not _bridge.settings.has("nada"), "una opción inventada se ignora")
	_check(not bool(_bridge.settings.wallhack), "un valor del tipo equivocado se ignora")
	_check(bool(_bridge.settings.god), "se puede activar el modo dios")
	_check(_bridge.cheating(), "con trucos puestos cheating() es verdadero")
	root.get_node("Achievements").add_stat("kills_test_cheat")
	_check(root.get_node("Achievements").get_stat("kills_test_cheat") == 0, "con trucos los logros no cuentan")
	_bridge.apply_settings(_bridge.DEFAULTS)
	_check(not _bridge.cheating(), "volver a los valores en reposo apaga los trucos")
	_bridge.apply_settings({"aim_fov": 10, "aim_always": true, "aim_head": false})
	_check(not _bridge.cheating(), "afinar el aimbot no cuenta como truco")
	_bridge.apply_settings(_bridge.DEFAULTS)
	root.get_node("Achievements").add_stat("kills_test_cheat")
	_check(root.get_node("Achievements").get_stat("kills_test_cheat") == 1, "sin trucos los logros cuentan")


func _test_movement_and_weapons() -> void:
	_player.set_noclip(false)
	var normal: float = _player._max_speed()
	_bridge.apply_settings({"speed": 2.0})
	_check(is_equal_approx(_player._max_speed(), normal * 2.0), "speed 2 duplica la velocidad")
	_check(_bridge.speed_factor(_bot) == 1.0, "el bot no recibe el truco de velocidad")
	_bridge.apply_settings({"speed": 1.0, "jump": 2.0, "gravity": 0.5})
	_check(is_equal_approx(_bridge.jump_factor(_player), 2.0) and is_equal_approx(_bridge.gravity_factor(_player), 0.5),
			"salto y gravedad cambian para el jugador")
	_check(_bridge.jump_factor(_bot) == 1.0, "y no para un bot")
	_bridge.apply_settings({"jump": 1.0, "gravity": 1.0})
	_player.melee_equipped = false
	_check(not _player.can_bunnyhop(), "sin truco el bunny hop pide cuchillo")
	_bridge.apply_settings({"bhop": true})
	_check(_player.can_bunnyhop(), "el truco bhop deja saltar sin cuchillo")
	_bridge.apply_settings({"bhop": false})

	var weapons: Node = _player.weapons
	weapons.equip(0)
	await _frames(60)
	_player.start_spawn_protection()
	var mag: int = weapons.get_mag()
	_check(weapons.try_fire(), "dispara sin trucos")
	_check(weapons.get_mag() == mag - 1, "sin trucos gasta una bala")
	_bridge.apply_settings({"no_reload": true})
	await _frames(40)
	mag = weapons.get_mag()
	weapons.try_fire()
	_check(weapons.get_mag() == mag, "no_reload no gasta balas")
	_bridge.apply_settings({"no_reload": false, "no_recoil": true})
	_check(weapons.get_current_spread() == 0.0, "no_recoil quita la dispersión")
	_player._punch = Vector2.ZERO
	await _frames(40)
	weapons.try_fire()
	_check(_player._punch.length() < 0.001, "no_recoil quita el retroceso")
	_bridge.apply_settings({"no_recoil": false, "rapid_fire": true})
	_check(_bridge.fire_interval(_player, 0.5) < 0.2 and _bridge.fire_interval(_bot, 0.5) == 0.5,
			"rapid_fire acorta el tiempo entre disparos solo para el jugador")
	_bridge.apply_settings(_bridge.DEFAULTS)


func _test_wallhack() -> void:
	_arrange(10.0)
	var mesh: MeshInstance3D = _bot.avatar.find_children("*", "MeshInstance3D", true, false)[0]
	_check(mesh.material_overlay == null, "el enemigo no tiene contorno al empezar")
	_bridge.apply_settings({"wallhack": true})
	await process_frame
	await process_frame
	await _wait(0.4)
	_check(_bridge.marked_count() == 1, "el wallhack marca al enemigo")
	_check(mesh.material_overlay != null and mesh.material_overlay.no_depth_test, "el contorno se ve a través de las paredes")
	_bridge.apply_settings({"wallhack": false})
	_check(_bridge.marked_count() == 0 and mesh.material_overlay == null, "apagarlo deja todo como estaba")


func _test_aimbot() -> void:
	_arrange(12.0)
	_look_at_yaw(PI * 0.5 + 0.5)
	_check(_angle_to_bot() > 30.0, "antes del aimbot el enemigo está fuera de la mira")
	_bridge.apply_settings({"aimbot": true, "aim_fov": 360.0})
	_bridge._aimbot(0.016)
	_player._update_head(0.0)
	_check(_angle_to_bot() > 30.0, "el aimbot espera a que dispares (o aim_always)")
	_bridge.apply_settings({"aim_always": true})
	_bridge._aimbot(0.016)
	_player._update_head(0.0)
	_check(_angle_to_bot() < 0.5, "con aim_always la mira salta al enemigo (a %.2f°)" % _angle_to_bot())
	_bridge.apply_settings({"aim_fov": 20.0})
	_look_at_yaw(PI * 0.5 + 1.0)
	_bridge._aimbot(0.016)
	_player._update_head(0.0)
	_check(_angle_to_bot() > 30.0, "fuera del campo del aimbot no se mueve la mira")
	_bridge.apply_settings({"aim_fov": 360.0, "aim_smooth": 0.9})
	_look_at_yaw(PI * 0.5 + 0.5)
	var before := _angle_to_bot()
	_bridge._aimbot(0.016)
	_player._update_head(0.0)
	var after := _angle_to_bot()
	_check(after < before and after > 0.5, "con suavizado la mira avanza de a poco (%.1f° a %.1f°)" % [before, after])
	_bridge.apply_settings(_bridge.DEFAULTS)


func _test_triggerbot_and_god() -> void:
	_arrange(8.0)
	var weapons: Node = _player.weapons
	_player.start_spawn_protection()
	await _frames(60)
	var mag: int = weapons.get_mag()
	_bridge.apply_settings({"triggerbot": true})
	_look_at_yaw(0.0)
	_bridge._triggerbot()
	_check(weapons.get_mag() == mag, "el triggerbot no dispara si la mira no está sobre el enemigo")
	var point: Vector3 = _bridge.aim_point(_bot, false)
	var angles: Vector2 = _bridge.look_angles(_player.get_camera().global_position, point)
	_player.set_look(angles.x, angles.y)
	_player._update_head(0.0)
	await _frames(2)
	_bridge._triggerbot()
	_check(weapons.get_mag() == mag - 1, "el triggerbot dispara con la mira sobre el enemigo")
	_bridge.apply_settings(_bridge.DEFAULTS)

	_player.end_spawn_protection()
	_bridge.apply_settings({"god": true})
	await process_frame
	await process_frame
	_check(_player.health.invulnerable, "el modo dios vuelve invulnerable al jugador")
	_bridge.apply_settings({"god": false})
	_check(not _player.health.invulnerable, "apagarlo quita la invulnerabilidad")


func _test_actions() -> void:
	_arrange(40.0)
	_check(_bridge.run_action("teleport"), "teleport funciona con un enemigo vivo")
	_check(_player.global_position.distance_to(_bot.global_position) < 1.6, "el teletransporte deja al jugador junto al enemigo")
	_player.health.health = 20.0
	_check(_bridge.run_action("heal") and _player.health.health == _player.health.max_health, "heal cura al jugador")
	var weapons: Node = _player.weapons
	weapons.ammo[weapons.current.id].mag = 1
	_check(_bridge.run_action("refill") and weapons.get_mag() == weapons.current.magazine, "refill llena el cargador")
	var noclip: bool = _player.noclip
	_check(_bridge.run_action("noclip") and _player.noclip != noclip, "noclip cambia el modo")
	_check(not _bridge.run_action("no_existe"), "una acción desconocida falla")
	_bot.health.health = 0.0
	_bot.is_dead = true
	_check(not _bridge.run_action("teleport"), "sin enemigos vivos el teletransporte falla")
	_bot.is_dead = false
	_bot.health.health = 100.0
	var reply: Dictionary = _bridge.handle_command({"set": {"speed": 3.0}, "do": "refill"})
	_check(reply.ok and reply.state.settings.speed == 3.0 and reply.state.in_game, "handle_command junta cambios, acción y estado")
	_bridge.apply_settings(_bridge.DEFAULTS)


func _test_tcp() -> void:
	var client := StreamPeerTCP.new()
	_check(client.connect_to_host("127.0.0.1", TEST_PORT) == OK, "el programa externo se conecta a localhost")
	await _wait_status(client)
	client.put_data((_bridge.HELLO + "\n").to_utf8_buffer())
	var hello := await _read_line(client)
	_check(hello == _bridge.HELLO, "el juego devuelve el saludo")
	var first := JSON.parse_string(await _read_line(client)) as Dictionary
	_check(first != null and first.get("event") == "state" and first.state.in_game, "manda el estado al conectarse")
	client.put_data(('{"set":{"speed":2.5,"wallhack":false}}\n').to_utf8_buffer())
	var reply := JSON.parse_string(await _read_line(client)) as Dictionary
	_check(reply != null and reply.ok and is_equal_approx(reply.state.settings.speed, 2.5), "una orden cambia la opción y responde")
	_check(is_equal_approx(_bridge.settings.speed, 2.5), "el cambio llegó al juego")
	client.put_data("esto no es json\n".to_utf8_buffer())
	client.put_data('{"set":{"god":true}}\n'.to_utf8_buffer())
	reply = JSON.parse_string(await _read_line(client)) as Dictionary
	_check(reply != null and reply.state.settings.god == true, "una línea mala no tumba la conexión")
	_bridge.apply_settings(_bridge.DEFAULTS)
	client.disconnect_from_host()

	# Sin el saludo correcto (por ejemplo un navegador) se corta.
	var stranger := StreamPeerTCP.new()
	stranger.connect_to_host("127.0.0.1", TEST_PORT)
	await _wait_status(stranger)
	stranger.put_data("GET / HTTP/1.1\r\n\r\n".to_utf8_buffer())
	await _wait(0.5)
	stranger.poll()
	_check(stranger.get_status() != StreamPeerTCP.STATUS_CONNECTED or stranger.get_available_bytes() == 0, "quien no saluda bien no recibe nada")
	stranger.put_data('{"set":{"speed":6}}\n'.to_utf8_buffer())
	await _wait(0.3)
	_check(_bridge.settings.speed != 6.0, "y no puede cambiar opciones")


func _wait_status(client: StreamPeerTCP) -> void:
	for i in 100:
		client.poll()
		if client.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			return
		await process_frame


func _read_line(client: StreamPeerTCP) -> String:
	var text := ""
	for i in 300:
		client.poll()
		var available := client.get_available_bytes()
		if available > 0:
			text += client.get_utf8_string(available)
		if text.contains("\n"):
			return text.substr(0, text.find("\n"))
		await process_frame
	return text


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
