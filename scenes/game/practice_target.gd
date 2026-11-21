class_name PracticeTarget
extends Node3D
## Blanco de práctica: un muñeco con vida que cae al morir y se levanta solo.
## Tiene zonas de golpe separadas (cabeza, cuerpo y piernas) para probar armas.

signal hit(amount: float, info: DamageInfo)
signal killed(info: DamageInfo)

@export var max_health := 100.0
## Segundos que tarda en levantarse después de caer.
@export var respawn_time := 3.0

const HEIGHT := 1.37
const COLOR_IDLE := Color(0.85, 0.55, 0.25)
const COLOR_HIT := Color(1.0, 0.15, 0.1)

var health: Health
var _pivot: Node3D
var _label: Label3D
var _material: StandardMaterial3D
var _hitboxes: Array[CollisionObject3D] = []
var _flash := 0.0


func _ready() -> void:
	set_meta(&"display_name", "Blanco")
	health = Health.new()
	health.name = "Health"
	health.max_health = max_health
	add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)

	_material = StandardMaterial3D.new()
	_material.albedo_texture = load("res://assets/textures/prototype/orange.png")
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_material.uv1_triplanar = true
	_material.uv1_scale = Vector3.ONE * 0.5
	_material.albedo_color = COLOR_IDLE

	# El pivote está en los pies para que el muñeco caiga hacia atrás.
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	# Medidas parecidas a las del jugador (1,37 m de alto).
	_add_part("Legs", &"legs", Vector3(0, 0.3, 0), Vector3(0.36, 0.6, 0.2))
	_add_part("Body", &"body", Vector3(0, 0.84, 0), Vector3(0.5, 0.48, 0.24))
	_add_part("Head", &"head", Vector3(0, 1.235, 0), Vector3(0.24, 0.27, 0.24))

	# Base para que se vea que es un blanco y no un jugador.
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.3
	base_mesh.bottom_radius = 0.34
	base_mesh.height = 0.05
	base.mesh = base_mesh
	base.position.y = 0.025
	var base_material := StandardMaterial3D.new()
	base_material.albedo_color = Color(0.15, 0.15, 0.15)
	base.material_override = base_material
	add_child(base)

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true
	_label.pixel_size = 0.0012
	_label.font_size = 24
	_label.outline_size = 8
	_label.position.y = HEIGHT + 0.25
	_label.no_depth_test = false
	add_child(_label)
	_update_label()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 6.0, 0.0)
		_material.albedo_color = COLOR_IDLE.lerp(COLOR_HIT, _flash)


func _add_part(part_name: String, zone: StringName, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = part_name + "Hitbox"
	body.set_meta(&"hit_zone", zone)
	body.position = center
	_pivot.add_child(body)
	_hitboxes.append(body)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)

	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh.mesh = box_mesh
	mesh.material_override = _material
	body.add_child(mesh)


func _on_damaged(amount: float, info: DamageInfo) -> void:
	_flash = 1.0
	_update_label()
	hit.emit(amount, info)


func _on_died(info: DamageInfo) -> void:
	killed.emit(info)
	for body in _hitboxes:
		body.process_mode = Node.PROCESS_MODE_DISABLED
	# Cae alejándose del golpe.
	var away := info.direction
	if away.length_squared() < 0.01:
		away = -global_basis.z
	var local_away := (global_basis.inverse() * away)
	local_away.y = 0.0
	var axis := Vector3.UP.cross(local_away.normalized()) if local_away.length_squared() > 0.01 else Vector3.RIGHT
	var tween := create_tween()
	tween.tween_property(_pivot, "basis", Basis(axis.normalized(), deg_to_rad(85.0)), 0.35) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_interval(respawn_time)
	tween.tween_property(_pivot, "basis", Basis.IDENTITY, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_revive)


func _revive() -> void:
	for body in _hitboxes:
		body.process_mode = Node.PROCESS_MODE_INHERIT
	health.revive()
	_update_label()


func _update_label() -> void:
	_label.text = "%d" % ceili(health.health)
	var ratio := health.health / health.max_health
	_label.modulate = Color(1, 0.25, 0.2).lerp(Color(0.4, 1, 0.4), ratio)
