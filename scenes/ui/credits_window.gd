class_name CreditsWindow
extends Control
## Ventana de créditos del menú principal: el equipo, los assets de terceros
## (leídos de docs/CREDITOS.md; Godot no exporta docs/, así que
## tools/build/exportar.sh lo copia a data/creditos/ antes de exportar) y los avisos
## de licencia de Godot y sus librerías, que su licencia MIT pide incluir al
## repartir el juego (D-036).

signal closed

const UI_SCALE := 1.5
## Dónde buscar CREDITOS.md: la copia del juego exportado y, en el editor, docs/.
const CREDITS_FILES := ["res://data/creditos/CREDITOS.md", "res://docs/CREDITOS.md"]
## Secciones de CREDITOS.md que se muestran (las de assets que no están en el
## juego no se muestran).
const SECTIONS := ["Equipo", "Assets de terceros", "Herramientas y motor"]

var _window: PanelContainer
var _text: RichTextLabel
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
	title.text = "Créditos y licencias - LARP.EXE"
	bar.add_child(title)

	var margin := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	layout.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	margin.add_child(body)
	var frame := PanelContainer.new()
	frame.theme_type_variation = "Sunken"
	body.add_child(frame)
	_text = RichTextLabel.new()
	_text.name = "Text"
	_text.custom_minimum_size = Vector2(380, 280)
	_text.bbcode_enabled = true
	_text.scroll_active = true
	_text.selection_enabled = true
	_text.focus_mode = Control.FOCUS_ALL
	_text.add_theme_font_size_override("normal_font_size", 9)
	_text.add_theme_font_size_override("bold_font_size", 10)
	_text.add_theme_color_override("default_color", Color8(32, 32, 32))
	frame.add_child(_text)
	_close = Button.new()
	_close.text = "Cerrar"
	_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close.pressed.connect(close)
	body.add_child(_close)

	resized.connect(_center)
	_window.resized.connect(_center)


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_menu")):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	if _text.text.is_empty():
		_text.text = build_text()
	visible = true
	_center.call_deferred()
	_close.grab_focus.call_deferred()


func close() -> void:
	visible = false
	closed.emit()


## Todo el texto de la ventana, en BBCode.
static func build_text() -> String:
	var parts := PackedStringArray()
	parts.append("[b]LARP.EXE %s[/b]" % ProjectSettings.get_setting("application/config/version", "dev"))
	for section: String in SECTIONS:
		var rows := credit_rows(section)
		var raw_rows := credit_rows(section, true)
		if rows.is_empty():
			continue
		parts.append("\n[b]%s[/b]" % section)
		for i in rows.size():
			var row: PackedStringArray = rows[i]
			var shown := row.slice(0, 2)
			# La tabla de herramientas ya tiene la licencia en la segunda columna.
			if row.size() > 2 and section == "Assets de terceros":
				shown.append(short_license(row[2]))
			parts.append(_escape(" - ".join(shown)))
			# El texto de crédito que pide el autor, tal cual ("Sí: "...").
			if row.size() > 3 and section == "Assets de terceros" and row[3].begins_with("Sí"):
				var quotes := required_credits(row[3])
				# Sin texto pedido, se muestran los enlaces (por ejemplo, el perfil del autor).
				if quotes.is_empty() and raw_rows[i].size() > 5:
					quotes = links(raw_rows[i][5])
				for quote in quotes:
					parts.append(_escape("    " + quote))
	parts.append("\n[b]Godot Engine[/b]")
	parts.append("Este juego usa Godot Engine, disponible bajo esta licencia:")
	parts.append(_escape(Engine.get_license_text()))
	parts.append("\n[b]Partes de Godot y sus licencias[/b]")
	for component: Dictionary in Engine.get_copyright_info():
		for part: Dictionary in component.parts:
			parts.append(_escape("%s: %s (%s)" % [component.name, ", ".join(part.copyright), part.license]))
	parts.append("\n[b]Textos de las licencias[/b]")
	var licenses := Engine.get_license_info()
	for license_name: String in licenses:
		parts.append("\n" + _escape(license_name))
		parts.append(_escape(licenses[license_name]))
	return "\n".join(parts)


## Filas de una tabla de docs/CREDITOS.md (sin encabezado), con el formato
## Markdown quitado (o tal cual con `raw`). Vacío si no está la sección.
static func credit_rows(section: String, raw := false) -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	var text := ""
	for path: String in CREDITS_FILES:
		if FileAccess.file_exists(path):
			text = FileAccess.get_file_as_string(path)
			break
	var inside := false
	var header_seen := false
	for line in text.split("\n"):
		if line.begins_with("## "):
			inside = line.substr(3).strip_edges() == section
			header_seen = false
			continue
		if not inside or not line.begins_with("|"):
			continue
		if line.begins_with("| ---"):
			header_seen = true
			continue
		if not header_seen:
			continue
		var cells := PackedStringArray()
		for cell in line.trim_prefix("|").trim_suffix("|").split("|"):
			cells.append(cell.strip_edges() if raw else plain(cell))
		rows.append(cells)
	return rows


## Quita negritas, código y enlaces de Markdown: "[texto](url)" queda "texto".
static func plain(markdown: String) -> String:
	var regex := RegEx.create_from_string("\\[([^\\]]*)\\]\\([^)]*\\)")
	var text := regex.sub(markdown, "$1", true)
	return text.replace("**", "").replace("`", "").strip_edges()


## Los textos entre comillas de la columna "¿Exige crédito?".
static func required_credits(text: String) -> PackedStringArray:
	var found := PackedStringArray()
	var regex := RegEx.create_from_string("\"([^\"]+)\"")
	for match in regex.search_all(text):
		found.append(match.get_string(1))
	return found


## Los enlaces Markdown de una celda como "texto: url".
static func links(markdown: String) -> PackedStringArray:
	var found := PackedStringArray()
	var regex := RegEx.create_from_string("\\[([^\\]]*)\\]\\(([^)]*)\\)")
	for match in regex.search_all(markdown):
		found.append("%s: %s" % [match.get_string(1), match.get_string(2)])
	return found


## Solo el nombre de la licencia, sin las notas internas que siguen en
## CREDITOS.md (lo que va después de " (", ";", ". " o ",").
static func short_license(text: String) -> String:
	var cut := text.length()
	for mark in [" (", ";", ". ", ","]:
		var at := text.find(mark)
		if at > 0:
			cut = mini(cut, at)
	return text.left(cut).strip_edges()


static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


func _center() -> void:
	var view := get_viewport_rect().size
	_window.position = ((view - _window.size * UI_SCALE) / 2.0).round()
