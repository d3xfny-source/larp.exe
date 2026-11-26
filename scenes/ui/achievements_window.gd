class_name AchievementsWindow
extends Control
## Ventana de logros del menú principal: cuáles tienes, cuándo los conseguiste
## y cuánto te falta para el resto. Los ocultos se ven como "???" hasta tenerlos.

signal closed

const UI_SCALE := 1.5

var _window: PanelContainer
var _summary: Label
var _rows: VBoxContainer
var _close: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	theme = RetroTheme.build(11)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_window = PanelContainer.new()
	_window.name = "Window"
	_window.scale = Vector2(UI_SCALE, UI_SCALE)
	add_child(_window)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	_window.add_child(layout)
	var bar := PanelContainer.new()
	bar.theme_type_variation = "TitleBar"
	layout.add_child(bar)
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = "Logros - LARP.EXE"
	bar.add_child(title)

	var margin := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	layout.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	margin.add_child(body)
	_summary = Label.new()
	_summary.name = "Summary"
	body.add_child(_summary)

	var frame := PanelContainer.new()
	frame.theme_type_variation = "Sunken"
	body.add_child(frame)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(330, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 5)
	scroll.add_child(_rows)

	var note := Label.new()
	note.text = "Se guardan en este PC. Solo cuentan las partidas de Gun Game."
	note.add_theme_color_override("font_color", RetroTheme.TEXT_DISABLED)
	note.add_theme_font_size_override("font_size", 9)
	body.add_child(note)
	_close = Button.new()
	_close.text = "Cerrar"
	_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close.pressed.connect(close)
	body.add_child(_close)

	resized.connect(_center)
	_window.resized.connect(_center)
	Achievements.stats_changed.connect(_refresh)


func _exit_tree() -> void:
	if Achievements.stats_changed.is_connected(_refresh):
		Achievements.stats_changed.disconnect(_refresh)


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_menu")):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	_refresh()
	visible = true
	_center.call_deferred()
	_close.grab_focus.call_deferred()


func close() -> void:
	visible = false
	closed.emit()



func _refresh() -> void:
	for child in _rows.get_children():
		child.queue_free()
	_summary.text = "%d de %d logros conseguidos" % [Achievements.unlocked_count(), Achievements.list.size()]
	var in_specials := false
	for achievement in Achievements.list:
		if achievement.get("special", false) and not in_specials:
			in_specials = true
			var heading := Label.new()
			heading.text = "Especiales"
			heading.add_theme_color_override("font_color", RetroTheme.TITLE_BLUE)
			_rows.add_child(HSeparator.new())
			_rows.add_child(heading)
		_rows.add_child(_row(achievement))


func _row(achievement: Dictionary) -> Control:
	var have := Achievements.is_unlocked(achievement.id)
	var secret: bool = achievement.hidden and not have
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var mark := TextureRect.new()
	mark.texture = RetroTheme.icon(4) if have else null
	mark.custom_minimum_size = Vector2(12, 12)
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(mark)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)
	var name_label := Label.new()
	name_label.text = "???" if secret else achievement.name
	if not have:
		name_label.add_theme_color_override("font_color", Color8(64, 64, 64))
	text.add_child(name_label)
	var description := Label.new()
	description.text = "Logro oculto." if secret else achievement.description
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 9)
	description.add_theme_color_override("font_color", Color8(96, 96, 96))
	text.add_child(description)
	var state := Label.new()
	state.custom_minimum_size.x = 70
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	state.add_theme_font_size_override("font_size", 9)
	if have:
		state.text = String(Achievements.done[achievement.id]).get_slice(" ", 0)
	elif secret or achievement.goal <= 1:
		state.text = ""
	else:
		state.text = "%d / %d" % [mini(Achievements.get_stat(achievement.stat), achievement.goal), achievement.goal]
	row.add_child(state)
	return row


func _center() -> void:
	var view := get_viewport_rect().size
	_window.position = ((view - _window.size * UI_SCALE) / 2.0).round()
