class_name AltarNotebook
extends Node3D
## Cuaderno abierto en el altar escondido de gg_india. De cerca y mirándolo,
## "usar" (E, o arriba en la cruceta) lo abre en pantalla para leer la
## oración; se cierra con "usar" de nuevo, con Esc o alejándose.
##
## El nodo va sobre el cuaderno, con +Z hacia quien lo lee.

## Distancia máxima desde los ojos (m).
const REACH := 2.0
## Qué tan centrado hay que mirarlo (coseno del ángulo).
const AIM := 0.85

const TEXT := """LA SANTA MUERTE
ESTÁ CONMIGO
COMO PODEROSA
GIGANTE
LOS ENEMIGOS
LOS MALOS AMIGOS
LOS QUE ME TIENEN
ENVIDIA
LOS QUE ME PERSIGUEN
TROPEZARÁN
Y NO PREVALECERÁN
SERÁN AVERGONZADOS
HASTA EN LA JUSTICIA
DIVINA"""

var _page: CanvasLayer


func is_open() -> bool:
	return _page != null


func _physics_process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if is_open():
		var far := camera == null or camera.global_position.distance_to(global_position) > REACH + 1.0
		if far or Input.is_action_just_pressed("use") or Input.is_action_just_pressed("ui_cancel"):
			close()
		return
	if Settings.menu_open or not Input.is_action_just_pressed("use"):
		return
	if camera != null and can_use_from(camera.global_position, -camera.global_basis.z):
		open()


## Si desde esos ojos, mirando hacia `forward`, se alcanza el cuaderno.
func can_use_from(eyes: Vector3, forward: Vector3) -> bool:
	var to := global_position - eyes
	if to.length() > REACH:
		return false
	return forward.normalized().dot(to.normalized()) >= AIM


func open() -> void:
	if is_open():
		return
	_page = CanvasLayer.new()
	_page.name = "NotebookPage"
	_page.layer = 40
	add_child(_page)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(dim)

	# Hoja de cuaderno: papel crema, renglones celestes y margen rojo.
	var paper := _Paper.new()
	paper.name = "Paper"
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(paper)
	paper.anchor_left = 0.5
	paper.anchor_top = 0.5
	paper.anchor_right = 0.5
	paper.anchor_bottom = 0.5
	paper.offset_left = -220
	paper.offset_right = 220
	paper.offset_top = -300
	paper.offset_bottom = 300

	var label := Label.new()
	label.name = "Text"
	label.text = TEXT
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(0.12, 0.12, 0.16))
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_constant_override("line_spacing", 7)
	UiFonts.apply(label, UiFonts.TITLE)
	label.position = Vector2(40, 52)
	label.size = Vector2(380, 520)
	paper.add_child(label)

	var hint := Label.new()
	hint.text = "E o Esc para cerrar"
	hint.add_theme_color_override("font_color", Color(0.9, 0.87, 0.8))
	hint.add_theme_font_size_override("font_size", 16)
	UiFonts.apply(hint, UiFonts.HUD)
	hint.position = Vector2(0, 612)
	hint.size = Vector2(440, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paper.add_child(hint)


func close() -> void:
	if _page != null:
		_page.queue_free()
		_page = null


## Dibuja el papel rayado detrás del texto.
class _Paper:
	extends Control

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.96, 0.94, 0.87))
		var y := 60.0
		while y < size.y - 10.0:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.55, 0.72, 0.88, 0.7), 1.0)
			y += 31.0
		draw_line(Vector2(34, 0), Vector2(34, size.y), Color(0.85, 0.3, 0.3, 0.8), 1.5)
		for i in 9:
			draw_circle(Vector2(12, 40 + i * 64), 5.0, Color(0.15, 0.15, 0.15))
