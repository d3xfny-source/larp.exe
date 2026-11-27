class_name SecretGraffiti
extends Node3D
## Grafiti secreto de Claude Code en gg_azotea. Hay que mirarlo de cerca y
## apretar "usar" (E, o arriba en la cruceta del mando): la pintura late y
## brilla, saltan chispas naranjas, suena un jingle, aparece un texto y se
## desbloquea el logro oculto "Vibe Coding Larp".
##
## El nodo va en el centro del grafiti, con +Z hacia afuera de la pared.
## Busca la lámina del grafiti en su hijo "Paint" (MeshInstance3D).

## Distancia máxima desde los ojos (m).
const REACH := 2.5
## Qué tan centrado hay que mirarlo (coseno del ángulo).
const AIM := 0.9
const ACHIEVEMENT_STAT := "vibe_coding"
const COOLDOWN := 2.5

var _cooldown := 0.0
var _time := -1.0
@onready var _paint: MeshInstance3D = get_node_or_null("Paint")


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _time >= 0.0:
		_animate(delta)
	if _cooldown > 0.0 or Settings.menu_open or not Input.is_action_just_pressed("use"):
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null and can_use_from(camera.global_position, -camera.global_basis.z):
		activate()


## Si desde esos ojos, mirando hacia `forward`, se alcanza el grafiti.
func can_use_from(eyes: Vector3, forward: Vector3) -> bool:
	var to := global_position - eyes
	if to.length() > REACH:
		return false
	# Hay que estar del lado de la pintura, no detrás de la pared.
	if (eyes - global_position).dot(global_basis.z) <= 0.0:
		return false
	return forward.normalized().dot(to.normalized()) >= AIM


func activate() -> void:
	_cooldown = COOLDOWN
	_time = 0.0
	Sfx.play_at(self, "vibe_jingle", global_position, 0.0, 0.0)
	_burst()
	_float_text()
	Achievements.trigger(ACHIEVEMENT_STAT)


## La pintura late y brilla durante un segundo y medio.
func _animate(delta: float) -> void:
	_time += delta
	var k := clampf(_time / 1.5, 0.0, 1.0)
	if _paint != null:
		var pulse := sin(_time * TAU * 3.0) * (1.0 - k)
		_paint.scale = Vector3.ONE * (1.0 + 0.06 * pulse)
		var mat := _paint.get_active_material(0) as StandardMaterial3D
		if mat != null:
			mat.emission_enabled = k < 1.0
			mat.emission = Color(1.0, 0.55, 0.35)
			mat.emission_energy_multiplier = 1.5 * (1.0 - k)
	if k >= 1.0:
		_time = -1.0


func _burst() -> void:
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.amount = 60
	sparks.lifetime = 1.0
	sparks.explosiveness = 0.9
	sparks.direction = Vector3(0, 0, 1)
	sparks.spread = 70.0
	sparks.initial_velocity_min = 2.0
	sparks.initial_velocity_max = 5.0
	sparks.gravity = Vector3(0, -6, 0)
	sparks.scale_amount_min = 0.03
	sparks.scale_amount_max = 0.07
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.6, 0.3)
	mesh.material = mat
	sparks.mesh = mesh
	sparks.position = Vector3(0, 0, 0.1)
	add_child(sparks)
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)


func _float_text() -> void:
	var label := Label3D.new()
	label.text = "// vibe coding: ON"
	label.font_size = 48
	label.pixel_size = 0.004
	label.modulate = Color(1.0, 0.75, 0.6)
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 0.9, 0.3)
	add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "position:y", 1.6, 2.0)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 2.0).set_delay(0.8)
	tween.tween_callback(label.queue_free)
