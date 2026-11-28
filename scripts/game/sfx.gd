class_name Sfx
extends RefCounted
## Sonidos de un solo uso. Cada llamada crea un reproductor que se borra solo
## al terminar. Parte de los sonidos son grabaciones CC0 de terceros y el resto se
## generan con tools/audio/generate_sounds.py (ver docs/CREDITOS.md).

const DIR := "res://assets/sounds/"
## Bus de audio de los efectos; su volumen lo cambia Opciones > Ratón, vista y sonido.
const BUS := &"Master"

static var _rng := RandomNumberGenerator.new()


## Carga un sonido por nombre ("shot_rifle") o devuelve el que se le pasa.
static func stream(sound: Variant) -> AudioStream:
	if sound is AudioStream:
		return sound
	var file := String(sound)
	if file.is_empty():
		return null
	# load() ya guarda en caché lo que carga.
	var path := DIR + file + ".wav"
	return load(path) if ResourceLoader.exists(path) else null


## Sonido sin posición (el propio jugador, la interfaz).
static func play(owner: Node, sound: Variant, volume_db := 0.0, pitch_jitter := 0.04) -> AudioStreamPlayer:
	var audio := stream(sound)
	if audio == null or owner == null or not owner.is_inside_tree():
		return null
	# Los sonidos de un bot se oyen desde donde está (D-043).
	if _is_bot(owner):
		play_at(owner, audio, (owner as Node3D).global_position if owner is Node3D else Vector3.ZERO, volume_db, pitch_jitter)
		return null
	var player := AudioStreamPlayer.new()
	player.stream = audio
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter)
	player.bus = BUS
	player.finished.connect(player.queue_free)
	owner.add_child(player)
	player.play()
	return player


## Sonido en un punto del mundo (impactos, otros jugadores).
static func play_at(owner: Node, sound: Variant, position: Vector3, volume_db := 0.0, pitch_jitter := 0.06) -> AudioStreamPlayer3D:
	var audio := stream(sound)
	if audio == null or owner == null or not owner.is_inside_tree():
		return null
	var player := AudioStreamPlayer3D.new()
	player.stream = audio
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter)
	player.unit_size = 6.0
	player.max_distance = 80.0
	player.bus = BUS
	player.finished.connect(player.queue_free)
	var parent: Node = owner.get_tree().current_scene
	if parent == null:
		parent = owner.get_tree().root
	parent.add_child(player)
	player.global_position = position
	player.play()
	return player


## Uno al azar de una serie numerada: pick("step", 4) -> "step_1".."step_4".
static func pick(base: String, count: int) -> String:
	return "%s_%d" % [base, _rng.randi_range(1, count)]


static func _is_bot(owner: Node) -> bool:
	var node := owner
	for i in 4:
		if node == null:
			return false
		if node.get("brain") != null:
			return true
		node = node.get_parent()
	return false
