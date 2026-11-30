extends SceneTree
## Prueba automática del menú de pausa y las opciones.
##
## Uso: godot --headless --script tests/test_options.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings: Node = root.get_node("Settings")
	settings.save_path = "user://opciones_prueba.cfg"
	settings.reset_to_defaults()
	change_scene_to_file("res://scenes/maps/test_map.tscn")
	await _frames(10)
	var player: CharacterBody3D = get_first_node_in_group("player")
	var menu := current_scene.find_children("PauseMenu", "", true, false)
	_check(player != null, "el jugador existe en el mapa")
	_check(menu.size() == 1, "el HUD crea el menú de pausa")
	if player == null or menu.is_empty():
		quit(1)
		return
	var pause: CanvasLayer = menu[0]
	_check(not pause.visible, "el menú empieza cerrado")

	# Campo de visión y sensibilidad.
	var camera := player.get_node("Head/Camera") as Camera3D
	settings.set_value("fov", 90.0)
	_check(is_equal_approx(camera.fov, 90.0), "el campo de visión cambia la cámara (fue %.1f)" % camera.fov)
	settings.set_value("sensitivity", 3.0)
	_check(is_equal_approx(settings.mouse_radians_per_pixel(), 0.003), "sensibilidad 3,0 = 0,003 rad/px")

	# Sombras y SSAO.
	var sun := current_scene.get_node("Sun") as DirectionalLight3D
	var world := current_scene.get_node("WorldEnvironment") as WorldEnvironment
	settings.set_value("shadows", 0)
	_check(not sun.shadow_enabled, "sombras apagadas desactivan las del sol")
	settings.set_value("shadows", 2)
	_check(sun.shadow_enabled, "sombras altas las vuelven a activar")
	settings.set_value("ssao", false)
	_check(not world.environment.ssao_enabled, "SSAO se puede apagar")
	settings.set_value("ssao", true)
	_check(world.environment.ssao_enabled, "SSAO se puede encender")

	# Filtro retro.
	var post := current_scene.find_child("RetroPost", true, false) as CanvasItem
	settings.set_value("retro_filter", false)
	_check(post != null and not post.visible, "el filtro retro se apaga desde las opciones")

	# Calidades y opciones para PC modestos (D-044).
	settings.apply_preset(0)
	_check(root.msaa_3d == Viewport.MSAA_DISABLED and is_equal_approx(root.scaling_3d_scale, 0.75) and not sun.shadow_enabled,
		"calidad baja: sin suavizado, resolución 3D al 75 % y sin sombras")
	_check(settings.current_preset() == 0, "las opciones se reconocen como calidad baja")
	settings.set_value("render_scale", 0.6)
	_check(is_equal_approx(root.scaling_3d_scale, 0.6) and settings.current_preset() == -1, "la resolución 3D se cambia a mano")
	settings.apply_preset(2)
	_check(root.msaa_3d == Viewport.MSAA_4X and is_equal_approx(root.scaling_3d_scale, 1.0) and sun.shadow_enabled and world.environment.ssao_enabled,
		"calidad alta: suavizado 4x, resolución completa, sombras y SSAO")
	settings.set_value("max_fps", 60)
	_check(Engine.max_fps == 60, "el límite de FPS se aplica")
	settings.set_value("max_fps", 0)
	_check(pause._preset_buttons.size() == 3 and pause._msaa_buttons.size() == 3, "el menú tiene calidad y suavizado")

	# Guardado.
	var file := ConfigFile.new()
	_check(file.load(settings.save_path) == OK and is_equal_approx(file.get_value("opciones", "fov"), 90.0), "las opciones se guardan en disco")

	# Con el menú abierto el jugador no se mueve.
	await _frames(30)
	pause.open()
	_check(pause.visible and settings.menu_open, "ESC abre el menú")
	var start := player.global_position
	Input.action_press("move_forward")
	await _frames(40)
	Input.action_release("move_forward")
	_check(player.global_position.distance_to(start) < 0.05, "con el menú abierto el jugador no se mueve")
	pause.close()
	_check(not pause.visible and not settings.menu_open, "Continuar cierra el menú")
	Input.action_press("move_forward")
	await _frames(40)
	Input.action_release("move_forward")
	_check(player.global_position.distance_to(start) > 0.5, "al cerrar el menú el jugador vuelve a moverse")

	settings.reset_to_defaults()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.save_path))
	print("")
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
