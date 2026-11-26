class_name PauseMenu
extends CanvasLayer
## Menú de pausa con opciones (ESC). No detiene el juego, porque en red el mundo
## sigue corriendo; solo suelta el ratón y bloquea el control del jugador.

## Píxeles de pantalla por píxel de la interfaz.
const UI_SCALE := 2.0

var _window: PanelContainer
var _sensitivity: HSlider
var _sensitivity_value: Label
var _fov: HSlider
var _fov_value: Label
var _volume: HSlider
var _volume_value: Label
var _shadow_buttons: Array[CheckBox] = []
var _ssao: CheckBox
var _joy_sens: HSlider
var _joy_sens_value: Label
var _joy_invert: CheckBox
var _vibration: CheckBox
var _retro: CheckBox
var _continue: Button
var _to_menu: Button
var _syncing := false


func _ready() -> void:
	layer = 10
	RetroTheme.apply_cursors()

	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.theme = RetroTheme.build(11)
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	_window = PanelContainer.new()
	_window.name = "Window"
	_window.scale = Vector2(UI_SCALE, UI_SCALE)
	_window.custom_minimum_size = Vector2(250, 0)
	root.add_child(_window)
	_build_window()

	root.resized.connect(_center_window)
	_window.resized.connect(_center_window)
	Settings.changed.connect(_sync_from_settings)
	_sync_from_settings()
	close()


func _input(event: InputEvent) -> void:
	# Círculo (B en Xbox) cierra el menú, como en consola. Va en _input para
	# que el botón con el foco no se lo quede.
	var joy := event as InputEventJoypadButton
	if visible and joy != null and joy.pressed and joy.button_index == JOY_BUTTON_B:
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func open() -> void:
	visible = true
	Settings.menu_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_sync_from_settings()
	# En el menú principal no hay partida de la que salir.
	_to_menu.visible = _in_game()
	_continue.text = "Continuar" if _in_game() else "Cerrar"
	_center_window.call_deferred()
	_continue.grab_focus.call_deferred()


func close() -> void:
	visible = false
	Settings.menu_open = false
	if _in_game() and not Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _in_game() -> bool:
	return is_inside_tree() and get_tree().get_first_node_in_group("player") != null


func _build_window() -> void:
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	_window.add_child(layout)

	# Barra de título.
	var title_bar := PanelContainer.new()
	title_bar.theme_type_variation = "TitleBar"
	layout.add_child(title_bar)
	var title_row := HBoxContainer.new()
	title_bar.add_child(title_row)
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = "Opciones - LARP.EXE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var close_button := Button.new()
	close_button.icon = RetroTheme.icon(3)
	close_button.tooltip_text = "Cerrar"
	close_button.theme_type_variation = "SmallButton"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	_pointer(close_button)
	title_row.add_child(close_button)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	var body_margin := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		body_margin.add_theme_constant_override("margin_" + side, 6)
	body_margin.add_child(body)
	layout.add_child(body_margin)

	# Ratón y vista.
	var mouse := _group(body, "Ratón, vista y sonido")
	var sens := _slider_row(mouse, "Sensibilidad", 0.2, 10.0, 0.1)
	_sensitivity = sens[0]
	_sensitivity_value = sens[1]
	_sensitivity.value_changed.connect(func(v: float) -> void: _change("sensitivity", v))

	var fov := _slider_row(mouse, "Campo de visión", 60.0, 110.0, 1.0)
	_fov = fov[0]
	_fov_value = fov[1]
	_fov.value_changed.connect(func(v: float) -> void: _change("fov", v))

	var vol := _slider_row(mouse, "Volumen", 0.0, 1.0, 0.05)
	_volume = vol[0]
	_volume_value = vol[1]
	_volume.value_changed.connect(func(v: float) -> void: _change("volume", v))

	# Mando.
	var pad := _group(body, "Mando")
	var joy := _slider_row(pad, "Sensibilidad", 0.2, 3.0, 0.1)
	_joy_sens = joy[0]
	_joy_sens_value = joy[1]
	_joy_sens.value_changed.connect(func(v: float) -> void: _change("joy_sensitivity", v))
	_joy_invert = _check(pad, "Invertir vista vertical", "joy_invert_y")
	_vibration = _check(pad, "Vibración", "vibration")

	# Gráficos.
	var gfx := _group(body, "Gráficos")
	var shadow_row := HBoxContainer.new()
	shadow_row.add_theme_constant_override("separation", 8)
	gfx.add_child(shadow_row)
	var shadow_label := Label.new()
	shadow_label.text = "Sombras:"
	shadow_label.custom_minimum_size.x = 52
	shadow_row.add_child(shadow_label)
	var group := ButtonGroup.new()
	for i in 3:
		var radio := CheckBox.new()
		radio.text = ["Apagadas", "Bajas", "Altas"][i]
		radio.button_group = group
		radio.toggled.connect(func(on: bool) -> void:
			if on:
				_change("shadows", i))
		_pointer(radio)
		shadow_row.add_child(radio)
		_shadow_buttons.append(radio)
	_ssao = _check(gfx, "Oclusión ambiental (SSAO)", "ssao")
	_retro = _check(gfx, "Filtro retro (F2)", "retro_filter")

	var hint := Label.new()
	hint.text = "Una GTX 1050 Ti va mejor con sombras bajas y sin SSAO."
	hint.add_theme_color_override("font_color", RetroTheme.TEXT_DISABLED)
	hint.add_theme_font_size_override("font_size", 9)
	body.add_child(hint)

	body.add_child(HSeparator.new())

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	body.add_child(buttons)
	_continue = _button(buttons, "Continuar", close)
	_button(buttons, "Restablecer", Settings.reset_to_defaults)
	_to_menu = _button(buttons, "Menú principal", func() -> void:
		close()
		Network.leave(true))
	_button(buttons, "Salir", func() -> void:
		Network.leave(false)
		get_tree().quit())


func _group(parent: Control, title: String) -> VBoxContainer:
	var heading := Label.new()
	heading.text = title
	heading.add_theme_constant_override("line_spacing", 0)
	parent.add_child(heading)
	var frame := PanelContainer.new()
	frame.theme_type_variation = "GroupBox"
	parent.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	frame.add_child(box)
	return box


func _slider_row(parent: Control, text: String, min_value: float, max_value: float, step: float) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 92
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pointer(slider)
	row.add_child(slider)
	var value_box := PanelContainer.new()
	value_box.theme_type_variation = "Sunken"
	row.add_child(value_box)
	var value := Label.new()
	value.custom_minimum_size.x = 26
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_box.add_child(value)
	return [slider, value]


func _check(parent: Control, text: String, key: String) -> CheckBox:
	var box := CheckBox.new()
	box.text = text
	box.toggled.connect(func(on: bool) -> void: _change(key, on))
	_pointer(box)
	parent.add_child(box)
	return box


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func() -> void: Sfx.play(self, "ui_click", -4.0, 0.0))
	button.pressed.connect(action)
	_pointer(button)
	parent.add_child(button)
	return button


func _pointer(control: Control) -> void:
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _change(key: String, value: Variant) -> void:
	if not _syncing:
		if value is bool or value is int:
			Sfx.play(self, "ui_click", -4.0, 0.0)
		Settings.set_value(key, value)


func _sync_from_settings() -> void:
	if _sensitivity == null:
		return
	_syncing = true
	_sensitivity.value = Settings.sensitivity
	_sensitivity_value.text = "%.1f" % Settings.sensitivity
	_fov.value = Settings.fov
	_fov_value.text = "%d°" % roundi(Settings.fov)
	_volume.value = Settings.volume
	_volume_value.text = "%d%%" % roundi(Settings.volume * 100.0)
	_shadow_buttons[Settings.shadows].button_pressed = true
	_ssao.button_pressed = Settings.ssao
	_retro.button_pressed = Settings.retro_filter
	_joy_sens.value = Settings.joy_sensitivity
	_joy_sens_value.text = "%.1f" % Settings.joy_sensitivity
	_joy_invert.button_pressed = Settings.joy_invert_y
	_vibration.button_pressed = Settings.vibration
	_syncing = false


func _center_window() -> void:
	if _window == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	_window.position = ((viewport_size - _window.size * UI_SCALE) / 2.0).round()
