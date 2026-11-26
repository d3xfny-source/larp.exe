class_name BsodGag
extends CanvasLayer
## Chiste del logro "Pantalla azul de la muerte": la pantalla se pone azul un
## momento con una carita FELIZ y un texto falso de error. No bloquea el juego.

const SHOW_TIME := 2.2
const BLUE := Color("#0A3FA8")

var _time := SHOW_TIME


func _ready() -> void:
	layer = 50
	var bg := ColorRect.new()
	bg.name = "Blue"
	bg.color = BLUE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 140
	box.offset_top = 110
	box.offset_right = -140
	box.add_theme_constant_override("separation", 18)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(box)
	_line(box, ":)", UiFonts.MENU, 150)
	_line(box, "LARP.EXE se encontró con un problema y está muy feliz por ello.", UiFonts.MENU, 30)
	_line(box, "Recopilando tus muertes… 7 de 7 (100 % completado)", UiFonts.MENU, 24)
	_line(box, "Código de detención: TOO_MANY_RESPAWNS", UiFonts.CONSOLE, 26)


func _line(parent: Control, text: String, font: String, size: int) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiFonts.apply(label, font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	parent.add_child(label)


func _process(delta: float) -> void:
	_time -= delta
	if _time <= 0.0:
		queue_free()
