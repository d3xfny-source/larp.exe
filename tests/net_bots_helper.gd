extends SceneTree
## Ayudante de tests/test_network_bots.gd: el cliente que juega contra un bot
## del host. Escribe el resultado en user://prueba_bots_cliente.txt. No se
## corre solo.

const MAP := "res://scenes/maps/test_map.tscn"
const RESULT := "user://prueba_bots_cliente.txt"
const PLAYING := 2

var _lines: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var port := int(args[0]) if args.size() > 0 else 27993
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	var achievements: Node = root.get_node("Achievements")
	settings.save_path = "user://opciones_prueba_bots_cliente.cfg"
	settings.reset_to_defaults()
	settings.player_name = "Cliente"
	achievements.save_path = "user://logros_prueba_bots_cliente.cfg"
	achievements.reset_progress()

	network.join("127.0.0.1:%d" % port)
	var connected := await _wait(func() -> bool: return network.is_online(), 10.0)
	_check(connected, "se conecta al host")
	if connected:
		change_scene_to_file(MAP)
		await _wait(func() -> bool: return current_scene != null and current_scene.has_node("NetPlayers"), 5.0)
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
	var net: Node = current_scene.get_node("NetPlayers")
	var mode: Node = current_scene.get_node("GunGame")
	mode.countdown_time = 0.5
	var ids: Array = network.bot_ids()
	_check(ids.size() == 1, "la lista tiene un bot (%d)" % ids.size())
	if ids.is_empty():
		return
	var bot_id: int = ids[0]
	var tag: String = str(network.player_name(bot_id))
	_check(tag.ends_with("[NOOB]") or tag.ends_with("[NORMAL]") or tag.ends_with("[PRO]"), "el nombre del bot dice su nivel (%s)" % tag)
	_check(get_nodes_in_group(&"bot").is_empty(), "en el cliente no hay bots de verdad, solo el que manda el host")
	var seen := await _wait(func() -> bool: return net.get_remote(bot_id) != null, 5.0)
	_check(seen, "el cliente ve al bot")
	if not seen:
		return
	var bot: Node3D = net.get_remote(bot_id)
	# Sonidos de los demás (D-046): pasos y disparos suenan donde está el bot.
	var sounds := {"step": 0, "shot": 0}
	node_added.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer3D:
			var path: String = (node as AudioStreamPlayer3D).stream.resource_path if (node as AudioStreamPlayer3D).stream != null else ""
			if "step_" in path:
				sounds.step += 1
			elif "fire" in path or "shot" in path:
				sounds.shot += 1)
	var start := bot.global_position
	var moved := await _wait(func() -> bool: return bot.global_position.distance_to(start) > 1.5, 10.0)
	_check(moved, "el bot se mueve en el cliente")
	var playing := await _wait(func() -> bool: return mode.active and mode.phase == PLAYING, 15.0)
	_check(playing, "empieza el Gun Game")

	# El cliente se pone frente al bot y espera que le dispare.
	var player: Node = get_first_node_in_group("player")
	var hurt := [0.0]
	var by_bot := [false]
	player.health.damaged.connect(func(amount: float, info: DamageInfo) -> void:
		hurt[0] += amount
		by_bot[0] = by_bot[0] or (info.attacker == bot))
	var damaged := await _stay_near(player, bot, func() -> bool: return hurt[0] > 0.0, 20.0)
	_check(damaged and by_bot[0], "el bot le hace daño al cliente (%.0f, del bot: %s)" % [hurt[0], by_bot[0]])

	# Ahora el cliente le dispara al bot hasta matarlo.
	var kills := [0]
	player.weapons.killed.connect(func(target: Health, _info: DamageInfo) -> void:
		if target.get_parent() == bot:
			kills[0] += 1)
	var end := Time.get_ticks_msec() + 25000
	while kills[0] == 0 and Time.get_ticks_msec() < end:
		await physics_frame
		if player.is_dead or bot.is_dead:
			continue
		player.health.revive()
		_place(player, bot, 4.0)
		var dir: Vector3 = bot.global_position + Vector3(0, 1.0, 0) - player.get_camera().global_position
		player.set_look(atan2(-dir.x, -dir.z), atan2(dir.y, Vector2(dir.x, dir.z).length()))
		player._update_head(0.0)
		player.weapons._cooldown = 0.0
		player.weapons._draw_timer = 0.0
		player.weapons.ammo[player.weapons.current.id].mag = 30
		player.weapons.try_fire()
	_check(kills[0] >= 1, "el cliente mata al bot (lo confirma el host)")
	_check(sounds.step > 0, "se oyen los pasos del bot (%d)" % sounds.step)
	_check(sounds.shot > 0, "se oyen los disparos del bot (%d)" % sounds.shot)
	var stats := await _wait(func() -> bool: return mode.remote_stats.has(bot_id) and mode.remote_stats[bot_id].deaths >= 1, 5.0)
	_check(stats, "el cliente recibe el progreso del bot (%s)" % [mode.remote_stats.get(bot_id)])
	var rows: Array = mode.get_scoreboard()
	_check(rows.any(func(row: Dictionary) -> bool: return row.id == bot_id and not row.me), "el bot sale en la tabla del cliente")
	_check(network.human_count() == 2 and network.players.size() == 3, "los bots no cuentan como personas")


## Se queda a unos metros del bot hasta que pase algo.
func _stay_near(player: Node, bot: Node3D, condition: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		if not player.is_dead:
			player.end_spawn_protection()
			_place(player, bot, 6.0)
		await physics_frame
	return condition.call()


func _place(player: Node, bot: Node3D, distance: float) -> void:
	var yaw: float = bot.get_node("Body").rotation.y
	player.global_position = bot.global_position + Basis(Vector3.UP, yaw) * Vector3(0, 0, -distance)
	player.velocity = Vector3.ZERO


func _wait(condition: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await process_frame
	return condition.call()


func _check(condition: bool, label: String) -> void:
	_lines.append(("OK " if condition else "FALLO ") + label)
