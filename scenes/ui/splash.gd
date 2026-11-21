extends Control
## Pantalla de arranque: video "Powered by Godot" estilo Half-Life 2 (enderprism,
## logo de spzi). Es PROVISIONAL: su música es un remix de un tema de Half-Life
## (ver docs/CREDITOS.md). Cualquier tecla, clic o botón la salta.

const VIDEO := "res://assets/video/splash_godot_hl2.ogv"
## Escena que se abre al terminar el video.
@export_file("*.tscn") var next_scene := "res://scenes/maps/test_map.tscn"

var _done := false


func _ready() -> void:
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var stream: VideoStream = load(VIDEO) if ResourceLoader.exists(VIDEO) else null
	if stream == null:
		_finish.call_deferred()
		return
	var player := VideoStreamPlayer.new()
	player.stream = stream
	player.expand = true
	player.set_anchors_preset(Control.PRESET_FULL_RECT)
	player.finished.connect(_finish)
	add_child(player)
	player.play()


func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	get_tree().change_scene_to_file(next_scene)
