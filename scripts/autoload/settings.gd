extends Node
## Opciones del jugador: ratón, campo de visión, volumen y calidad gráfica.
## Se guardan en user://opciones.cfg y se aplican al mapa cargado.

signal changed

const SAVE_PATH := "user://opciones.cfg"
## Radianes por píxel para cada punto de sensibilidad (2,2 equivale a 0,0022 rad/px).
const SENSITIVITY_SCALE := 0.001

enum Shadows { OFF, LOW, HIGH }

const DEFAULTS := {
	"sensitivity": 2.2,
	"fov": 74.0,
	"shadows": Shadows.HIGH,
	"ssao": true,
	"retro_filter": true,
	"volume": 0.8,
	"joy_sensitivity": 1.0,
	"joy_invert_y": false,
	"vibration": true,
	"player_name": "Jugador",
	"last_address": "",
	"host_port": 7777,
	"host_mode": "ffa",
	"host_map": "",
	"practice_bots": 0,
	"host_bots": 0,
	"bot_difficulty": 1,
}

const MAX_NAME_LENGTH := 20

## Giro máximo con el stick derecho a fondo y sensibilidad 1, en grados por segundo.
const JOY_TURN_SPEED := 200.0
## El giro vertical es un poco más lento, como en los shooters de consola.
const JOY_PITCH_FACTOR := 0.7

var sensitivity: float = DEFAULTS.sensitivity
var fov: float = DEFAULTS.fov
var shadows: int = DEFAULTS.shadows
var ssao: bool = DEFAULTS.ssao
var retro_filter: bool = DEFAULTS.retro_filter
## Volumen general de 0 a 1.
var volume: float = DEFAULTS.volume
## Mando: sensibilidad del stick derecho, invertir vertical y vibración.
var joy_sensitivity: float = DEFAULTS.joy_sensitivity
var joy_invert_y: bool = DEFAULTS.joy_invert_y
var vibration: bool = DEFAULTS.vibration
## Nombre del jugador, última dirección a la que se unió y puerto del servidor.
var player_name: String = DEFAULTS.player_name
var last_address: String = DEFAULTS.last_address
var host_port: int = DEFAULTS.host_port
## Último modo de juego elegido al crear un servidor (D-037).
var host_mode: String = DEFAULTS.host_mode
## Último mapa elegido al crear un servidor (D-040). "" = el del modo.
var host_map: String = DEFAULTS.host_map
## Bots (D-043): cuántos hay al practicar, hasta cuántos jugadores rellena el
## servidor con bots (0 = sin bots) y su dificultad (BotBrain.Difficulty).
var practice_bots: int = DEFAULTS.practice_bots
var host_bots: int = DEFAULTS.host_bots
var bot_difficulty: int = DEFAULTS.bot_difficulty

## Verdadero mientras un menú tiene el control: el jugador no se mueve ni mira.
var menu_open := false
## Archivo de guardado; las pruebas lo cambian para no tocar las opciones reales.
var save_path := SAVE_PATH


func _ready() -> void:
	load_settings()
	get_tree().node_added.connect(_on_node_added)
	apply.call_deferred()


func mouse_radians_per_pixel() -> float:
	return sensitivity * SENSITIVITY_SCALE


## Hace vibrar los mandos conectados (si la vibración está activa).
## weak y strong van de 0 a 1 (motor fino y motor fuerte). Con `only_device`
## (0 o más) vibra solo ese mando, para la pantalla dividida.
func vibrate(weak: float, strong: float, duration: float, only_device := -1) -> void:
	if not vibration:
		return
	# Sin un mando fijo vibra solo el último que se usó, no todos: en Linux con
	# Steam abierto el mismo mando aparece dos veces (el de verdad y el virtual
	# de Steam Input), y vibrar los dos a la vez lo dejaba quieto (D-041).
	var device := only_device if only_device >= 0 else Inputs.active_pad()
	if device >= 0 and device in Input.get_connected_joypads():
		Input.start_joy_vibration(device, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), duration)


func set_value(key: String, value: Variant) -> void:
	if get(key) == value:
		return
	set(key, value)
	apply()
	save_settings()


## Restablece las opciones. El nombre, la dirección y el puerto se conservan.
func reset_to_defaults() -> void:
	for key: String in DEFAULTS:
		if key in ["player_name", "last_address", "host_port", "host_mode", "host_map", "practice_bots", "host_bots", "bot_difficulty"]:
			continue
		set(key, DEFAULTS[key])
	apply()
	save_settings()


func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(save_path) != OK:
		return
	for key: String in DEFAULTS:
		set(key, file.get_value("opciones", key, DEFAULTS[key]))
	sensitivity = clampf(sensitivity, 0.2, 10.0)
	fov = clampf(fov, 60.0, 110.0)
	shadows = clampi(shadows, Shadows.OFF, Shadows.HIGH)
	volume = clampf(volume, 0.0, 1.0)
	joy_sensitivity = clampf(joy_sensitivity, 0.2, 3.0)
	player_name = clean_name(player_name)
	host_port = clampi(host_port, 1, 65535)
	practice_bots = clampi(practice_bots, 0, 7)
	host_bots = clampi(host_bots, 0, 8)
	bot_difficulty = clampi(bot_difficulty, 0, 2)


## Nombre limpio: sin espacios a los lados, sin saltos de línea y con largo máximo.
static func clean_name(text: String) -> String:
	var s := text.strip_edges().replace("\n", " ").replace("\t", " ")
	s = s.substr(0, MAX_NAME_LENGTH).strip_edges()
	return s if not s.is_empty() else String(DEFAULTS.player_name)


func save_settings() -> void:
	var file := ConfigFile.new()
	for key: String in DEFAULTS:
		file.set_value("opciones", key, get(key))
	file.save(save_path)


## Aplica la calidad gráfica a todo lo cargado y avisa al jugador y al HUD.
func apply() -> void:
	var root := get_tree().root
	AudioServer.set_bus_mute(0, volume <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))
	var shadow_size := 4096 if shadows == Shadows.HIGH else 2048
	RenderingServer.directional_shadow_atlas_set_size(shadow_size, true)
	root.positional_shadow_atlas_size = shadow_size
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_LOW if shadows == Shadows.HIGH else RenderingServer.SHADOW_QUALITY_HARD)
	for node in root.find_children("*", "Light3D", true, false):
		_apply_light(node as Light3D)
	for node in root.find_children("*", "WorldEnvironment", true, false):
		_apply_environment(node as WorldEnvironment)
	changed.emit()


func _on_node_added(node: Node) -> void:
	if node is Light3D:
		_apply_light(node)
	elif node is WorldEnvironment:
		_apply_environment.call_deferred(node)


func _apply_light(light: Light3D) -> void:
	# Se recuerda si la luz tenía sombras en el mapa para no encenderlas donde no iban.
	if not light.has_meta("map_shadow"):
		light.set_meta("map_shadow", light.shadow_enabled)
	light.shadow_enabled = bool(light.get_meta("map_shadow")) and shadows != Shadows.OFF


func _apply_environment(world: WorldEnvironment) -> void:
	if not is_instance_valid(world) or world.environment == null:
		return
	if not world.has_meta("map_ssao"):
		world.set_meta("map_ssao", world.environment.ssao_enabled)
	world.environment.ssao_enabled = bool(world.get_meta("map_ssao")) and ssao
