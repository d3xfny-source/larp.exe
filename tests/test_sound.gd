extends SceneTree
## Prueba automática del sonido: archivos, armas, pasos, daño, interfaz y volumen.
##
## Uso: godot --headless --script tests/test_sound.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const SOUNDS := [
	"shot_pistol", "shot_heavy_pistol", "shot_smg", "shot_rifle", "shot_rifle_light", "shot_shotgun",
	"dry_fire", "reload", "reload_rifle", "pump", "draw", "knife_swing", "knife_hit",
	"impact_concrete_1", "impact_concrete_2", "impact_concrete_3", "impact_flesh",
	"step_1", "step_2", "step_3", "step_4", "land",
	"hurt_1", "hurt_2", "hurt_3", "hurt_4", "hurt_5", "hurt_6", "death_1", "death_2",
	"hitmarker", "kill", "level_up", "level_down", "countdown", "go", "win", "lose", "ui_click",
	"voice_1", "voice_2", "voice_3", "voice_4", "voice_5",
]
const WEAPONS := ["usp", "usp_v2", "mac10", "m1897", "akm", "m4a1", "aug", "xm8", "scar", "knife"]

var _failures := 0
## Nombres de los sonidos que empezaron a sonar (sin ruta ni extensión).
var _played: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings: Node = root.get_node("Settings")
	settings.save_path = "user://opciones_prueba.cfg"
	settings.reset_to_defaults()

	# Archivos y datos de las armas.
	var missing: Array[String] = []
	for sound: String in SOUNDS:
		var stream := load("res://assets/sounds/%s.wav" % sound) as AudioStream
		if stream == null or stream.get_length() <= 0.0:
			missing.append(sound)
	_check(missing.is_empty(), "los %d sonidos cargan (faltan: %s)" % [SOUNDS.size(), ", ".join(missing)])
	var silent: Array[String] = []
	for id: String in WEAPONS:
		var weapon: Resource = load("res://data/weapons/%s.tres" % id)
		if weapon.fire_sound == null or weapon.reload_sound == null:
			silent.append(id)
	_check(silent.is_empty(), "todas las armas tienen sonido de disparo y recarga (sin: %s)" % ", ".join(silent))
	var shotgun: Resource = load("res://data/weapons/m1897.tres")
	_check(shotgun.reload_sound.resource_path.ends_with("pump.wav"), "la escopeta recarga con el sonido de corredera")

	node_added.connect(_on_node_added)
	change_scene_to_file("res://scenes/maps/test_map.tscn")
	await _frames(30)
	var player: CharacterBody3D = get_first_node_in_group("player")
	_check(player != null, "el jugador existe en el mapa")
	if player == null:
		quit(1)
		return
	var holder: Node3D = player.weapons
	_check(_played.has("draw"), "sacar el arma suena")

	# Disparo, impacto y recarga.
	_played.clear()
	player.global_position = Vector3(0, 0.05, 20)
	await _frames(10)
	_check(holder.try_fire(), "dispara")
	await _frames(2)
	_check(_played.has(holder.current.fire_sound.resource_path.get_file().get_basename()),
		"el disparo usa el sonido del arma (%s)" % ", ".join(_played))
	_played.clear()
	holder.start_reload()
	await _frames(2)
	_check(_played.has(holder.current.reload_sound.resource_path.get_file().get_basename()), "recargar suena")
	await _frames(int(holder.current.reload_time * Engine.physics_ticks_per_second) + 5)

	# Sin balas ni reserva: gatillo en seco.
	holder.ammo[holder.current.id].mag = 0
	holder.ammo[holder.current.id].reserve = 0
	_played.clear()
	await _frames(20)
	holder.try_fire()
	await _frames(2)
	_check(_played.has("dry_fire"), "sin balas suena el gatillo en seco")
	holder.refill_all()

	# Disparo contra la pared: suena un impacto en el punto.
	player.global_position = Vector3(0, 0.05, 20)
	player.velocity = Vector3.ZERO
	await _frames(20)
	_played.clear()
	var impacts_before := _count_3d()
	holder.try_fire()
	await _frames(2)
	var hit_wall := false
	for sound in _played:
		if sound.begins_with("impact_concrete"):
			hit_wall = true
	_check(hit_wall or _count_3d() > impacts_before or _played.has("impact_flesh"),
		"el disparo suena al impactar (%s)" % ", ".join(_played))

	# Pasos.
	player.global_position = Vector3(0, 0.05, 10)
	await _frames(10)
	_played.clear()
	await _hold(["move_forward"], 2.0)
	var steps := _played.filter(func(s: String) -> bool: return s.begins_with("step_")).size()
	_check(steps >= 3 and steps <= 7, "caminar 2 s da entre 3 y 7 pasos (fueron %d)" % steps)
	await _hold([], 0.5)
	_played.clear()
	await _hold(["move_forward", "crouch"], 2.0)
	steps = _played.filter(func(s: String) -> bool: return s.begins_with("step_")).size()
	_check(steps == 0, "agachado no suenan los pasos (fueron %d)" % steps)
	await _hold([], 1.0)

	# Aterrizar, recibir daño y morir.
	player.global_position = Vector3(0, 3.0, 10)
	player.velocity = Vector3.ZERO
	_played.clear()
	await _frames(60)
	_check(_played.has("land"), "caer desde 3 m suena al aterrizar")
	var info_class: GDScript = load("res://scripts/game/damage_info.gd")
	_played.clear()
	player.health.take_damage(info_class.make(10.0, &"prueba"))
	await _frames(2)
	_check(_played.any(func(n: String) -> bool: return n.begins_with("hurt_")), "recibir daño suena")
	_played.clear()
	player.health.take_damage(info_class.make(500.0, &"prueba"))
	await _frames(2)
	_check(_played.any(func(n: String) -> bool: return n.begins_with("death_")) and not _played.any(func(n: String) -> bool: return n.begins_with("hurt_")), "morir suena y no suena el daño")
	player.respawn()
	await _frames(5)

	# Volumen general.
	settings.set_value("volume", 0.5)
	_check(absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.5)) < 0.01, "volumen 50 %% = %.1f dB" % linear_to_db(0.5))
	settings.set_value("volume", 0.0)
	_check(AudioServer.is_bus_mute(0), "volumen 0 silencia el juego")
	settings.reset_to_defaults()
	_check(not AudioServer.is_bus_mute(0) and is_equal_approx(settings.volume, 0.8), "restablecer deja el volumen en 80 %")

	# Los reproductores se borran solos al terminar.
	await _frames(Engine.physics_ticks_per_second * 3)
	var left := root.find_children("*", "AudioStreamPlayer", true, false).size() \
		+ root.find_children("*", "AudioStreamPlayer3D", true, false).size()
	_check(left <= 2, "los sonidos terminados se borran (quedan %d)" % left)

	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://opciones_prueba.cfg"))
	print("")
	if _failures == 0:
		print("TODAS LAS PRUEBAS PASARON")
	else:
		print("%d PRUEBA(S) FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _on_node_added(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer3D:
		_record.call_deferred(node)


func _record(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var stream: AudioStream = node.stream
	if stream != null:
		_played.append(stream.resource_path.get_file().get_basename())


func _count_3d() -> int:
	return root.find_children("*", "AudioStreamPlayer3D", true, false).size()


func _hold(actions: Array, seconds: float) -> void:
	for action: String in actions:
		Input.action_press(action)
	await _frames(int(seconds * Engine.physics_ticks_per_second))
	for action: String in actions:
		Input.action_release(action)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
