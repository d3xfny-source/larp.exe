extends SceneTree
## Prueba automática del mapa gg_azotea: apariciones, escaleras de mano y
## que las bases no se vean entre sí.
##
## Uso: godot --headless --script tests/test_gg_azotea.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const MAP := "res://scenes/maps/gg_azotea.tscn"

var _failures := 0
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file(MAP)
	await _frames(10)
	_player = get_first_node_in_group("player")
	_check(_player != null, "el jugador existe en el mapa")
	if _player == null:
		quit(1)
		return
	await _frames(30)
	_check(_player.is_on_floor(), "el jugador aparece sobre el suelo")

	_check_spawns()
	_check_props()
	_check_bases_hidden()
	await _check_ladders()
	await _check_stairs()
	_check_secret()
	await _check_vent()

	print("Resultado: %s" % ("todo OK" if _failures == 0 else "%d fallo(s)" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_spawns() -> void:
	var ffa := 0
	var red := 0
	var blue := 0
	var space := _player.get_world_3d().direct_space_state
	var bad: Array[String] = []
	for node in get_nodes_in_group(SpawnPoint.GROUP):
		var point := node as SpawnPoint
		match point.team:
			&"": ffa += 1
			&"red": red += 1
			&"blue": blue += 1
		# Suelo justo debajo.
		var from := point.global_position + Vector3.UP * 0.5
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.0))
		if hit.is_empty() or hit.position.y < -0.1:
			bad.append("%s sin suelo" % point.name)
			continue
		# Cabe un jugador de pie sin chocar con nada.
		var xform := Transform3D(Basis(), point.global_position + Vector3.UP * 0.1)
		if _player.test_move(xform, Vector3.UP * 0.05):
			bad.append("%s tapado" % point.name)
	_check(ffa == 16, "16 apariciones FFA (hay %d)" % ffa)
	_check(red == 8 and blue == 8, "8 apariciones por bando (Rojo %d, Azul %d)" % [red, blue])
	_check(bad.is_empty(), "todas las apariciones tienen suelo y espacio %s" % str(bad))


## Desde ninguna aparición de Rojo se ve una de Azul (a la altura de los ojos).
## Ningún objeto con física quedó metido en una pared o un edificio: si
## hubiera uno, se cae por debajo del suelo apenas parte el mapa.
func _check_props() -> void:
	var props := current_scene.get_node_or_null("Props")
	_check(props != null and props.get_child_count() >= 30, "hay objetos con física en el mapa")
	if props == null:
		return
	var fallen: Array[String] = []
	for body: Node3D in props.get_children():
		if body.global_position.y < -0.3:
			fallen.append(String(body.name))
	_check(fallen.is_empty(), "ningún objeto con física se cae del mapa %s" % str(fallen))


func _check_bases_hidden() -> void:
	var space := _player.get_world_3d().direct_space_state
	var eye := Vector3.UP * 1.2
	var seen: Array[String] = []
	for a in get_nodes_in_group(SpawnPoint.GROUP):
		if (a as SpawnPoint).team != &"red":
			continue
		for b in get_nodes_in_group(SpawnPoint.GROUP):
			if (b as SpawnPoint).team != &"blue":
				continue
			var query := PhysicsRayQueryParameters3D.create(a.global_position + eye, b.global_position + eye)
			query.exclude = [_player.get_rid()]
			if space.intersect_ray(query).is_empty():
				seen.append("%s→%s" % [a.name, b.name])
	_check(seen.is_empty(), "las bases no se ven entre sí %s" % str(seen))


## Sube cada escalera de mano caminando hacia ella.
func _check_ladders() -> void:
	var ladders := get_nodes_in_group(Ladder.GROUP)
	_check(ladders.size() == 8, "8 escaleras de mano (hay %d)" % ladders.size())
	for node in ladders:
		var ladder := node as Ladder
		var out := ladder.get_out_normal()
		var base := ladder.global_position + out * 0.45 + Vector3.UP * 0.05
		_teleport(base, atan2(out.x, out.z))
		await _frames(10)
		await _hold(["move_forward"], ladder.height / _player.ladder_speed + 0.7)
		await _frames(20)
		var top := ladder.global_position.y + ladder.height
		var y := _player.global_position.y
		_check(absf(y - top) < 0.3 and _player.is_on_floor(), "%s: se sube hasta %.1f m (llegó a %.2f)" % [ladder.get_path().get_name(ladder.get_path().get_name_count() - 1), top, y])


## La escalera interior de la bodega lleva a la azotea.
func _check_stairs() -> void:
	# Pie de la escalera (plano x 11.3, y 13) mirando al norte.
	_teleport(Vector3(11.3 - 30.0, 0.05, 13.2 - 30.0), 0.0)
	await _frames(10)
	await _hold(["move_forward"], 4.0)
	await _frames(20)
	_check(_player.global_position.y > 3.9, "la escalera interior llega a la azotea (y = %.2f)" % _player.global_position.y)


## El grafiti de Claude Code se usa solo de cerca, mirándolo y desde su lado.
func _check_secret() -> void:
	var secret := current_scene.get_node_or_null("Graffiti/ClaudeCodeSecret")
	_check(secret != null, "está el grafiti secreto de Claude Code")
	if secret == null:
		return
	var out: Vector3 = secret.global_basis.z
	var eyes: Vector3 = secret.global_position + out * 1.5
	_check(secret.can_use_from(eyes, -out), "se puede usar mirándolo de cerca")
	_check(not secret.can_use_from(secret.global_position + out * 4.0, -out), "de lejos no se puede usar")
	_check(not secret.can_use_from(eyes, out), "de espaldas no se puede usar")
	_check(not secret.can_use_from(secret.global_position - out * 1.0, out), "desde atrás de la pared no se puede usar")
	# Archivo de progreso aparte, para no tocar los logros reales.
	var achievements: Node = root.get_node("Achievements")
	achievements.save_path = "user://logros_prueba.cfg"
	achievements.reset_progress()
	_check(not achievements.is_unlocked("vibe_coding_larp"), "el logro empieza bloqueado")
	secret.activate()
	_check(achievements.is_unlocked("vibe_coding_larp"), "usarlo da el logro Vibe Coding Larp")
	achievements.reset_progress()


## Al cuarto del altar se entra agachado por la ventila desde el pasaje sur.
func _check_vent() -> void:
	# Plano (27, 56), mirando al oeste.
	_teleport(Vector3(27.0 - 30.0, 0.05, 56.0 - 30.0), PI * 0.5)
	await _frames(10)
	await _hold(["move_forward"], 1.5)
	_check(_player.global_position.x > 25.9 - 30.0, "de pie no se cabe por la ventila")
	_teleport(Vector3(27.0 - 30.0, 0.05, 56.0 - 30.0), PI * 0.5)
	await _frames(10)
	Input.action_press("crouch")
	await _frames(20)
	await _hold(["move_forward"], 3.0)
	Input.action_release("crouch")
	_check(_player.global_position.x < 25.0 - 30.0, "agachado se entra al cuarto del altar (x = %.2f)" % (_player.global_position.x + 30.0))


func _teleport(pos: Vector3, yaw: float) -> void:
	_player.set_noclip(false)
	_player.global_position = pos
	_player.velocity = Vector3.ZERO
	_player.set("_yaw", yaw)
	_player.set("_pitch", 0.0)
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
