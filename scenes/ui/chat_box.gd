class_name ChatBox
extends VBoxContainer
## Chat de texto abajo a la izquierda (D-030). Y abre la línea para escribir,
## Enter manda y Esc cancela. Los mensajes se borran solos a los pocos
## segundos; mientras se escribe se ve todo el historial reciente.
## Sin red no se abre.

const MAX_LINES := 8
const LINE_TIME := 10.0
const NAME_COLOR := Color(0.95, 0.2, 0.2)
const TEXT_COLOR := Color(0.96, 0.94, 0.88)
const SYSTEM_COLOR := Color(1.0, 0.85, 0.2)

var is_typing := false

var _lines: VBoxContainer
var _line: LineEdit


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 16
	offset_right = 576
	offset_top = -330
	offset_bottom = -90
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)

	_lines = VBoxContainer.new()
	_lines.name = "Lines"
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.alignment = BoxContainer.ALIGNMENT_END
	_lines.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lines.add_theme_constant_override("separation", 2)
	add_child(_lines)

	_line = LineEdit.new()
	_line.name = "Input"
	_line.visible = false
	_line.max_length = Network.MAX_CHAT_LENGTH
	_line.placeholder_text = "Escribe y aprieta Enter (Esc cancela)"
	UiFonts.apply(_line, UiFonts.HUD)
	_line.add_theme_font_size_override("font_size", 17)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.7)
	style.border_color = NAME_COLOR
	style.set_border_width_all(1)
	style.content_margin_left = 8
	style.content_margin_right = 8
	_line.add_theme_stylebox_override("normal", style)
	_line.add_theme_stylebox_override("focus", style)
	_line.text_submitted.connect(_on_submitted)
	add_child(_line)

	Network.chat_received.connect(add_message)


func _input(event: InputEvent) -> void:
	# Mientras se escribe, Esc cierra el chat y no abre el menú de pausa.
	if is_typing and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_typing and event.is_action_pressed("chat") and not Settings.menu_open and Network.is_online():
		open()
		get_viewport().set_input_as_handled()


func open() -> void:
	is_typing = true
	Settings.menu_open = true
	_line.text = ""
	_line.visible = true
	_line.grab_focus.call_deferred()
	for line in _lines.get_children():
		line.modulate.a = 1.0


func close() -> void:
	is_typing = false
	Settings.menu_open = false
	_line.visible = false
	_line.release_focus()


func add_message(sender_id: int, sender_name: String, text: String) -> void:
	var line := RichTextLabel.new()
	line.bbcode_enabled = true
	line.fit_content = true
	line.scroll_active = false
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_override("normal_font", UiFonts.get_font(UiFonts.HUD))
	line.add_theme_font_override("bold_font", UiFonts.get_font(UiFonts.HUD_BOLD))
	line.add_theme_font_size_override("normal_font_size", 17)
	line.add_theme_font_size_override("bold_font_size", 17)
	line.add_theme_constant_override("outline_size", 4)
	line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	var safe_text := text.replace("[", "[lb]")
	if sender_id == 0:
		line.text = "[color=#%s]%s[/color]" % [SYSTEM_COLOR.to_html(false), safe_text]
	else:
		line.text = "[b][color=#%s]%s:[/color][/b] [color=#%s]%s[/color]" % [
			NAME_COLOR.to_html(false), sender_name.replace("[", "[lb]"), TEXT_COLOR.to_html(false), safe_text]
	line.set_meta("time_left", LINE_TIME)
	line.set_meta("plain", ("%s: %s" % [sender_name, text]) if sender_id != 0 else text)
	_lines.add_child(line)
	while _lines.get_child_count() > MAX_LINES:
		var old := _lines.get_child(0)
		_lines.remove_child(old)
		old.queue_free()


## Textos de los mensajes visibles, para las pruebas.
func get_lines() -> PackedStringArray:
	var result: PackedStringArray = []
	for line in _lines.get_children():
		result.append(line.get_meta("plain", ""))
	return result


func _process(delta: float) -> void:
	for line in _lines.get_children():
		var left: float = line.get_meta("time_left", 0.0) - delta
		line.set_meta("time_left", left)
		line.modulate.a = 1.0 if is_typing else clampf(left, 0.0, 1.0)


func _on_submitted(text: String) -> void:
	Network.send_chat(text)
	close()
