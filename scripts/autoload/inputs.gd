extends Node
## Registra los controles del juego al arrancar.
## Se usan teclas físicas, así que funcionan igual en teclados QWERTY, AZERTY o en español.

const ACTIONS := {
	"move_forward": [KEY_W],
	"move_back": [KEY_S],
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"jump": [KEY_SPACE],
	"crouch": [KEY_CTRL, KEY_C],
	"sprint": [KEY_SHIFT],
	"noclip": [KEY_V],
	"respawn": [KEY_R],
	"toggle_mouse": [KEY_ESCAPE],
	"toggle_help": [KEY_F1],
	"toggle_post": [KEY_F2],
}


func _enter_tree() -> void:
	for action: String in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in ACTIONS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
