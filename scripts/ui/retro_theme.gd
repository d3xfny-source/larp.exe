class_name RetroTheme
extends RefCounted
## Tema de interfaz estilo Windows de los 2000 (texturas de Comp-3 Interactive)
## y cursores en pixel art (Aspecs Gaming).

const GUI := "res://assets/ui/retro_windows_gui/"
const CURSORS := "res://assets/ui/cursors/light/"

const FACE := Color8(212, 208, 200)
const TITLE_BLUE := Color8(0, 0, 128)
const TEXT := Color.BLACK
const TEXT_DISABLED := Color8(128, 128, 128)

## Los cursores vienen dibujados a 3 píxeles por punto; se dejan a este tamaño por punto.
const CURSOR_PIXEL_SCALE := 2


static func build(font_size := 14) -> Theme:
	var theme := Theme.new()
	theme.default_font_size = font_size
	theme.default_font = UiFonts.get_font(UiFonts.MENU)

	var button := _box("windows_button.png", 2, Vector4(8, 4, 8, 4))
	theme.set_stylebox("normal", "Button", button)
	theme.set_stylebox("hover", "Button", button)
	theme.set_stylebox("pressed", "Button", _box("windows_button_pressed.png", 2, Vector4(9, 5, 7, 3)))
	theme.set_stylebox("hover_pressed", "Button", _box("windows_button_pressed.png", 2, Vector4(9, 5, 7, 3)))
	theme.set_stylebox("disabled", "Button", _box("windows_button_inactive.png", 2, Vector4(8, 4, 8, 4)))
	theme.set_stylebox("focus", "Button", _box("windows_button_focus.png", 4, Vector4.ZERO))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, "Button", TEXT)
	theme.set_color("font_disabled_color", "Button", TEXT_DISABLED)

	theme.set_type_variation("SmallButton", "Button")
	theme.set_stylebox("normal", "SmallButton", _box("windows_button.png", 2, Vector4(3, 2, 3, 2)))
	theme.set_stylebox("hover", "SmallButton", _box("windows_button.png", 2, Vector4(3, 2, 3, 2)))
	theme.set_stylebox("pressed", "SmallButton", _box("windows_button_pressed.png", 2, Vector4(4, 3, 2, 1)))
	theme.set_stylebox("hover_pressed", "SmallButton", _box("windows_button_pressed.png", 2, Vector4(4, 3, 2, 1)))
	theme.set_stylebox("focus", "SmallButton", StyleBoxEmpty.new())

	for type in ["CheckBox", "Label"]:
		theme.set_color("font_color", type, TEXT)
	for state in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, "CheckBox", TEXT)
	theme.set_color("font_disabled_color", "CheckBox", TEXT_DISABLED)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 2
	empty.content_margin_top = 2
	empty.content_margin_bottom = 2
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		theme.set_stylebox(state, "CheckBox", empty)
	theme.set_icon("unchecked", "CheckBox", _tex("windows_toggle_active.png"))
	theme.set_icon("checked", "CheckBox", _tex("windows_toggle_selected.png"))
	theme.set_icon("unchecked_disabled", "CheckBox", _tex("windows_toggle_inactive.png"))
	theme.set_icon("checked_disabled", "CheckBox", _tex("windows_toggle_inactive.png"))
	theme.set_icon("radio_unchecked", "CheckBox", _tex("windows_ratio.png"))
	theme.set_icon("radio_checked", "CheckBox", _tex("windows_ratio_selected.png"))
	theme.set_icon("radio_unchecked_disabled", "CheckBox", _tex("windows_ratio_inactive.png"))
	theme.set_icon("radio_checked_disabled", "CheckBox", _tex("windows_ratio_inactive.png"))
	theme.set_constant("h_separation", "CheckBox", 6)

	var track := _box("windows_slider_background.png", 2, Vector4(2, 2, 2, 2))
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", track)
	theme.set_stylebox("grabber_area_highlight", "HSlider", track)
	theme.set_icon("grabber", "HSlider", _tex("windows_slider_handle.png"))
	theme.set_icon("grabber_highlight", "HSlider", _tex("windows_slider_handle.png"))
	theme.set_icon("grabber_disabled", "HSlider", _tex("windows_slider_handle.png"))
	theme.set_constant("center_grabber", "HSlider", 0)

	theme.set_stylebox("panel", "PanelContainer", _box("window_base.png", 3, Vector4(4, 4, 4, 4)))
	theme.set_type_variation("GroupBox", "PanelContainer")
	theme.set_stylebox("panel", "GroupBox", _box("windows_inner_frame.png", 2, Vector4(10, 10, 10, 10)))
	theme.set_type_variation("Sunken", "PanelContainer")
	theme.set_stylebox("panel", "Sunken", _box("windows_inner_frame_inverted.png", 2, Vector4(6, 3, 6, 3)))

	# Campos de texto: hundidos y blancos, como en Windows 98.
	var field := StyleBoxFlat.new()
	field.bg_color = Color.WHITE
	field.border_color = Color8(128, 128, 128)
	field.border_width_left = 1
	field.border_width_top = 1
	field.border_width_right = 1
	field.border_width_bottom = 1
	field.content_margin_left = 3
	field.content_margin_right = 3
	field.content_margin_top = 1
	field.content_margin_bottom = 1
	var field_focus := field.duplicate() as StyleBoxFlat
	field_focus.border_color = TITLE_BLUE
	theme.set_stylebox("normal", "LineEdit", field)
	theme.set_stylebox("focus", "LineEdit", field_focus)
	theme.set_stylebox("read_only", "LineEdit", field)
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", TEXT_DISABLED)
	theme.set_color("caret_color", "LineEdit", TEXT)
	theme.set_color("selection_color", "LineEdit", TITLE_BLUE)
	theme.set_color("font_selected_color", "LineEdit", Color.WHITE)

	var title := StyleBoxFlat.new()
	title.bg_color = TITLE_BLUE
	title.content_margin_left = 6
	title.content_margin_right = 3
	title.content_margin_top = 3
	title.content_margin_bottom = 3
	theme.set_type_variation("TitleBar", "PanelContainer")
	theme.set_stylebox("panel", "TitleBar", title)
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_color("font_color", "TitleLabel", Color.WHITE)

	var divider := StyleBoxLine.new()
	divider.color = Color8(128, 128, 128)
	divider.thickness = 1
	theme.set_stylebox("separator", "HSeparator", divider)
	return theme


## Icono de la tira de iconos del pack (0 flecha abajo, 1 arriba, 2 ayuda, 3 cerrar,
## 4 aceptar, 5 maximizar, 6 minimizar).
static func icon(index: int) -> Texture2D:
	var atlas := AtlasTexture.new()
	atlas.atlas = _tex("windows_icons.png")
	atlas.region = Rect2(index * 16, 0, 16, 16)
	return atlas


## Pone los cursores del pack en lugar de los del sistema.
static func apply_cursors() -> void:
	Input.set_custom_mouse_cursor(_cursor("arrows/arrow1.png"), Input.CURSOR_ARROW, Vector2.ZERO)
	var hand := _cursor("hands/hand1.png")
	Input.set_custom_mouse_cursor(hand, Input.CURSOR_POINTING_HAND, _first_opaque_pixel(hand.get_image()))
	Input.set_custom_mouse_cursor(_cursor("text/text1.png"), Input.CURSOR_IBEAM,
		Vector2(_cursor("text/text1.png").get_size() / 2))


static func _cursor(file: String) -> ImageTexture:
	var image: Image = (load(CURSORS + file) as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	# 3 px por punto -> 1 px por punto -> el tamaño elegido, sin mezclar colores.
	image.resize(image.get_width() / 3, image.get_height() / 3, Image.INTERPOLATE_NEAREST)
	image.resize(image.get_width() * CURSOR_PIXEL_SCALE, image.get_height() * CURSOR_PIXEL_SCALE, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)


## La punta del dedo: primer píxel visible de arriba abajo.
static func _first_opaque_pixel(image: Image) -> Vector2:
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.5:
				return Vector2(x + CURSOR_PIXEL_SCALE / 2, y)
	return Vector2.ZERO


static func _tex(file: String) -> Texture2D:
	return load(GUI + file)


static func _box(file: String, margin: int, content: Vector4) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = _tex(file)
	box.texture_margin_left = margin
	box.texture_margin_top = margin
	box.texture_margin_right = margin
	box.texture_margin_bottom = margin
	box.content_margin_left = content.x
	box.content_margin_top = content.y
	box.content_margin_right = content.z
	box.content_margin_bottom = content.w
	return box
