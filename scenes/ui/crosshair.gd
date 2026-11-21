class_name Crosshair
extends Control
## Mira dinámica al estilo de la época: cuatro rayas que se abren con la
## dispersión del arma, y una X que marca los impactos (roja si mata).

const COLOR := Color(0.55, 1.0, 0.45, 0.9)
const OUTLINE := Color(0, 0, 0, 0.6)
const LINE_LENGTH := 7.0
const MIN_GAP := 3.0
const MAX_GAP := 60.0

## Separación actual de las rayas en píxeles.
var gap := MIN_GAP
## Con armas cuerpo a cuerpo solo se ve un punto.
var dot_only := false
var _hit_timer := 0.0
var _hit_kill := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Convierte una dispersión en grados a píxeles con el campo de visión actual.
func set_spread(spread_degrees: float, fov_degrees: float) -> void:
	var half_height := get_viewport_rect().size.y * 0.5
	var pixels := tan(deg_to_rad(spread_degrees * 0.5)) / tan(deg_to_rad(fov_degrees * 0.5)) * half_height
	gap = lerpf(gap, clampf(pixels + MIN_GAP, MIN_GAP, MAX_GAP), 0.4)
	queue_redraw()


func flash_hit(kill: bool) -> void:
	_hit_timer = 0.35 if kill else 0.2
	_hit_kill = kill
	queue_redraw()


func _process(delta: float) -> void:
	if _hit_timer > 0.0:
		_hit_timer = maxf(_hit_timer - delta, 0.0)
		queue_redraw()


func _draw() -> void:
	var c := (get_viewport_rect().size * 0.5).round()
	if dot_only:
		draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), OUTLINE)
		draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), COLOR)
	else:
		for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var a := c + dir * gap
			var b := c + dir * (gap + LINE_LENGTH)
			draw_line(a, b, OUTLINE, 4.0)
			draw_line(a, b, COLOR, 2.0)
	if _hit_timer > 0.0:
		var color := Color(1, 0.2, 0.15) if _hit_kill else Color(1, 1, 1)
		color.a = clampf(_hit_timer * 5.0, 0.0, 1.0)
		for dir: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			draw_line(c + dir * 6.0, c + dir * 13.0, color, 2.0)
