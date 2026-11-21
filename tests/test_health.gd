extends SceneTree
## Prueba automática de vida, daño, muerte y blancos de práctica.
##
## Uso: godot --headless --script tests/test_health.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

var _failures := 0
var _player: CharacterBody3D  # Player (sin tipo de clase: el script usa autoloads)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/maps/test_map.tscn")
	await _frames(10)
	_player = get_first_node_in_group("player")
	_check(_player != null, "el jugador existe en el mapa")
	if _player == null:
		quit(1)
		return
	await _frames(20)
	var health = _player.health
	_check(health != null and is_equal_approx(health.health, 100.0), "el jugador empieza con 100 de vida")

	# Daño directo e invulnerabilidad.
	health.take_damage(DamageInfo.make(30.0, &"prueba"))
	_check(is_equal_approx(health.health, 70.0), "recibir 30 de daño deja 70 de vida (fue %.1f)" % health.health)
	health.invulnerable = true
	health.take_damage(DamageInfo.make(30.0, &"prueba"))
	_check(is_equal_approx(health.health, 70.0), "invulnerable no recibe daño")
	health.invulnerable = false
	health.revive()

	# Daño por caída.
	_check(_player.fall_damage_for(10.0) == 0.0, "caer a 10 m/s no hace daño")
	_check(is_equal_approx(_player.fall_damage_for(19.5), 100.0), "caer a 19,5 m/s mata")
	_teleport(Vector3(0, 8.05, 8))
	await _frames(90)
	var lost: float = 100.0 - health.health
	_check(lost > 40.0 and lost < 70.0, "caer desde 8 m quita entre 40 y 70 de vida (quitó %.1f)" % lost)
	health.revive()
	_teleport(Vector3(0, 2.05, 8))
	await _frames(60)
	_check(is_equal_approx(health.health, 100.0), "caer desde 2 m no hace daño")

	# Zona de daño (25 por segundo).
	_teleport(Vector3(-14, 0.05, -27))
	await _frames(66)
	lost = 100.0 - health.health
	_check(lost > 21.0 and lost < 29.0, "la zona de daño quita unos 25 por segundo (quitó %.1f)" % lost)
	await _frames(66 * 4)
	_check(_player.is_dead, "quedarse en la zona de daño mata")
	_check(_player.last_death != null and _player.last_death.cause == DamageInfo.CAUSE_HAZARD, "la causa de muerte es la zona de daño")

	# Muerto no se mueve, y reaparece solo.
	_teleport(Vector3(0, 0.05, 8))
	await _frames(5)
	var start: Vector3 = _player.global_position
	Input.action_press("move_forward")
	await _frames(30)
	Input.action_release("move_forward")
	_check(_player.global_position.distance_to(start) < 0.1, "muerto no se puede mover")
	await _frames(int(_player.respawn_delay * 66) + 10)
	_check(not _player.is_dead and is_equal_approx(health.health, 100.0), "reaparece con 100 de vida")
	_check(_near_spawn_point(_player.global_position), "reaparece en un punto de aparición")

	# Reaparición: puntos, protección y elección del punto más lejano.
	var points := get_nodes_in_group(SpawnPoint.GROUP)
	_check(points.size() >= 8, "el mapa tiene al menos 8 puntos de aparición (tiene %d)" % points.size())
	_check(_player.is_spawn_protected() and health.invulnerable, "al reaparecer hay protección")
	health.take_damage(DamageInfo.make(50.0, &"prueba"))
	_check(is_equal_approx(health.health, 100.0), "con protección no se recibe daño")
	await _frames(int(_player.spawn_protection_time * 66) + 5)
	_check(not _player.is_spawn_protected() and not health.invulnerable, "la protección dura unos 2 s")
	_player.respawn()
	_player.end_spawn_protection()
	_check(not health.invulnerable, "disparar (end_spawn_protection) quita la protección")
	var first: Node3D = points[0]
	var far_ok := true
	for i in 20:
		var picked := SpawnPoint.pick(self, [first.global_position])
		if picked == null or picked == first or picked.global_position.distance_to(first.global_position) < 20.0:
			far_ok = false
	_check(far_ok, "se elige un punto lejos del otro jugador")
	var only: SpawnPoint = SpawnPoint.pick(self, [])
	_player.respawn()
	var yaw_ok := false
	for point in points:
		if (point as Node3D).global_position.distance_to(_player.global_position) < 0.5:
			yaw_ok = absf(angle_difference((point as SpawnPoint).get_spawn_yaw(), _player._yaw)) < 0.01
	_check(only != null and yaw_ok, "al reaparecer se mira hacia donde mira el punto")
	_player.end_spawn_protection()

	# Pozo mortal.
	_teleport(Vector3(-24, 0.5, -27))
	await _frames(120)
	_check(_player.is_dead and _player.last_death.cause == DamageInfo.CAUSE_VOID, "caer al pozo mata (causa: vacío)")
	_player.respawn()
	await _frames(5)

	# Blancos de práctica.
	var target: Node3D = current_scene.find_child("PracticeTarget0", true, false)
	_check(target != null, "hay blancos de práctica en el mapa")
	if target != null:
		var head: Node = target.find_child("HeadHitbox", true, false)
		var body: Node = target.find_child("BodyHitbox", true, false)
		_check(Health.zone_of(head) == &"head" and Health.zone_of(body) == &"body", "el blanco tiene zonas de cabeza y cuerpo")
		var target_health: Health = Health.find_for(head)
		_check(target_health != null and target_health == Health.find_for(body), "las zonas del blanco comparten la misma vida")
		target_health.take_damage(DamageInfo.make(60.0, &"prueba"))
		_check(is_equal_approx(target_health.health, 40.0), "el blanco recibe daño (vida %.0f)" % target_health.health)
		var info := DamageInfo.make(100.0, &"prueba")
		info.direction = Vector3(0, 0, -1)
		target_health.take_damage(info)
		_check(target_health.is_dead(), "el blanco muere")
		await _frames(40)
		var pivot: Node3D = target.get_node("Pivot")
		_check(pivot.basis.y.dot(Vector3.UP) < 0.3, "el blanco cae al morir")
		await _frames(int((target.respawn_time + 1.0) * 66))
		_check(not target_health.is_dead() and is_equal_approx(target_health.health, 100.0), "el blanco se levanta con 100 de vida")
		_check(pivot.basis.y.dot(Vector3.UP) > 0.99, "el blanco vuelve a estar de pie")

	print("")
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _near_spawn_point(pos: Vector3) -> bool:
	for point in get_nodes_in_group(SpawnPoint.GROUP):
		if (point as Node3D).global_position.distance_to(pos) < 0.5:
			return true
	return false


func _teleport(pos: Vector3) -> void:
	_player.set_noclip(false)
	_player.global_position = pos
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
