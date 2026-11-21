extends SceneTree
## Prueba automática del movimiento en el mapa de prueba.
##
## Uso: godot --headless --script tests/test_movement.gd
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

	await _frames(30)
	_check(_player.is_on_floor(), "el jugador cae y queda en el suelo")

	# Caminar hacia delante.
	var start := _player.global_position
	await _hold(["move_forward"], 2.0)
	var speed: float = _player.get_horizontal_speed()
	_check(_player.global_position.z < start.z - 5.0, "caminar hacia delante mueve al jugador")
	_check(absf(speed - _player.walk_speed) < 0.2, "velocidad al caminar ≈ %.1f m/s (fue %.2f)" % [_player.walk_speed, speed])
	await _hold([], 1.0)
	_check(_player.get_horizontal_speed() < 0.05, "la fricción frena al soltar las teclas")

	# Correr.
	_teleport(Vector3(0, 0.05, 10))
	await _frames(5)
	await _hold(["move_forward", "sprint"], 1.5)
	speed = _player.get_horizontal_speed()
	_check(absf(speed - _player.sprint_speed) < 0.3, "velocidad al correr ≈ %.1f m/s (fue %.2f)" % [_player.sprint_speed, speed])

	# Saltar.
	_teleport(Vector3(0, 0.05, 20))
	await _frames(10)
	var ground_y := _player.global_position.y
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	var peak := ground_y
	for i in 80:
		await physics_frame
		peak = maxf(peak, _player.global_position.y)
	_check(peak - ground_y > 0.9 and peak - ground_y < 1.05, "altura de salto ≈ 0.97 m (fue %.2f)" % (peak - ground_y))

	# Bunny hop: sin arma cuerpo a cuerpo, saltar no conserva velocidad extra.
	# (Zona despejada: las cajas pueden haber rodado por las pruebas anteriores.)
	_check(not _player.can_bunnyhop(), "sin arma cuerpo a cuerpo no hay bunny hop")
	_teleport(Vector3(-24, 0.05, 8))
	await _frames(5)
	_player.velocity = Vector3(0, 0, -12.0)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	_check(_player.get_horizontal_speed() <= _player.walk_speed + 0.2, "al saltar sin cuerpo a cuerpo la velocidad se limita (fue %.2f)" % _player.get_horizontal_speed())
	await _frames(80)
	_player.melee_equipped = true
	_check(_player.can_bunnyhop(), "con arma cuerpo a cuerpo hay bunny hop")
	_teleport(Vector3(-24, 0.05, 8))
	await _frames(5)
	_player.velocity = Vector3(0, 0, -12.0)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	_check(_player.get_horizontal_speed() > 10.0, "con cuerpo a cuerpo el salto conserva la velocidad (fue %.2f)" % _player.get_horizontal_speed())
	_player.melee_equipped = false
	await _frames(80)

	# Subir la escalera.
	_teleport(Vector3(-4, 0.05, 7))
	await _frames(5)
	await _hold(["move_forward"], 3.0)
	_check(_player.global_position.y > 2.4, "sube la escalera hasta 2.5 m (y = %.2f)" % _player.global_position.y)

	# La cámara no debe dar saltos hacia abajo al subir escalones.
	_teleport(Vector3(-4, 0.05, 7))
	await _frames(5)
	Input.action_press("move_forward")
	var head := _player.get_node("Head") as Node3D
	var last_y := head.global_position.y
	var worst_dip := 0.0
	for i in 150:
		await process_frame
		var y := head.global_position.y
		worst_dip = maxf(worst_dip, last_y - y)
		last_y = y
	Input.action_release("move_forward")
	_check(worst_dip < 0.01, "la cámara sube la escalera sin tirones (caída máx. %.3f m)" % worst_dip)

	# Subir la rampa suave.
	_teleport(Vector3(10, 0.05, 9))
	await _frames(5)
	await _hold(["move_forward"], 4.0)
	_check(_player.global_position.y > 2.9, "sube la rampa hasta 3 m (y = %.2f)" % _player.global_position.y)

	# El túnel bloquea de pie y se cruza agachado.
	_teleport(Vector3(4, 0.05, -7))
	await _frames(5)
	await _hold(["move_forward"], 2.0)
	_check(_player.global_position.z > -10.2, "de pie no cabe por el túnel (z = %.2f)" % _player.global_position.z)
	await _hold(["move_forward", "crouch"], 9.0)
	_check(_player.global_position.z < -18.5, "agachado cruza el túnel (z = %.2f)" % _player.global_position.z)
	await _hold([], 0.5)
	_check(not _player.is_crouching, "se levanta al salir del túnel")

	# No se levanta si está debajo del techo.
	_teleport(Vector3(4, 0.05, -7))
	await _frames(5)
	await _hold(["move_forward", "crouch"], 2.5)
	await _hold([], 0.5)
	_check(_player.is_crouching, "sigue agachado bajo el techo del túnel")
	await _hold(["move_back", "crouch"], 3.0)
	await _hold([], 0.5)

	# Empujar las cajas.
	var crate := root.get_node("TestMap/Props/Crate1") as RigidBody3D
	var crate_start := crate.global_position
	_teleport(Vector3(0, 0.05, 17))
	await _frames(5)
	await _hold(["move_forward"], 2.0)
	_check(crate.global_position.distance_to(crate_start) > 0.2, "el jugador empuja las cajas")

	# Noclip y reaparecer.
	_player.set_noclip(true)
	var before := _player.global_position
	await _hold(["jump"], 1.0)
	_check(_player.global_position.y > before.y + 5.0, "noclip vuela hacia arriba")
	_player.respawn()
	await _frames(5)
	_check(not _player.noclip and _near_spawn_point(_player.global_position), "reaparecer lleva a un punto de aparición")

	print("")
	if _failures == 0:
		print("TODAS LAS PRUEBAS PASARON")
	else:
		print("%d PRUEBA(S) FALLARON" % _failures)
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


func _hold(actions: Array, seconds: float) -> void:
	for action: String in actions:
		Input.action_press(action)
	await _frames(int(seconds * Engine.physics_ticks_per_second))
	for action: String in actions:
		Input.action_release(action)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
