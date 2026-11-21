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
	"respawn": [KEY_K],
	"reload": [KEY_R],
	"weapon_1": [KEY_1],
	"weapon_2": [KEY_2],
	"weapon_3": [KEY_3],
	"weapon_4": [KEY_4],
	"weapon_5": [KEY_5],
	"weapon_6": [KEY_6],
	"weapon_7": [KEY_7],
	"weapon_8": [KEY_8],
	"weapon_9": [KEY_9],
	"weapon_10": [KEY_0],
	"weapon_last": [KEY_Q],
	"pause_menu": [KEY_ESCAPE],
	"toggle_help": [KEY_F1],
	"toggle_post": [KEY_F2],
	"toggle_gun_game": [KEY_F3],
}

const MOUSE_ACTIONS := {
	"fire": [MOUSE_BUTTON_LEFT],
	"alt_fire": [MOUSE_BUTTON_RIGHT],
	"weapon_next": [MOUSE_BUTTON_WHEEL_DOWN],
	"weapon_prev": [MOUSE_BUTTON_WHEEL_UP],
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
	for action: String in MOUSE_ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for button: MouseButton in MOUSE_ACTIONS[action]:
			var event := InputEventMouseButton.new()
			event.button_index = button
			InputMap.action_add_event(action, event)
