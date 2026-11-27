extends SceneTree
## Prueba automática del mapa gg_india: apariciones, que las bases no se
## vean, escaleras, el pabellón, el altar hundido y su cuaderno.
##
## Uso: godot --headless --script tests/test_gg_india.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const MAP := "res://scenes/maps/gg_india.tscn"
## Del plano (x 0-40, y 0-28) al mundo.
const OFFSET := Vector3(-20.0, 0.0, -14.0)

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
	await _check_altar_room()
	_check_notebook()

	print("Resultado: %s" % ("todo OK" if _failures == 0 else "%d fallo(s)" % _failures))
	quit(0 if _failures == 0 else 1)


static func plan(x: float, y: float, h := 0.05) -> Vector3:
	return Vector3(x, h, y) + OFFSET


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
	_check(ffa == 8, "8 apariciones FFA (hay %d)" % ffa)
	_check(red == 4 and blue == 4, "4 apariciones por bando (Rojo %d, Azul %d)" % [red, blue])
	_check(bad.is_empty(), "todas las apariciones tienen suelo y espacio %s" % str(bad))


## Desde ninguna aparición de Rojo se ve una de Azul (a la altura de los ojos).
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


## Ningún objeto con física quedó metido en una pared o un edificio: si
## hubiera uno, se cae por debajo del suelo apenas parte el mapa.
func _check_props() -> void:
	var props := current_scene.get_node_or_null("Props")
	_check(props != null and props.get_child_count() >= 20, "hay objetos con física en el mapa")
	if props == null:
		return
	var fallen: Array[String] = []
	for body: Node3D in props.get_children():
		if body.global_position.y < -0.3:
			fallen.append(String(body.name))
	_check(fallen.is_empty(), "ningún objeto con física se cae del mapa %s" % str(fallen))


## Sube cada escalera de mano caminando hacia ella.
func _check_ladders() -> void:
	var ladders := get_nodes_in_group(Ladder.GROUP)
	_check(ladders.size() == 2, "2 escaleras de mano (hay %d)" % ladders.size())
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


## La escalera del oeste sube al pabellón (2,4 m).
func _check_stairs() -> void:
	_teleport(plan(9.4, 11.0), -PI * 0.5)
	await _frames(10)
	await _hold(["move_forward"], 2.5)
	await _frames(20)
	_check(_player.global_position.y > 2.3, "la escalera llega al pabellón (y = %.2f)" % _player.global_position.y)


## Desde la sala bajo el pabellón se entra al cuarto del altar, que está
## medio metro más abajo.
func _check_altar_room() -> void:
	_teleport(plan(19.2, 11.8), -PI * 0.5)
	await _frames(10)
	await _hold(["move_forward"], 2.0)
	await _frames(20)
	var p := _player.global_position - OFFSET
	_check(p.x > 22.0 and p.y < -0.3, "se baja al altar hundido (x = %.2f, y = %.2f)" % [p.x, p.y])


## El cuaderno se lee solo de cerca y mirándolo, y se abre y se cierra.
func _check_notebook() -> void:
	var notebook := current_scene.get_node_or_null("Altar/Notebook")
	_check(notebook != null, "está el cuaderno en el altar")
	if notebook == null:
		return
	var reader: Vector3 = notebook.global_position + notebook.global_basis.z * 0.8 + Vector3.UP * 0.6
	var look: Vector3 = notebook.global_position - reader
	_check(notebook.can_use_from(reader, look), "se puede leer de cerca mirándolo")
	_check(not notebook.can_use_from(reader, -look), "de espaldas no se lee")
	var far: Vector3 = notebook.global_position + notebook.global_basis.z * 4.0
	_check(not notebook.can_use_from(far, notebook.global_position - far), "de lejos no se lee")
	notebook.open()
	var page: Node = notebook.get_node_or_null("NotebookPage")
	_check(notebook.is_open() and page != null, "se abre la hoja del cuaderno")
	var text: Label = page.find_child("Text", true, false) if page != null else null
	_check(text != null and text.text.begins_with("LA SANTA MUERTE") and text.text.ends_with("DIVINA"), "la hoja tiene la oración")
	notebook.close()
	_check(not notebook.is_open(), "se cierra")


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
