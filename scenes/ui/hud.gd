extends CanvasLayer
## Interfaz mínima: mira, velocímetro, ayuda de controles y filtro retro.

const HELP_TEXT := """WASD  moverse
ESPACIO  saltar
SHIFT  correr
CTRL / C  agacharse
V  noclip (volar)
R  reaparecer
ESC  menú de pausa y opciones
F1  mostrar u ocultar ayuda
F2  filtro retro"""

var _player: Player
var _speed_label: Label
var _status_label: Label
var _help_label: Label
var _post: ColorRect
var _version := str(ProjectSettings.get_setting("application/config/version", "dev"))


func _ready() -> void:
	_post = ColorRect.new()
	_post.name = "RetroPost"
	_post.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/retro_post.gdshader")
	_post.material = material
	add_child(_post)

	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.position -= Vector2(20, 20)
	crosshair.size = Vector2(40, 40)
	_style(crosshair, 22, Color(1, 1, 1, 0.85))
	add_child(crosshair)

	_speed_label = Label.new()
	_speed_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_label.size = Vector2(320, 40)
	_speed_label.position = Vector2(-160, -64)
	_style(_speed_label, 20, Color(1.0, 0.85, 0.2))
	add_child(_speed_label)

	_status_label = Label.new()
	_status_label.position = Vector2(16, 12)
	_style(_status_label, 16, Color(0.95, 0.2, 0.2))
	add_child(_status_label)

	_help_label = Label.new()
	_help_label.text = HELP_TEXT
	_help_label.position = Vector2(16, 40)
	_style(_help_label, 14, Color(0.9, 0.9, 0.9, 0.8))
	add_child(_help_label)

	var pause_menu := PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	Settings.changed.connect(_apply_settings)
	_apply_settings()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_help"):
		_help_label.visible = not _help_label.visible
	elif event.is_action_pressed("toggle_post"):
		Settings.set_value("retro_filter", not Settings.retro_filter)


func _apply_settings() -> void:
	_post.visible = Settings.retro_filter


func _process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Player
		if _player == null:
			return
	var speed := _player.get_horizontal_speed()
	_speed_label.text = "%d u/s   %.1f m/s" % [roundi(speed * Player.UNITS_PER_METER), speed]
	var flags: PackedStringArray = ["LARP.EXE v%s  //  %d FPS" % [_version, Engine.get_frames_per_second()]]
	if _player.noclip:
		flags.append("NOCLIP")
	if _player.is_crouching:
		flags.append("AGACHADO")
	_status_label.text = "  ".join(flags)


func _style(label: Label, size: int, color: Color) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
