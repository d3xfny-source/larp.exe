extends SceneTree
## Prueba automática del HUD de juego: mira, marcador de impacto, registro de
## bajas, aviso de nivel y ayuda.
##
## Uso: godot --headless --script tests/test_hud.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

var _failures := 0
var _player: CharacterBody3D  # Player (sin tipo de clase: el script usa autoloads)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/maps/test_map.tscn")
	await _frames(10)
	_player = get_first_node_in_group("player")
	var hud: Node = current_scene.find_child("HUD", true, false)
	var crosshair: Node = hud.find_child("Crosshair", true, false)
	var feed: Node = hud.find_child("KillFeed", true, false)
	_check(crosshair != null and feed != null, "el HUD tiene mira y registro de bajas")
	await _frames(30)
	_check(not hud._help_label.visible and hud._help_hint.visible, "la ayuda empieza oculta con el aviso F1")

	# Matar un blanco: marcador de impacto y entrada en el registro.
	var target: Node3D = current_scene.find_child("PracticeTarget2", true, false)
	_teleport(target.global_position + Vector3(0, 0.05, 5))
	_player.weapons.equip(4)
	await _frames(int(_player.weapons.current.draw_time * 66) + 20)
	var idle_spread: float = _player.weapons.get_current_spread()
	for i in 5:
		_aim_at(target.global_position + Vector3(0, 0.84, 0))
		_player.weapons.try_fire()
		await _frames(7)
	await process_frame
	var spray_spread: float = _player.weapons.get_current_spread()
	_check(spray_spread > idle_spread + 0.3, "disparar seguido abre la dispersión (%.2f° → %.2f°)" % [idle_spread, spray_spread])
	var gap_before: float = crosshair.gap
	for i in 10:
		crosshair.set_spread(8.0, 74.0)
	_check(crosshair.gap > gap_before, "la mira se abre con la dispersión")
	_check(crosshair._hit_timer > 0.0 or crosshair._hit_kill, "los impactos marcan la mira")
	var target_health: Health = target.get_node("Health")
	_check(target_health.is_dead(), "el blanco muere")
	await process_frame
	var texts: Array = feed.get_children().map(func(c: Node) -> String: return (c.get_child(0) as Label).text)
	_check(texts.size() == 1 and "Tú" in texts[0] and "AKM" in texts[0] and "Blanco" in texts[0], "el registro dice quién mató a quién y con qué %s" % [texts])

	# Muerte propia en el registro.
	_player.health.kill(DamageInfo.make(100.0, DamageInfo.CAUSE_VOID))
	await process_frame
	await process_frame
	texts = feed.get_children().map(func(c: Node) -> String: return (c.get_child(0) as Label).text)
	_check(texts.size() == 2 and "Tú" in texts[1] and "VACÍO" in texts[1], "las muertes por el mapa también salen %s" % [texts])
	await _frames(int(_player.respawn_delay * 66) + 5)

	# Aviso de nivel en el Gun Game.
	var mode: Node = get_first_node_in_group(&"game_mode")
	mode.start()
	mode._set_level(_player, 3)
	await process_frame
	await process_frame
	_check("NIVEL 4" in hud._level_label.text and hud._level_label.modulate.a > 0.5, "al subir de nivel se anuncia el arma nueva (%s)" % hud._level_label.text)
	mode.stop()

	print("")
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _aim_at(point: Vector3) -> void:
	_player._update_head(0.0)
	var eye: Vector3 = _player.get_camera().global_position
	var dir := (point - eye).normalized()
	_player._yaw = atan2(-dir.x, -dir.z)
	_player._pitch = asin(dir.y)
	_player._punch = Vector2.ZERO
	_player._update_head(0.0)


func _teleport(pos: Vector3) -> void:
	_player.set_noclip(false)
	_player.global_position = pos
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if label == "":
		return
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
