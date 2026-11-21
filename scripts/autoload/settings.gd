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
}

var sensitivity: float = DEFAULTS.sensitivity
var fov: float = DEFAULTS.fov
var shadows: int = DEFAULTS.shadows
var ssao: bool = DEFAULTS.ssao
var retro_filter: bool = DEFAULTS.retro_filter
## Volumen general de 0 a 1.
var volume: float = DEFAULTS.volume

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


func set_value(key: String, value: Variant) -> void:
	if get(key) == value:
		return
	set(key, value)
	apply()
	save_settings()


func reset_to_defaults() -> void:
	for key: String in DEFAULTS:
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
