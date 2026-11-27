extends SceneTree
## Prueba de la pantalla dividida local (D-033): dos jugadores en el mismo PC,
## uno con teclado y ratón y el otro con mando, cada uno con su cámara y su HUD.
##
## Uso: godot --headless --script tests/test_split_screen.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const SPLIT := "res://scenes/game/split_screen.tscn"
const MENU := "res://scenes/ui/main_menu.tscn"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_actions()
	await _test_split()
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_actions() -> void:
	var inputs := root.get_node("Inputs")
	inputs.setup_split(0)
	_check(InputMap.has_action("p1_fire") and InputMap.has_action("p2_fire"), "cada jugador tiene su acción de disparar")
	_check(not InputMap.has_action("p1_pause_menu"), "el menú de pausa es de la pantalla entera")
	var p1_kinds := _kinds("p1_fire")
	var p2_kinds := _kinds("p2_fire")
	_check(p1_kinds == ["mouse"], "el jugador 1 dispara solo con el ratón (%s)" % [p1_kinds])
	_check(p2_kinds == ["pad"], "el jugador 2 dispara solo con el mando (%s)" % [p2_kinds])
	_check(_kinds("p1_move_forward") == ["key"] and _kinds("p2_move_forward") == ["pad"], "moverse: W para el 1, stick para el 2")
	var pad_ok := true
	for event in InputMap.action_get_events("p2_jump"):
		pad_ok = pad_ok and event.device == 0
	_check(pad_ok, "las acciones del jugador 2 son de un solo mando")
	_check(_kinds("p2_look_left") == ["pad"] and not InputMap.action_get_events("p1_look_left").size(), "solo el jugador 2 mira con el stick")
	# Rehacerlas con otro mando no duplica eventos.
	inputs.setup_split(1)
	_check(InputMap.action_get_events("p2_jump").size() == InputMap.action_get_events("jump").filter(
		func(e: InputEvent) -> bool: return e is InputEventJoypadButton).size(), "rehacer las acciones no duplica eventos")
	_check(InputMap.action_get_events("p2_jump")[0].device == 1, "el jugador 2 cambia de mando")


func _test_split() -> void:
	root.get_node("Achievements").require_human_rival = true
	# Se prueba en el mapa de prueba, que tiene blancos de práctica.
	load("res://scripts/autoload/network.gd").use_test_map = true
	change_scene_to_file(SPLIT)
	await _frames(6)
	var split := current_scene
	var players: Array = get_nodes_in_group("player")
	_check(players.size() == 2, "hay dos jugadores en el mapa")
	if players.size() != 2:
		return
	var p1: Node = split.players[0]
	var p2: Node = split.players[1]
	_check(p1.input_prefix == "p1_" and p2.input_prefix == "p2_", "jugador 1 con teclado y jugador 2 con mando")
	_check(p1.uses_mouse and not p2.uses_mouse, "solo el jugador 1 mira con el ratón")
	_check(p1.joy_device == -2 and p2.joy_device >= 0, "solo vibra el mando del jugador 2")
	_check(str(p2.get_meta(&"display_name")) == "Jugador 2", "el segundo jugador se llama Jugador 2")
	_check(root.disable_3d, "la pantalla entera no dibuja 3D (lo dibuja cada mitad)")

	var viewports: Array = split.viewports
	_check(viewports.size() == 2, "dos mitades")
	if viewports.size() == 2:
		var size_1: Vector2i = viewports[0].size
		var size_2: Vector2i = viewports[1].size
		_check(size_1.x > 0 and size_1.x == size_2.x and size_1.y == root.size.y, "las mitades miden lo mismo (%s y %s)" % [size_1, size_2])
		_check(viewports[0].get_camera_3d() == split.cameras[0] and viewports[1].get_camera_3d() == split.cameras[1], "cada mitad tiene su cámara")
		_check(viewports[0].find_world_3d() == root.find_world_3d(), "las mitades ven el mismo mundo")
	var cam_1: Camera3D = split.cameras[0]
	_check(cam_1.global_position.distance_to(p1.get_camera().global_position) < 0.01, "la cámara de la mitad 1 sigue al jugador 1")
	_check(split.cameras[1].global_position.distance_to(p2.get_camera().global_position) < 0.01, "la cámara de la mitad 2 sigue al jugador 2")

	var huds: Array = split.huds
	_check(huds[0].get_player() == p1 and huds[1].get_player() == p2, "cada mitad tiene el HUD de su jugador")
	_check(huds[0].get_parent() == viewports[0] and huds[1].get_parent() == viewports[1], "cada HUD se dibuja en su mitad")
	_check(not huds[1].has_node("PauseMenu") and split.has_node("PauseMenu"), "un solo menú de pausa para la pantalla entera")

	# Capas: cada cámara no ve las armas del otro ni su propio cuerpo.
	var view_1 := _layer_of(p1.weapons)
	var body_1 := _layer_of(p1.avatar)
	var view_2 := _layer_of(p2.weapons)
	_check(view_1 != 0 and view_1 != view_2, "las armas de cada uno van en su capa")
	_check(cam_1.cull_mask & view_1 != 0 and cam_1.cull_mask & view_2 == 0, "el jugador 1 no ve las armas del 2")
	_check(cam_1.cull_mask & body_1 == 0 and split.cameras[1].cull_mask & body_1 != 0, "el jugador 1 no ve su cuerpo y el 2 sí lo ve")
	var mesh: MeshInstance3D = p1.avatar.find_children("*", "MeshInstance3D", true, false)[0]
	_check(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "los cuerpos se dibujan (no solo la sombra)")

	# Gun Game entre los dos.
	var mode: Node = get_first_node_in_group(&"game_mode")
	_check(mode != null and mode.active and mode.is_playing(p1) and mode.is_playing(p2), "empieza el Gun Game con los dos")
	mode.countdown_time = 0.0
	mode.restart()
	await _frames(2)
	var weapon_after_switch: Node3D = null
	p1.weapons.equip(1)
	await _frames(2)
	for node in p1.weapons.find_children("*", "VisualInstance3D", true, false):
		if (node as VisualInstance3D).layers != view_1:
			weapon_after_switch = node
	_check(weapon_after_switch == null, "las armas nuevas también toman la capa de su jugador")

	# Entradas: el 2 se mueve con su acción y el 1 no.
	var start_1: Vector3 = p1.global_position
	var start_2: Vector3 = p2.global_position
	Input.action_press("p2_move_forward")
	await _physics(20)
	Input.action_release("p2_move_forward")
	_check(p2.global_position.distance_to(start_2) > 0.3, "el jugador 2 se mueve con el mando")
	_check(Vector2(p1.global_position.x - start_1.x, p1.global_position.z - start_1.z).length() < 0.05, "el jugador 1 se queda quieto")

	# Bajas: entre jugadores cuentan, a los blancos de práctica no.
	var info := DamageInfo.make(1000.0, "pistol", p1)
	var dummy_health: Health = null
	for node in current_scene.find_children("*", "", true, false):
		if node.get_script() != null and node.get_script().resource_path.ends_with("practice_target.gd"):
			dummy_health = Health.find_for(node)
			break
	_check(dummy_health != null, "el mapa tiene blancos de práctica")
	if dummy_health != null:
		p1.weapons.killed.emit(dummy_health, info)
	_check(mode.get_total_kills(p1) == 0, "matar a un blanco no cuenta en pantalla dividida")
	p2.health.kill(info)
	p1.weapons.killed.emit(p2.health, info)
	await _frames(2)
	_check(mode.get_total_kills(p1) == 1 and mode.get_deaths(p2) == 1, "la baja del 1 al 2 cuenta")
	var rows: Array = mode.get_scoreboard()
	var names := rows.map(func(row: Dictionary) -> String: return row.name)
	_check("Jugador 2" in names, "el marcador lleva el nombre del jugador 2 (%s)" % [names])

	var achievements := root.get_node("Achievements")
	_check(achievements._player == p1, "los logros son del jugador 1")
	_check(achievements.has_human_rival(), "el jugador 2 cuenta como rival para los logros")

	change_scene_to_file(MENU)
	await _frames(4)
	_check(not root.disable_3d, "al volver al menú la pantalla vuelve a dibujar 3D")


func _kinds(action: String) -> Array:
	var kinds := []
	for event in InputMap.action_get_events(action):
		var kind := "key" if event is InputEventKey else "mouse" if event is InputEventMouseButton else "pad"
		if kind not in kinds:
			kinds.append(kind)
	return kinds


func _layer_of(node: Node) -> int:
	var found := node.find_children("*", "VisualInstance3D", true, false)
	return (found[0] as VisualInstance3D).layers if not found.is_empty() else 0


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
