extends SceneTree
## Prueba de lo que necesitan las builds (D-036): los ajustes de exportación
## de Linux y Windows y la ventana de créditos y licencias del menú.
##
## Uso: godot --headless --script tests/test_builds.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const MENU := "res://scenes/ui/main_menu.tscn"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_presets()
	_test_credits_text()
	await _test_menu()
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_presets() -> void:
	var presets := ConfigFile.new()
	_check(presets.load("res://export_presets.cfg") == OK, "existe export_presets.cfg")
	var found := {}
	for section in presets.get_sections():
		if section.begins_with("preset.") and not section.ends_with(".options"):
			found[presets.get_value(section, "name")] = section
	_check(found.has("Linux") and found.has("Windows"), "hay ajustes para Linux y Windows (%s)" % [found.keys()])
	for preset: String in found:
		var section: String = found[preset]
		var exclude: String = presets.get_value(section, "exclude_filter", "")
		_check("tests/*" in exclude and "tools/*" in exclude, "%s deja fuera las pruebas y las herramientas" % preset)
		_check("data/creditos/" in presets.get_value(section, "include_filter", ""), "%s lleva la copia de los créditos" % preset)
		_check(presets.get_value(section + ".options", "binary_format/embed_pck", false), "%s es un solo archivo" % preset)
	if found.has("Windows"):
		var icon: String = presets.get_value(found.Windows + ".options", "application/icon", "")
		_check(icon.ends_with(".ico") and FileAccess.file_exists(icon), "Windows usa el ícono del juego (%s)" % icon)
		_check(presets.get_value(found.Windows + ".options", "application/product_name", "") == "LARP.EXE", "el ejecutable de Windows se llama LARP.EXE")
	_check(FileAccess.file_exists("res://tools/build/exportar.sh"), "existe el script de exportación")


func _test_credits_text() -> void:
	var window_script: GDScript = load("res://scenes/ui/credits_window.gd")
	_check(window_script.plain("**Sí**: [itch.io](https://x.y) `a/b`") == "Sí: itch.io a/b", "se quita el formato Markdown")
	_check(window_script.short_license("CC0 (`License.txt` del pack); nota") == "CC0", "la licencia se muestra sin notas internas")
	var assets: Array = window_script.credit_rows("Assets de terceros")
	_check(assets.size() >= 10, "se leen los assets de terceros (%d)" % assets.size())
	var names := assets.map(func(row: PackedStringArray) -> String: return row[0] + " " + row[1])
	_check(names.any(func(n: String) -> bool: return "Radint" in n), "los créditos nombran a Radint")
	_check(window_script.credit_rows("Equipo").size() >= 1, "los créditos nombran al equipo")
	var text: String = window_script.build_text()
	_check("Godot Engine" in text and "Permission is hereby granted" in text, "incluye el aviso de licencia de Godot")
	_check("Jolt" in text, "incluye las librerías de Godot (Jolt)")
	_check("Source-like Godot Engine Logo Redesign: spzi.net" in text, "incluye el texto de crédito que pide cada autor")
	_check(not "| ---" in text, "no se cuelan las líneas de tabla")


func _test_menu() -> void:
	change_scene_to_file(MENU)
	await _frames(3)
	var menu := current_scene
	var buttons: Node = menu.find_child("Buttons", true, false)
	var labels := buttons.get_children().map(func(b: Button) -> String: return b.text) if buttons else []
	_check(labels == ["Practicar", "2 jugadores", "Logros", "Créditos", "Opciones", "Salir"], "botones del menú (%s)" % [labels])
	var credits: Node = menu.get_node("Credits")
	(buttons.get_child(3) as Button).pressed.emit()
	await _frames(2)
	_check(credits.visible, "Créditos abre la ventana")
	var rich: RichTextLabel = credits.find_child("Text", true, false)
	_check(rich != null and "LARP.EXE" in rich.get_parsed_text() and "Radint" in rich.get_parsed_text(), "la ventana muestra los créditos")
	var window: Control = credits.get_node("Window")
	var rect := Rect2(window.position, window.size * window.scale)
	_check(Rect2(Vector2.ZERO, menu.get_viewport_rect().size).encloses(rect) or menu.get_viewport_rect().size.x < 600, "la ventana entra en la pantalla")
	credits.close()
	_check(not credits.visible, "se cierra")


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
