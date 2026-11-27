extends SceneTree
## Prueba automática del mando (DualSense, DualShock o Xbox): controles,
## moverse y mirar con los sticks, disparar con R2 y el menú con Options.
##
## Uso: godot --headless --script tests/test_gamepad.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings: Node = root.get_node("Settings")
	settings.save_path = "user://opciones_prueba.cfg"
	settings.reset_to_defaults()
	_test_bindings()
	change_scene_to_file("res://scenes/maps/test_map.tscn")
	await _frames(10)
	var player: CharacterBody3D = get_first_node_in_group("player")
	_check(player != null, "el jugador existe en el mapa")
	if player == null:
		quit(1)
		return
	await _frames(30)
	await _test_look(player, settings)
	await _test_move(player)
	await _test_fire(player)
	await _test_menu(settings)
	settings.reset_to_defaults()
	print("")
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_bindings() -> void:
	var buttons := {
		"jump": JOY_BUTTON_A, "crouch": JOY_BUTTON_B, "reload": JOY_BUTTON_X,
		"weapon_last": JOY_BUTTON_Y, "sprint": JOY_BUTTON_LEFT_STICK,
		"weapon_next": JOY_BUTTON_RIGHT_SHOULDER, "weapon_prev": JOY_BUTTON_LEFT_SHOULDER,
		"weapon_melee": JOY_BUTTON_DPAD_DOWN, "pause_menu": JOY_BUTTON_START,
	}
	for action: String in buttons:
		var event := InputEventJoypadButton.new()
		event.button_index = buttons[action]
		event.pressed = true
		_check(InputMap.event_is_action(event, action, true), "%s tiene botón de mando" % action)
	for action in ["move_forward", "move_left", "look_right", "look_up", "fire", "alt_fire"]:
		var has_axis := InputMap.action_get_events(action).any(func(e: InputEvent) -> bool: return e is InputEventJoypadMotion)
		_check(has_axis, "%s tiene eje de mando" % action)
	_check(InputMap.has_action("jump") and InputMap.action_get_events("jump").size() >= 2, "saltar sigue teniendo tecla además del botón")


func _test_look(player: Node, settings: Node) -> void:
	var yaw: float = player._yaw
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _frames(33)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	var turned := rad_to_deg(yaw - player._yaw)
	# Medio segundo a fondo a 200°/s = unos 100°.
	_check(turned > 80.0 and turned < 120.0, "el stick derecho a fondo gira unos 100° en medio segundo (%.0f°)" % turned)

	var pitch: float = player._pitch
	_axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _frames(10)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	_check(player._pitch > pitch, "stick derecho arriba mira hacia arriba")
	settings.set_value("joy_invert_y", true)
	pitch = player._pitch
	_axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _frames(10)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	_check(player._pitch < pitch, "con la vista invertida, arriba mira hacia abajo")
	settings.set_value("joy_invert_y", false)

	yaw = player._yaw
	_axis(JOY_AXIS_RIGHT_X, 0.1)
	await _frames(20)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_check(is_equal_approx(yaw, player._yaw), "un stick casi en el centro (zona muerta) no mueve la vista")


func _test_move(player: CharacterBody3D) -> void:
	var start := player.global_position
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _frames(40)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_check(player.global_position.distance_to(start) > 1.0, "el stick izquierdo mueve al jugador (%.1f m)" % player.global_position.distance_to(start))


func _test_fire(player: Node) -> void:
	var weapons: Node = player.weapons
	var index: int = -1
	for i in weapons.loadout.size():
		if not weapons.loadout[i].is_melee():
			index = i
			break
	weapons.equip(index)
	await _frames(int(weapons.current.draw_time * 66) + 10)
	var before: int = weapons.get_mag()
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(6)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _frames(2)
	_check(weapons.get_mag() < before, "R2 dispara (%d → %d balas)" % [before, weapons.get_mag()])

	# El clic del panel táctil llega también como clic de ratón: no dispara (D-042).
	await _frames(int(4.0 * 66))
	var inputs: Node = root.get_node("Inputs")
	var shots := [0]
	var count_shot := func(_w: Resource) -> void: shots[0] += 1
	weapons.fired.connect(count_shot)
	_button(JOY_BUTTON_TOUCHPAD, true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await _frames(6)
	_check(inputs.touchpad_recent() and shots[0] == 0, "el clic del panel táctil no dispara (%d disparos)" % shots[0])
	weapons.fired.disconnect(count_shot)
	_button(JOY_BUTTON_TOUCHPAD, false)
	click = click.duplicate()
	click.pressed = false
	Input.parse_input_event(click)
	await create_timer(0.4).timeout
	_check(not inputs.touchpad_recent(), "al soltarlo el ratón vuelve a disparar")
	# Apretar el panel táctil también empezó o terminó el Gun Game: se deja como estaba.
	var mode: Node = current_scene.get_node_or_null("GunGame")
	if mode != null and mode.active:
		mode.stop()

	_button(JOY_BUTTON_DPAD_DOWN, true)
	await _frames(2)
	_button(JOY_BUTTON_DPAD_DOWN, false)
	await _frames(2)
	_check(weapons.current.is_melee(), "abajo en la cruceta saca el cuchillo")


func _test_menu(settings: Node) -> void:
	var pause: CanvasLayer = current_scene.find_children("PauseMenu", "", true, false)[0]
	_button(JOY_BUTTON_START, true)
	await _frames(2)
	_button(JOY_BUTTON_START, false)
	await _frames(2)
	_check(pause.visible and settings.menu_open, "Options abre el menú")
	_button(JOY_BUTTON_B, true)
	await _frames(2)
	_button(JOY_BUTTON_B, false)
	await _frames(2)
	_check(not pause.visible and not settings.menu_open, "Círculo cierra el menú")
	settings.set_value("joy_sensitivity", 2.0)
	settings.load_settings()
	_check(is_equal_approx(settings.joy_sensitivity, 2.0), "la sensibilidad del mando se guarda")


func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


func _button(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
