extends Control
## TRAMPAS.EXE: menú externo de trucos de LARP.EXE (D-044).
##
## Es un programa aparte. Abre el juego con `-- --trucos` (botón de abajo) y se
## conecta a él por localhost; cada cambio se manda al instante. El juego solo
## cambia lo que pasa en este PC: los demás jugadores no ven ningún menú.
##
## Si cambias el puerto, el saludo o los nombres de las opciones, cámbialos
## también en scripts/autoload/cheat_bridge.gd (tests/test_cheats.gd lo revisa).

const PORT := 27961
const HELLO := "LARP-TRUCOS 1"
const RETRY_TIME := 1.5
const CONFIG_PATH := "user://trucos.cfg"
const GAME_NAMES := ["LARP.EXE.x86_64", "LARP.EXE.exe", "LARP.EXE"]

const RED := Color(0.85, 0.17, 0.17)
const DARK := Color(0.07, 0.07, 0.08)
const PANEL := Color(0.13, 0.13, 0.15)
const TEXT := Color(0.93, 0.92, 0.88)
const DIM := Color(0.6, 0.6, 0.62)

## Las secciones del menú: [título, [[opción, texto, tipo, mínimo, máximo, paso], ...]].
## Tipo: "check" o "slider".
const SECTIONS := [
	["VISIÓN", [
		["wallhack", "Wallhack (ver a todos a través de las paredes)", "check"],
	]],
	["PUNTERÍA", [
		["aimbot", "Aimbot", "check"],
		["aim_always", "Apuntar sin disparar (si no, solo al disparar)", "check"],
		["aim_head", "Apuntar a la cabeza (si no, al pecho)", "check"],
		["aim_fov", "Campo del aimbot (grados)", "slider", 5.0, 360.0, 1.0],
		["aim_smooth", "Suavizado (0 = salta de golpe)", "slider", 0.0, 0.98, 0.01],
		["triggerbot", "Triggerbot (dispara solo con la mira sobre alguien)", "check"],
	]],
	["ARMAS", [
		["no_reload", "Sin recarga (balas infinitas)", "check"],
		["no_recoil", "Sin retroceso ni dispersión", "check"],
		["rapid_fire", "Disparo rápido (hasta con armas de uno en uno)", "check"],
	]],
	["MOVIMIENTO", [
		["speed", "Velocidad (x)", "slider", 0.25, 6.0, 0.05],
		["jump", "Salto (x)", "slider", 0.25, 6.0, 0.05],
		["gravity", "Gravedad (x)", "slider", 0.05, 3.0, 0.05],
		["bhop", "Bunny hop con cualquier arma", "check"],
		["god", "Modo dios", "check"],
	]],
]

const ACTIONS := [
	["teleport", "Teletransportarme junto al enemigo más cercano"],
	["refill", "Llenar toda la munición"],
	["heal", "Curarme"],
	["noclip", "Noclip (volar) sí / no"],
]

var _client := StreamPeerTCP.new()
var _connected := false
var _greeted := false
var _buffer := ""
var _retry := 0.0
var _controls := {}
var _status: Label
var _info: Label
var _game_path: LineEdit
var _file_dialog: FileDialog


func _ready() -> void:
	get_window().title = "TRAMPAS.EXE"
	theme = _make_theme()
	_build_ui()
	_load_config()
	_connect()


func _process(delta: float) -> void:
	_client.poll()
	var status := _client.get_status()
	if status == StreamPeerTCP.STATUS_CONNECTED:
		if not _connected:
			_connected = true
			_greeted = false
			_buffer = ""
			_client.put_data((HELLO + "\n").to_utf8_buffer())
		var available := _client.get_available_bytes()
		if available > 0:
			_buffer += _client.get_utf8_string(available)
			while _buffer.contains("\n"):
				var cut := _buffer.find("\n")
				_on_line(_buffer.substr(0, cut).strip_edges())
				_buffer = _buffer.substr(cut + 1)
	elif status == StreamPeerTCP.STATUS_CONNECTING:
		pass
	else:
		if _connected:
			_connected = false
			_greeted = false
		_retry -= delta
		if _retry <= 0.0:
			_connect()
	_status.text = ("● CONECTADO AL JUEGO" if _greeted else "○ ESPERANDO AL JUEGO…  (ábrelo con el botón de abajo)")
	_status.add_theme_color_override("font_color", Color(0.3, 0.9, 0.4) if _greeted else RED)


func _connect() -> void:
	_retry = RETRY_TIME
	_client = StreamPeerTCP.new()
	_client.connect_to_host("127.0.0.1", PORT)


func _on_line(line: String) -> void:
	if not _greeted:
		_greeted = line == HELLO
		if _greeted:
			# Al conectar se manda lo que ya está marcado en el menú.
			_send({"set": _current_values()})
		return
	var message: Variant = JSON.parse_string(line)
	if not message is Dictionary:
		return
	var state: Dictionary = message.get("state", {})
	if state.is_empty():
		return
	_show_state(state)


func _show_state(state: Dictionary) -> void:
	var weapon: String = state.get("weapon", "")
	if state.get("in_game", false):
		_info.text = "En partida · arma: %s · enemigos vivos: %d%s" % [
			weapon if weapon != "" else "—", int(state.get("enemies", 0)),
			"\nLos logros no cuentan mientras haya trucos." if state.get("cheating", false) else ""]
	else:
		_info.text = "El juego está abierto, pero todavía no estás en un mapa."


func _send(message: Dictionary) -> void:
	if _greeted:
		_client.put_data((JSON.stringify(message) + "\n").to_utf8_buffer())


func _current_values() -> Dictionary:
	var values := {}
	for key: String in _controls:
		var control: Control = _controls[key]
		values[key] = control.button_pressed if control is CheckBox else (control as Slider).value
	return values


func _on_changed(key: String) -> void:
	var control: Control = _controls[key]
	var value: Variant = control.button_pressed if control is CheckBox else (control as Slider).value
	_send({"set": {key: value}})


func _turn_everything_off() -> void:
	for key: String in _controls:
		var control: Control = _controls[key]
		if control is CheckBox:
			(control as CheckBox).button_pressed = key == "aim_head"
		else:
			var slider := control as Slider
			slider.value = slider.get_meta(&"rest")


# --- Abrir el juego ---------------------------------------------------------------

func _launch_game() -> void:
	var path := _game_path.text.strip_edges()
	if path == "" or not FileAccess.file_exists(path):
		_info.text = "No encuentro el juego en esa ruta. Elige el archivo LARP.EXE con el botón «…»."
		return
	var pid := OS.create_process(path, ["--", "--trucos"])
	_info.text = "Abriendo el juego con trucos…" if pid > 0 else "No pude abrir el juego."
	_save_config()


func _load_config() -> void:
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	var saved: String = config.get_value("juego", "ruta", "")
	if saved == "" or not FileAccess.file_exists(saved):
		saved = ""
		var folder := OS.get_executable_path().get_base_dir()
		for name: String in GAME_NAMES:
			if FileAccess.file_exists(folder.path_join(name)):
				saved = folder.path_join(name)
				break
	_game_path.text = saved


func _save_config() -> void:
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("juego", "ruta", _game_path.text.strip_edges())
	config.save(CONFIG_PATH)


# --- Interfaz -----------------------------------------------------------------------

func _build_ui() -> void:
	var back := ColorRect.new()
	back.color = DARK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 12
	root.offset_top = 10
	root.offset_right = -12
	root.offset_bottom = -10
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var title := Label.new()
	title.text = "TRAMPAS.EXE"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", RED)
	root.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "trucos de LARP.EXE para trollear amigos · solo en tu PC"
	subtitle.add_theme_color_override("font_color", DIM)
	root.add_child(subtitle)
	_status = Label.new()
	root.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)

	for section: Array in SECTIONS:
		list.add_child(_header(section[0]))
		for entry: Array in section[1]:
			list.add_child(_make_option(entry))

	list.add_child(_header("ACCIONES"))
	for action: Array in ACTIONS:
		var button := Button.new()
		button.text = action[1]
		button.pressed.connect(func() -> void: _send({"do": action[0]}))
		list.add_child(button)
	var reset := Button.new()
	reset.text = "APAGAR TODOS LOS TRUCOS"
	reset.pressed.connect(_turn_everything_off)
	list.add_child(reset)

	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_color", DIM)
	root.add_child(_info)

	root.add_child(_header("JUEGO"))
	var row := HBoxContainer.new()
	_game_path = LineEdit.new()
	_game_path.placeholder_text = "Ruta de LARP.EXE.x86_64 (Linux) o LARP.EXE.exe (Windows)"
	_game_path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_game_path)
	var browse := Button.new()
	browse.text = "…"
	browse.pressed.connect(func() -> void: _file_dialog.popup_centered_ratio(0.7))
	row.add_child(browse)
	root.add_child(row)
	var launch := Button.new()
	launch.text = "ABRIR LARP.EXE CON TRUCOS"
	launch.pressed.connect(_launch_game)
	root.add_child(launch)

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.use_native_dialog = true
	_file_dialog.file_selected.connect(func(path: String) -> void: _game_path.text = path)
	add_child(_file_dialog)


func _header(text: String) -> Label:
	var label := Label.new()
	label.text = "— %s —" % text
	label.add_theme_color_override("font_color", RED)
	label.add_theme_font_size_override("font_size", 16)
	return label


func _make_option(entry: Array) -> Control:
	var key: String = entry[0]
	if entry[2] == "check":
		var box := CheckBox.new()
		box.text = entry[1]
		box.button_pressed = key == "aim_head"
		box.toggled.connect(func(_on: bool) -> void: _on_changed(key))
		_controls[key] = box
		return box
	var holder := VBoxContainer.new()
	var label := Label.new()
	label.text = entry[1]
	holder.add_child(label)
	var slider := HSlider.new()
	slider.min_value = entry[3]
	slider.max_value = entry[4]
	slider.step = entry[5]
	var rest := {"aim_fov": 70.0, "aim_smooth": 0.0, "speed": 1.0, "jump": 1.0, "gravity": 1.0}
	slider.value = rest[key]
	slider.set_meta(&"rest", rest[key])
	slider.custom_minimum_size = Vector2(0, 22)
	var shown := Label.new()
	shown.text = "%.2f" % slider.value
	shown.add_theme_color_override("font_color", DIM)
	slider.value_changed.connect(func(value: float) -> void:
		shown.text = "%.2f" % value
		_on_changed(key))
	var line := HBoxContainer.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(slider)
	line.add_child(shown)
	holder.add_child(line)
	_controls[key] = slider
	return holder


func _make_theme() -> Theme:
	var result := Theme.new()
	result.set_color("font_color", "Label", TEXT)
	result.set_color("font_color", "CheckBox", TEXT)
	result.set_color("font_color", "Button", TEXT)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = PANEL if state != "hover" else Color(0.2, 0.2, 0.23)
		if state == "pressed":
			style.bg_color = Color(0.4, 0.1, 0.1)
		style.border_color = RED if state != "normal" else Color(0.3, 0.3, 0.33)
		style.set_border_width_all(1)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 5
		style.content_margin_bottom = 5
		result.set_stylebox(state, "Button", style)
	var edit := StyleBoxFlat.new()
	edit.bg_color = Color(0.04, 0.04, 0.05)
	edit.border_color = Color(0.3, 0.3, 0.33)
	edit.set_border_width_all(1)
	edit.content_margin_left = 6
	result.set_stylebox("normal", "LineEdit", edit)
	result.set_color("font_color", "LineEdit", TEXT)
	return result
