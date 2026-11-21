class_name DamageZone
extends Area3D
## Zona que hace daño a lo que esté dentro: lava, pinchos o el fondo de un pozo.

## Daño por segundo. Se ignora si `instant_kill` está activo.
@export var damage_per_second := 25.0
## Mata al instante (para pozos y caídas al vacío).
@export var instant_kill := false
@export var cause: StringName = DamageInfo.CAUSE_HAZARD


func _ready() -> void:
	monitoring = true
	monitorable = false


func _physics_process(delta: float) -> void:
	var hit := {}
	for body in get_overlapping_bodies():
		var health := Health.find_for(body)
		if health == null or hit.has(health) or health.is_dead():
			continue
		hit[health] = true
		var info := DamageInfo.make(damage_per_second * delta, cause)
		info.position = body.global_position
		if instant_kill:
			health.kill(info)
		else:
			health.take_damage(info)
