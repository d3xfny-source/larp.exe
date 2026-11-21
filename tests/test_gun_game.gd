extends SceneTree
## Prueba automática de Dexgar's Classic Gun Game: lista de armas, progresión y partida.
##
## Uso: godot --headless --script tests/test_gun_game.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const LADDER_PATH := "res://data/gun_game/clasica.tres"
# Fases de GunGameMode.Phase (sin nombrar la clase: usa autoloads).
const PHASE_COUNTDOWN := 1
const PHASE_PLAYING := 2
const PHASE_ENDED := 3

var _failures := 0
var _player: CharacterBody3D  # Player (sin tipo de clase: el script usa autoloads)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_ladder()
	await _test_progression()
	print("")
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_ladder() -> void:
	var ladder := load(LADDER_PATH) as GunGameLadder
	_check(ladder != null, "la lista de armas se carga")
	if ladder == null:
		return
	var errors := ladder.validate()
	_check(errors.is_empty(), "la lista no tiene errores %s" % [errors])
	_check(ladder.level_count() >= 2, "la lista tiene varios niveles (%d)" % ladder.level_count())
	var ids := {}
	for weapon in ladder.weapons:
		ids[weapon.id] = true
	_check(ids.size() == ladder.level_count(), "no hay armas repetidas")
	_check(ladder.melee != null and ladder.melee.is_melee(), "el arma de mano es cuerpo a cuerpo")
	_check(ladder.weapon_at(0) == ladder.weapons[0] and ladder.weapon_at(99) == ladder.weapons[-1], "pedir un nivel fuera de rango da la primera o la última arma")
	_check(ladder.is_last_level(ladder.level_count() - 1) and not ladder.is_last_level(0), "se sabe cuál es el último nivel")
	var broken := GunGameLadder.new()
	_check(not broken.validate().is_empty(), "una lista vacía avisa del error")


func _test_progression() -> void:
	change_scene_to_file("res://scenes/maps/test_map.tscn")
	await _frames(10)
	_player = get_first_node_in_group("player")
	var mode: Node = get_first_node_in_group(&"game_mode")
	_check(mode != null and _player != null, "el mapa tiene el modo Gun Game")
	if mode == null or _player == null:
		return
	await _frames(30)
	var free_count: int = _player.weapons.loadout.size()
	_check(not mode.active, "el Gun Game no empieza solo")
	mode.start()
	var ladder: GunGameLadder = mode.ladder
	_check(mode.active and mode.get_level(_player) == 0, "al empezar se está en el nivel 1")
	_check(_ids(_player.weapons.loadout) == [ladder.weapons[0].id, ladder.melee.id], "se lleva el arma del nivel 1 y el cuchillo")
	_check(mode.phase == PHASE_COUNTDOWN and _player.weapons.locked, "la partida empieza con cuenta atrás y sin poder disparar")
	await _frames(int(mode.countdown_time * 66) + 5)
	_check(mode.phase == PHASE_PLAYING and not _player.weapons.locked, "tras la cuenta atrás se juega")

	# Baja real con la USP a un blanco.
	var target: Node3D = current_scene.find_child("PracticeTarget2", true, false)
	var target_health: Health = target.get_node("Health")
	_teleport(target.global_position + Vector3(0, 0.05, 5))
	await _frames(int(ladder.weapons[0].draw_time * 66) + 20)
	for i in 8:
		_aim_at(target.global_position + Vector3(0, 0.84, 0))
		_player.weapons.try_fire()
		await _frames(30)
		if target_health.is_dead():
			break
	await _frames(2)
	_check(mode.get_level(_player) == 1, "una baja sube al nivel 2 (nivel %d)" % (mode.get_level(_player) + 1))
	_check(_player.weapons.current == ladder.weapons[1], "al subir de nivel se cambia a la siguiente arma (%s)" % _player.weapons.current.display_name)

	# Las bajas con el cuchillo también suben de nivel.
	_player.weapons.killed.emit(target_health, DamageInfo.make(100.0, ladder.melee.id, _player))
	await _frames(2)
	_check(mode.get_level(_player) == 2, "una baja con cuchillo también sube de nivel")

	# El cuchillo baja un nivel a otro jugador.
	var victim: Node = load("res://scenes/player/player.tscn").instantiate()
	current_scene.add_child(victim)
	victim.global_position = Vector3(-20, 0.05, 20)
	await _frames(5)
	mode._register(victim)
	mode._set_level(victim, 3)
	var level_before: int = mode.get_level(_player)
	_player.weapons.killed.emit(victim.health, DamageInfo.make(100.0, ladder.melee.id, _player))
	await _frames(2)
	_check(mode.get_level(victim) == 2, "la víctima del cuchillo baja un nivel (nivel %d)" % (mode.get_level(victim) + 1))
	_check(mode.get_level(_player) == level_before + 1, "quien mata con cuchillo sube un nivel")
	_player.weapons.killed.emit(victim.health, DamageInfo.make(100.0, &"akm", _player))
	await _frames(2)
	_check(mode.get_level(victim) == 2, "una baja con otra arma no baja de nivel a la víctima")

	# Última arma: la baja gana la partida.
	var won := [null]
	mode.player_won.connect(func(p: Node) -> void: won[0] = p)
	mode._set_level(_player, ladder.level_count() - 1)
	_check(_ids(_player.weapons.loadout) == [ladder.weapons[-1].id], "en el último nivel solo se lleva esa arma")
	_player.weapons.killed.emit(target_health, DamageInfo.make(100.0, ladder.weapons[-1].id, _player))
	await _frames(2)
	_check(won[0] == _player, "una baja con la última arma gana")
	_check(mode.phase == PHASE_ENDED and mode.winner == _player, "la partida termina con un ganador")
	_check(_player.weapons.locked, "en la pantalla de fin no se dispara")
	_check(mode.get_total_kills(_player) >= 5, "se cuentan las bajas de la partida (%d)" % mode.get_total_kills(_player))

	# Reinicio automático.
	await _frames(int(mode.end_screen_time * 66) + 5)
	_check(mode.phase == PHASE_COUNTDOWN and mode.get_level(_player) == 0, "tras la pantalla de fin se reinicia desde el nivel 1")
	_check(mode.get_total_kills(_player) == 0 and mode.winner == null, "el reinicio borra bajas y ganador")
	await _frames(int(mode.countdown_time * 66) + 5)

	# Muertes y límite de tiempo: gana quien vaya más alto.
	_player.health.kill(DamageInfo.make(100.0, DamageInfo.CAUSE_VOID))
	_check(mode.get_deaths(_player) == 1, "se cuentan las muertes")
	await _frames(int(_player.respawn_delay * 66) + 5)
	mode._set_level(victim, 4)
	mode.match_time = mode.time_limit - 0.05
	await _frames(10)
	_check(mode.phase == PHASE_ENDED and mode.winner == victim, "al acabarse el tiempo gana quien va más alto")

	# Terminar devuelve las armas libres.
	mode.stop()
	_check(not mode.active and _player.weapons.loadout.size() == free_count, "al terminar se recuperan todas las armas")
	victim.queue_free()


func _ids(weapons: Array) -> Array:
	return weapons.map(func(w: WeaponData) -> StringName: return w.id)


func _aim_at(point: Vector3) -> void:
	_player._update_head(0.0)
	var eye: Vector3 = _player.get_camera().global_position
	var dir := (point - eye).normalized()
	_player._yaw = atan2(-dir.x, -dir.z)
	_player._pitch = asin(dir.y)
	_player._punch = Vector2.ZERO
	_player._update_head(0.0)


func _teleport(pos: Vector3) -> void:
	_player.set_noclip(false)
	_player.global_position = pos
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
