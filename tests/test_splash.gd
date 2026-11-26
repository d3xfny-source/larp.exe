extends SceneTree
## Prueba de la pantalla de arranque: es la escena principal, carga el video
## y una tecla la salta hacia el mapa.
##
## Uso: godot --headless --script tests/test_splash.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/ui/splash.tscn", "el juego arranca con la pantalla de arranque")
	var video := load("res://assets/video/splash_godot_hl2.ogv") as VideoStream
	_check(video != null, "el video carga")
	change_scene_to_file("res://scenes/ui/splash.tscn")
	await _frames(10)
	_check(current_scene != null and current_scene.name == "Splash", "se abre la pantalla de arranque")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key)
	await _frames(20)
	_check(current_scene != null and current_scene.scene_file_path == "res://scenes/ui/main_menu.tscn", "una tecla la salta y abre el menú principal")
	print("\nTODAS LAS PRUEBAS PASARON" if _failures == 0 else "\nFALLARON %d PRUEBAS" % _failures)
	quit(1 if _failures > 0 else 0)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(ok: bool, label: String) -> void:
	print(("  OK    " if ok else "  FALLA ") + label)
	if not ok:
		_failures += 1
