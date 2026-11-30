class_name MainMenu
extends Control
## Menú principal: nombre del jugador, crear servidor, unirse por dirección,
## practicar sin red, pantalla dividida para 2, logros, créditos, opciones y salir. Estilo Windows retro como el menú de
## pausa; se maneja con ratón, teclado o mando (cruceta y Cruz).
## Logo, ícono y fondo: assets/branding/, generados con tools/art/make_branding.py (D-027).

## Más chico que el menú de pausa para que la ventana entre entera a 720p.
const UI_SCALE := 1.5
## Paleta de docs/arte.md.
const BLACK := Color("#0B0B0C")
const ASPHALT := Color("#2A2A2D")
const BONE := Color("#E8E2D4")
const SIGNAL_RED := Color("#F23333")
## Logos de la franja de abajo, de izquierda a derecha.
const LOGO := "res://assets/branding/logo.png"
const BACKGROUND := "res://assets/branding/menu_background.jpg"
const SPLIT_SCREEN := "res://scenes/game/split_screen.tscn"
const LOGOS := ["res://assets/logos/godot_source_like/godot_color_white.png"]

var _window: PanelContainer
var _name: LineEdit
var _port: LineEdit
var _mode: OptionButton
var _map: OptionButton
var _address: LineEdit
var _host_button: Button
var _join_button: Button
var _status: Label
var _options: PauseMenu
var _achievements: AchievementsWindow
var _credits: CreditsWindow
var _busy := false
## Código Konami: ↑ ↑ ↓ ↓ ← → ← → (flechas, cruceta o stick).
const KONAMI := ["ui_up", "ui_up", "ui_down", "ui_down", "ui_left", "ui_right", "ui_left", "ui_right"]
var _konami_step := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	RetroTheme.apply_cursors()
	_build_background()
	_build_title()

	var layer := Control.new()
	layer.name = "WindowLayer"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.theme = RetroTheme.build(11)
	add_child(layer)
	_window = PanelContainer.new()
	_window.name = "Window"
	_window.scale = Vector2(UI_SCALE, UI_SCALE)
	_window.custom_minimum_size = Vector2(260, 0)
	layer.add_child(_window)
	_build_window()
	layer.resized.connect(_place_window)
	_window.resized.connect(_place_window)
	_place_window.call_deferred()

	var toast := AchievementToast.new()
	toast.name = "AchievementToast"
	add_child(toast)

	_achievements = AchievementsWindow.new()
	_achievements.name = "Achievements"
	add_child(_achievements)
	_achievements.closed.connect(func() -> void: _host_button.grab_focus())

	_credits = CreditsWindow.new()
	_credits.name = "Credits"
	add_child(_credits)
	_credits.closed.connect(func() -> void: _host_button.grab_focus())

	_options = PauseMenu.new()
	_options.name = "Options"
	add_child(_options)

	Network.hosted.connect(_on_hosted)
	Network.joined.connect(_on_joined)
	Network.join_failed.connect(_on_join_failed)
	_host_button.grab_focus.call_deferred()
	# Si se volvió al menú porque se cortó la partida, se dice por qué.
	if Network.disconnect_reason != "":
		_status.text = Network.disconnect_reason
		Network.disconnect_reason = ""


func _exit_tree() -> void:
	for pair in [[Network.hosted, _on_hosted], [Network.joined, _on_joined], [Network.join_failed, _on_join_failed]]:
		if pair[0].is_connected(pair[1]):
			pair[0].disconnect(pair[1])


func _input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	for action in ["ui_up", "ui_down", "ui_left", "ui_right"]:
		if event.is_action_pressed(action):
			_konami_step = _konami_step + 1 if action == KONAMI[_konami_step] else (1 if action == KONAMI[0] else 0)
			if _konami_step == KONAMI.size():
				_konami_step = 0
				Achievements.konami()
			return


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Captura del mapa en duotono negro y rojo.
	if ResourceLoader.exists(BACKGROUND):
		var picture := TextureRect.new()
		picture.name = "Background"
		picture.texture = load(BACKGROUND)
		picture.set_anchors_preset(Control.PRESET_FULL_RECT)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(picture)
	# Franja de asfalto detrás del título, como un cartel de servidor de la época.
	var band := ColorRect.new()
	band.color = Color(ASPHALT, 0.82)
	band.anchor_right = 1.0
	band.anchor_top = 0.5
	band.anchor_bottom = 0.5
	band.offset_top = -110
	band.offset_bottom = 70
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	var line := ColorRect.new()
	line.color = SIGNAL_RED
	line.anchor_right = 1.0
	line.anchor_top = 0.5
	line.anchor_bottom = 0.5
	line.offset_top = 70
	line.offset_bottom = 74
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)


func _build_title() -> void:
	var box := VBoxContainer.new()
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = 64
	box.offset_top = -92
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	if ResourceLoader.exists(LOGO):
		var logo := TextureRect.new()
		logo.name = "Logo"
		logo.texture = load(LOGO)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		logo.custom_minimum_size = Vector2(560, 560.0 * logo.texture.get_height() / logo.texture.get_width())
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(logo)
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		box.add_child(row)
		for part in [["LARP", BONE], [".EXE", SIGNAL_RED]]:
			var label := Label.new()
			label.text = part[0]
			UiFonts.apply(label, UiFonts.TITLE)
			label.add_theme_font_size_override("font_size", 96)
			label.add_theme_color_override("font_color", part[1])
			row.add_child(label)
	var subtitle := Label.new()
	subtitle.text = "DEXGAR'S CLASSIC GUN GAME"
	UiFonts.apply(subtitle, UiFonts.HUD)
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", BONE.darkened(0.25))
	box.add_child(subtitle)

	var version := Label.new()
	version.name = "Version"
	version.text = "LARP.EXE v%s  //  ALPHA PRIVADA" % ProjectSettings.get_setting("application/config/version", "?")
	UiFonts.apply(version, UiFonts.CONSOLE)
	version.add_theme_font_size_override("font_size", 20)
	version.add_theme_color_override("font_color", BONE.darkened(0.45))
	version.offset_left = 16
	version.offset_top = 10
	add_child(version)
	_build_logos()


## Franja de abajo con los logos de motores y librerías que piden mostrarse
## (por ahora Godot, con el logo estilo Source de spzi; ver docs/CREDITOS.md).
func _build_logos() -> void:
	var strip := HBoxContainer.new()
	strip.name = "Logos"
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.offset_left = 24
	strip.offset_top = -84
	strip.offset_bottom = -16
	strip.add_theme_constant_override("separation", 24)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	for path in LOGOS:
		if not ResourceLoader.exists(path):
			continue
		var logo := TextureRect.new()
		logo.texture = load(path)
		logo.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size.y = 68
		logo.modulate = Color(1, 1, 1, 0.85)
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_child(logo)


func _build_window() -> void:
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	_window.add_child(layout)

	var title_bar := PanelContainer.new()
	title_bar.theme_type_variation = "TitleBar"
	layout.add_child(title_bar)
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = "Conectar - LARP.EXE"
	title_bar.add_child(title)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	var margin := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	margin.add_child(body)
	layout.add_child(margin)

	var player := _group(body, "Jugador")
	_name = _field(player, "Nombre", Settings.player_name, "Jugador")
	_name.max_length = Settings.MAX_NAME_LENGTH
	_name.text_changed.connect(func(_t: String) -> void: _save_name())
	_name.focus_exited.connect(func() -> void: _name.text = Settings.player_name)

	# Bots al practicar y su dificultad (también la de los bots del servidor).
	var practice_items := [["Sin bots", 0], ["1 bot", 1]]
	for n in range(2, Network.MAX_PLAYERS):
		practice_items.append(["%d bots" % n, n])
	var difficulty_items := []
	for i in BotBrain.DIFFICULTY_NAMES.size():
		difficulty_items.append([BotBrain.DIFFICULTY_NAMES[i], i])
	_picker_row(player, "Bots", [["PracticeBots", practice_items, Settings.practice_bots, "practice_bots", "Bots al practicar"],
		["BotDifficulty", difficulty_items, Settings.bot_level, "bot_level", "Nivel de los bots (también los del servidor). Al azar: cada bot sale noob, normal o pro."]])

	var host := _group(body, "Crear servidor")
	_port = _field(host, "Puerto", str(Settings.host_port), str(Network.DEFAULT_PORT))
	_port.max_length = 5
	_port.custom_minimum_size.x = 64
	_port.size_flags_horizontal = Control.SIZE_FILL
	# Bots (D-043): el servidor se rellena con bots hasta ese número de jugadores.
	var fill_items := [["Sin bots", 0]]
	for n in range(2, Network.MAX_PLAYERS + 1):
		fill_items.append(["Rellenar hasta %d" % n, n])
	_add_pickers(_port.get_parent(), "Bots", [["HostBots", fill_items, Settings.host_bots, "host_bots",
		"El servidor se rellena con bots hasta ese número de jugadores. Cuando entra alguien, sale un bot."]])
	# Modo y mapa en la misma fila, para que la ventana quepa en 720 px.
	_mode = _mode_picker(host)
	_map = _map_picker(_mode.get_parent())
	_host_button = _button(host, "Crear servidor", _on_host_pressed)

	var join := _group(body, "Unirse a un servidor")
	_address = _field(join, "Dirección", Settings.last_address, "192.168.1.20 o algo.playit.gg:12345")
	_address.text_submitted.connect(func(_t: String) -> void: _on_join_pressed())
	_join_button = _button(join, "Unirse", _on_join_pressed)

	var status_box := PanelContainer.new()
	status_box.theme_type_variation = "Sunken"
	body.add_child(status_box)
	_status = Label.new()
	_status.name = "Status"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(240, 0)
	_status.text = "Listo."
	status_box.add_child(_status)

	body.add_child(HSeparator.new())
	var buttons := GridContainer.new()
	buttons.name = "Buttons"
	buttons.columns = 3
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 6)
	body.add_child(buttons)
	for button in [
		_button(buttons, "Practicar", _on_practice_pressed),
		_button(buttons, "2 jugadores", _on_split_pressed),
		_button(buttons, "Logros", func() -> void: _achievements.open()),
		_button(buttons, "Créditos", func() -> void: _credits.open()),
		_button(buttons, "Opciones", func() -> void: _options.open()),
		_button(buttons, "Salir", func() -> void: get_tree().quit()),
	]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _group(parent: Control, text: String) -> VBoxContainer:
	var heading := Label.new()
	heading.text = text
	parent.add_child(heading)
	var frame := PanelContainer.new()
	frame.theme_type_variation = "GroupBox"
	parent.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	frame.add_child(box)
	return box


## Lista de modos de juego para el servidor (D-037), con el último elegido.
func _mode_picker(parent: Control) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var label := Label.new()
	label.text = "Modo"
	label.custom_minimum_size.x = 56
	row.add_child(label)
	var picker := OptionButton.new()
	picker.name = "Mode"
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id: StringName in GameModes.ids():
		var rules := GameModes.info(id)
		picker.add_item("%s (%d-%d)" % [rules.name, rules.min_players, rules.max_players])
		picker.set_item_metadata(picker.item_count - 1, id)
		picker.set_item_tooltip(picker.item_count - 1, rules.description)
		if String(id) == Settings.host_mode:
			picker.select(picker.item_count - 1)
	picker.item_selected.connect(func(index: int) -> void:
		Settings.set_value("host_mode", String(picker.get_item_metadata(index)))
		_fill_maps())
	row.add_child(picker)
	return picker


## Una fila con una etiqueta y una o más listas. Cada lista es
## [nombre, [[texto, valor], ...], valor elegido, opción de Settings que guarda].
func _picker_row(parent: Control, text: String, pickers: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 56
	row.add_child(label)
	_add_pickers(row, "", pickers)


## Agrega listas (y una etiqueta si `text` no está vacío) a una fila que ya existe.
func _add_pickers(row: Control, text: String, pickers: Array) -> void:
	if text != "":
		var label := Label.new()
		label.text = text
		row.add_child(label)
	for spec: Array in pickers:
		var picker := OptionButton.new()
		picker.name = spec[0]
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for item: Array in spec[1]:
			picker.add_item(item[0])
			picker.set_item_metadata(picker.item_count - 1, item[1])
			if item[1] == spec[2]:
				picker.select(picker.item_count - 1)
		if spec.size() > 4:
			picker.tooltip_text = spec[4]
		var key: String = spec[3]
		picker.item_selected.connect(func(index: int) -> void:
			Settings.set_value(key, int(picker.get_item_metadata(index))))
		row.add_child(picker)


func selected_mode() -> StringName:
	return _mode.get_item_metadata(maxi(_mode.selected, 0))


## Mapas del modo elegido (D-040), con el último elegido si el modo lo permite.
## Va en la fila del modo.
func _map_picker(row: Control) -> OptionButton:
	var picker := OptionButton.new()
	picker.name = "Map"
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.item_selected.connect(func(index: int) -> void:
		Settings.set_value("host_map", String(picker.get_item_metadata(index))))
	row.add_child(picker)
	_map = picker
	_fill_maps()
	return picker


func _fill_maps() -> void:
	if _map == null:
		return
	_map.clear()
	for map: String in GameModes.maps_for(selected_mode()):
		_map.add_item(map)
		_map.set_item_metadata(_map.item_count - 1, map)
		if map == Settings.host_map:
			_map.select(_map.item_count - 1)


func selected_map() -> String:
	return _map.get_item_metadata(maxi(_map.selected, 0)) if _map.item_count > 0 else ""


func _field(parent: Control, text: String, value: String, placeholder: String) -> LineEdit:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 56
	row.add_child(label)
	var edit := LineEdit.new()
	edit.text = value
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.custom_minimum_size.x = 170
	row.add_child(edit)
	return edit


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(func() -> void: Sfx.play(self, "ui_click", -4.0, 0.0))
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _place_window() -> void:
	var view := get_viewport_rect().size
	var size := _window.size * UI_SCALE
	_window.position = Vector2(view.x - size.x - 48, (view.y - size.y) / 2.0).round()


func _save_name() -> void:
	var clean := Settings.clean_name(_name.text)
	if clean != Settings.player_name:
		Settings.set_value("player_name", clean)


func _set_busy(busy: bool, text: String) -> void:
	_busy = busy
	_host_button.disabled = busy
	_join_button.disabled = busy
	_status.text = text


# --- Acciones ----------------------------------------------------------------

func _on_host_pressed() -> void:
	if _busy:
		return
	_save_name()
	var port_text := _port.text.strip_edges()
	var port := Network.DEFAULT_PORT if port_text.is_empty() else (port_text.to_int() if port_text.is_valid_int() else -1)
	var error := Network.host(port, selected_mode(), selected_map(), Settings.host_bots, Settings.bot_level)
	if not error.is_empty():
		_status.text = error
		return
	Settings.set_value("host_port", port)


func _on_join_pressed() -> void:
	if _busy:
		return
	_save_name()
	var text := _address.text.strip_edges()
	var error := Network.join(text)
	if not error.is_empty():
		_status.text = error
		return
	Settings.set_value("last_address", text)
	_set_busy(true, "Conectando con %s…" % Network.address)


func _on_practice_pressed() -> void:
	_save_name()
	Network.leave(false)
	get_tree().change_scene_to_file(Network.map_path())


## Pantalla dividida en este PC: jugador 1 con teclado y ratón, jugador 2 con mando.
func _on_split_pressed() -> void:
	_save_name()
	Network.leave(false)
	get_tree().change_scene_to_file(SPLIT_SCREEN)


func _on_hosted() -> void:
	_status.text = "Servidor abierto. Cargando el mapa…"
	get_tree().change_scene_to_file.call_deferred(Network.map_path())


func _on_joined() -> void:
	_status.text = "Conectado. Cargando el mapa…"
	get_tree().change_scene_to_file.call_deferred(Network.map_path())


func _on_join_failed(reason: String) -> void:
	_set_busy(false, reason)
