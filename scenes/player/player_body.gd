class_name PlayerBody
extends Node3D
## Cuerpo del jugador en tercera persona: el modelo Character_07 con sus
## animaciones (quieto, caminar, correr, agacharse, saltar, morir).
##
## El jugador local no lo ve (solo su sombra); sirve para la cámara en tercera
## persona y, desde la 0.1.24, para ver a los demás jugadores en red.

enum Team { NONE, RED, BLUE }

const TEXTURES := {
	Team.NONE: preload("res://assets/models/characters/character_07/character_07.png"),
	Team.RED: preload("res://assets/models/characters/character_07/character_07_red.png"),
	Team.BLUE: preload("res://assets/models/characters/character_07/character_07_blue.png"),
}

## Velocidad (m/s) con la que cada animación de pasos se ve a ritmo normal.
const WALK_REFERENCE := 3.6
const RUN_REFERENCE := 6.1
const CROUCH_REFERENCE := 1.2
## Desde esta velocidad se corre en vez de caminar.
const RUN_THRESHOLD := 4.8
## Por debajo de esta velocidad el cuerpo se queda quieto.
const MOVE_THRESHOLD := 0.3
const BLEND_TIME := 0.15

var team: int = Team.NONE
var is_dead := false

var _material := StandardMaterial3D.new()

@onready var _animation: AnimationPlayer = $AnimationPlayer
@onready var _mesh: MeshInstance3D = $Model.find_children("*", "MeshInstance3D", true, false)[0]


func _ready() -> void:
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_material.roughness = 1.0
	_material.albedo_texture = TEXTURES[team]
	_mesh.material_override = _material
	_animation.play("idle")


## Cambia la polera según el equipo (Team.NONE, Team.RED o Team.BLUE).
func set_team(new_team: int) -> void:
	team = new_team if TEXTURES.has(new_team) else Team.NONE
	_material.albedo_texture = TEXTURES[team]


## Con true el modelo no se dibuja pero sigue proyectando su sombra.
func set_shadow_only(enabled: bool) -> void:
	_mesh.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if enabled
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	)


## Elige la animación según cómo se mueve el jugador. Se llama cada cuadro.
func update_motion(velocity: Vector3, on_floor: bool, crouching: bool) -> void:
	if is_dead:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	if not on_floor:
		_play("jump")
	elif crouching:
		if speed > MOVE_THRESHOLD:
			_play("crouch_walk", speed / CROUCH_REFERENCE)
		else:
			_play("crouch_idle")
	elif speed > RUN_THRESHOLD:
		_play("run", speed / RUN_REFERENCE)
	elif speed > MOVE_THRESHOLD:
		_play("walk", speed / WALK_REFERENCE)
	else:
		_play("idle")


func play_death() -> void:
	is_dead = true
	_animation.speed_scale = 1.0
	_animation.play("death", 0.1)


## Vuelve a la pose de pie (al reaparecer).
func reset() -> void:
	is_dead = false
	_animation.speed_scale = 1.0
	_animation.play("idle", 0.0)


func current_animation() -> String:
	return _animation.current_animation


func _play(animation_name: String, speed_scale := 1.0) -> void:
	_animation.speed_scale = clampf(speed_scale, 0.5, 1.6)
	if _animation.current_animation != animation_name:
		_animation.play(animation_name, BLEND_TIME)
