extends SceneTree
## Prueba de las fuentes: cada una carga, trae su licencia y el HUD y los
## menús las usan en vez de la fuente por defecto de Godot.
##
## Uso: godot --headless --script tests/test_fonts.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path in UiFonts.ALL:
		_check(UiFonts.get_font(path) != null, "carga " + path.get_file())
		var dir: String = path.get_base_dir()
		_check(FileAccess.file_exists(dir + "/OFL.txt") or FileAccess.file_exists(dir + "/LICENSE.txt"), "licencia junto a " + path.get_file())

	var theme := RetroTheme.build(11)
	_check(theme.default_font != null and theme.default_font.resource_path == UiFonts.MENU, "los menús usan Oswald")

	change_scene_to_file("res://scenes/maps/test_map.tscn")
	await _frames(10)
	var hud: Node = null
	for node in current_scene.find_children("*", "CanvasLayer", true, false) if current_scene else []:
		if node.get_node_or_null("Health") is Label:
			hud = node
	var health := hud.get_node("Health") as Label if hud else null
	_check(health != null and health.get_theme_font("font").resource_path == UiFonts.HUD_BOLD, "la vida del HUD usa Oswald Bold")
	var clock := hud.get_node_or_null("Clock") as Label if hud else null
	_check(clock != null and clock.get_theme_font("font").resource_path == UiFonts.HUD, "el reloj usa Oswald")
	print("\nTODAS LAS PRUEBAS PASARON" if _failures == 0 else "\nFALLARON %d PRUEBAS" % _failures)
	quit(1 if _failures > 0 else 0)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(ok: bool, label: String) -> void:
	print(("  OK    " if ok else "  FALLA ") + label)
	if not ok:
		_failures += 1
