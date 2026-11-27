extends Node
## Registra los controles del juego al arrancar.
## Se usan teclas físicas, así que funcionan igual en teclados QWERTY, AZERTY o en español.
##
## Mando: cualquier mando que Godot reconozca (DualSense de PS5, DualShock 4,
## Xbox…). Los botones usan la posición estándar de Godot/SDL, así que en un
## DualSense A = Cruz, B = Círculo, X = Cuadrado e Y = Triángulo.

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
	"use": [KEY_E],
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
	"third_person": [KEY_F5],
	"chat": [KEY_Y],
	"player_list": [KEY_TAB],
}

const MOUSE_ACTIONS := {
	"fire": [MOUSE_BUTTON_LEFT],
	"alt_fire": [MOUSE_BUTTON_RIGHT],
	"weapon_next": [MOUSE_BUTTON_WHEEL_DOWN],
	"weapon_prev": [MOUSE_BUTTON_WHEEL_UP],
}


## Botones del mando (nombres de PlayStation entre paréntesis).
const JOY_BUTTONS := {
	"jump": [JOY_BUTTON_A],                      # Cruz
	"crouch": [JOY_BUTTON_B, JOY_BUTTON_RIGHT_STICK],  # Círculo o R3
	"reload": [JOY_BUTTON_X],                    # Cuadrado
	"weapon_last": [JOY_BUTTON_Y],               # Triángulo
	"sprint": [JOY_BUTTON_LEFT_STICK],           # L3
	"weapon_next": [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT],  # R1 o derecha
	"weapon_prev": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_LEFT],    # L1 o izquierda
	"weapon_melee": [JOY_BUTTON_DPAD_DOWN],      # Abajo: arma cuerpo a cuerpo
	"use": [JOY_BUTTON_DPAD_UP],                 # Arriba: usar
	"pause_menu": [JOY_BUTTON_START],            # Options
	"toggle_help": [JOY_BUTTON_BACK],            # Create
	"toggle_gun_game": [JOY_BUTTON_TOUCHPAD],    # Panel táctil (clic)
}

## Ejes del mando: [eje, dirección (-1 o 1)].
const JOY_AXES := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
	"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"look_left": [JOY_AXIS_RIGHT_X, -1.0],
	"look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0],
	"look_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0],       # R2
	"alt_fire": [JOY_AXIS_TRIGGER_LEFT, 1.0],    # L2
}

## Pantalla dividida (D-033): cada jugador local usa copias de las acciones de
## juego con su prefijo. "p1_" solo con teclado y ratón, "p2_" solo con un mando.
const SPLIT_KEYBOARD := "p1_"
const SPLIT_PAD := "p2_"
## Acciones que no se copian: son de la pantalla entera (menú, ayuda, filtros…).
const SHARED_ACTIONS := ["pause_menu", "toggle_help", "toggle_post", "toggle_gun_game", "chat", "player_list"]

## Zona muerta de los sticks (los gatillos usan TRIGGER_DEADZONE).
const STICK_DEADZONE := 0.15
const TRIGGER_DEADZONE := 0.3


## Último mando que se tocó (-1 si ninguno). Es el que vibra (D-041).
var last_pad := -1


## Hora (ms) del último apretón del panel táctil de un mando.
var _touchpad_at := -100000
## Cuánto después de soltar el panel táctil se siguen ignorando los clics.
const TOUCHPAD_GRACE_MS := 250


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_TOUCHPAD:
		_touchpad_at = Time.get_ticks_msec()
	if event is InputEventJoypadButton and event.pressed:
		last_pad = event.device
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		last_pad = event.device


## Si el panel táctil de algún mando está apretado o se soltó hace muy poco.
## Linux lo trata también como touchpad de ratón y su clic llega como el del
## ratón: mientras tanto el ratón no dispara (D-042).
func touchpad_recent() -> bool:
	if Time.get_ticks_msec() - _touchpad_at < TOUCHPAD_GRACE_MS:
		return true
	for pad in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_TOUCHPAD):
			return true
	return false


## El mando que vibra sin un mando fijo: el último que se tocó, o el primero
## conectado. -1 si no hay mandos.
func active_pad() -> int:
	var pads := Input.get_connected_joypads()
	if last_pad in pads:
		return last_pad
	return pads[0] if not pads.is_empty() else -1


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
	_add_joypad_events()


func _add_joypad_events() -> void:
	# Los menús de Godot: Cruz acepta y Círculo vuelve (no vienen con mando por defecto).
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var ui_event := InputEventJoypadButton.new()
		ui_event.button_index = pair[1]
		ui_event.device = -1
		if not InputMap.action_has_event(pair[0], ui_event):
			InputMap.action_add_event(pair[0], ui_event)
	for action: String in JOY_BUTTONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for button: JoyButton in JOY_BUTTONS[action]:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			event.device = -1  # Cualquier mando.
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)
	for action: String in JOY_AXES:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var axis: JoyAxis = JOY_AXES[action][0]
		var trigger := axis == JOY_AXIS_TRIGGER_LEFT or axis == JOY_AXIS_TRIGGER_RIGHT
		InputMap.action_set_deadzone(action, TRIGGER_DEADZONE if trigger else STICK_DEADZONE)
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = JOY_AXES[action][1]
		event.device = -1
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)


## Acciones de juego que cada jugador local tiene por separado.
static func player_actions() -> Array[String]:
	var names: Array[String] = []
	for group: Dictionary in [ACTIONS, MOUSE_ACTIONS, JOY_BUTTONS, JOY_AXES]:
		for action: String in group:
			if action not in SHARED_ACTIONS and action not in names:
				names.append(action)
	return names


## Crea (o rehace) las acciones de pantalla dividida: "p1_" con las teclas y
## botones del ratón de cada acción, "p2_" con los botones y ejes del mando
## `pad_device` (un número de mando de Godot).
func setup_split(pad_device: int) -> void:
	for action: String in player_actions():
		for prefix: String in [SPLIT_KEYBOARD, SPLIT_PAD]:
			var copy := prefix + action
			if InputMap.has_action(copy):
				InputMap.erase_action(copy)
			InputMap.add_action(copy, InputMap.action_get_deadzone(action))
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey or event is InputEventMouseButton:
				InputMap.action_add_event(SPLIT_KEYBOARD + action, event.duplicate())
			elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
				var pad_event: InputEvent = event.duplicate()
				pad_event.device = pad_device
				InputMap.action_add_event(SPLIT_PAD + action, pad_event)


## El mando del segundo jugador: el primero conectado (o 0 si no hay ninguno).
static func first_pad() -> int:
	var pads := Input.get_connected_joypads()
	return pads[0] if not pads.is_empty() else 0
