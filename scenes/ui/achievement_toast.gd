class_name AchievementToast
extends Control
## Aviso de "Logro desbloqueado" abajo a la derecha, estilo ventana de Windows
## retro. Si se consiguen varios a la vez, salen uno detrás de otro.

const UI_SCALE := 2.0
const SHOW_TIME := 4.0

var _queue: Array[Dictionary] = []
var _window: PanelContainer
var _name: Label
var _description: Label
var _timer := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	theme = RetroTheme.build(11)
	_window = PanelContainer.new()
	_window.name = "Window"
	_window.scale = Vector2(UI_SCALE, UI_SCALE)
	_window.custom_minimum_size = Vector2(170, 0)
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.visible = false
	add_child(_window)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 3)
	_window.add_child(layout)
	var bar := PanelContainer.new()
	bar.theme_type_variation = "TitleBar"
	layout.add_child(bar)
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = "Logro desbloqueado"
	bar.add_child(title)
	var margin := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 5)
	layout.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 1)
	margin.add_child(body)
	_name = Label.new()
	_name.name = "AchievementName"
	_name.add_theme_font_size_override("font_size", 13)
	body.add_child(_name)
	_description = Label.new()
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.custom_minimum_size.x = 160
	_description.add_theme_color_override("font_color", Color8(64, 64, 64))
	body.add_child(_description)
	Achievements.unlocked.connect(show_achievement)


func _exit_tree() -> void:
	if Achievements.unlocked.is_connected(show_achievement):
		Achievements.unlocked.disconnect(show_achievement)


func show_achievement(achievement: Dictionary) -> void:
	if achievement.get("id") == "bsod":
		var gag := BsodGag.new()
		gag.name = "BsodGag"
		add_child(gag)
	_queue.append(achievement)
	if not _window.visible:
		_next()


func is_showing() -> bool:
	return _window.visible


func _process(delta: float) -> void:
	if not _window.visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_window.visible = false
		if not _queue.is_empty():
			_next()


func _next() -> void:
	var achievement: Dictionary = _queue.pop_front()
	_name.text = achievement.name
	_description.text = achievement.description
	_window.visible = true
	_timer = SHOW_TIME
	Sfx.play(self, "level_up", -4.0, 0.0)
	_place.call_deferred()


func _place() -> void:
	var view := get_viewport_rect().size
	_window.position = (view - _window.size * UI_SCALE - Vector2(24, 120)).round()
