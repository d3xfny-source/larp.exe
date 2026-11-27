extends SceneTree
## Prueba de los logros: lista de datos, conteo en una partida de Gun Game,
## avisos, guardado local y ventana del menú.
##
## Uso: godot --headless --script tests/test_achievements.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const STATS := ["kills", "knife_kills", "headshots", "wins", "matches", "flawless_wins", "comeback_wins", "best_streak", "knifed", "top_speed", "levels_up",
	"konami", "void_falls", "missing_models", "bsod", "pacifist", "jedi", "speedrun", "rage_quits", "lag_wins", "vibe_coding"]
const PHASE_PLAYING := 2

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var achievements: Node = root.get_node("Achievements")
	achievements.save_path = "user://logros_prueba.cfg"
	achievements.reset_progress()
	_check(not achievements.has_human_rival(), "sin red no hay rival humano: los logros de ganar no cuentan")
	# El resto de la prueba juega contra blancos, así que se apaga esa regla.
	achievements.require_human_rival = false
	_test_data(achievements)
	await _test_match(achievements)
	await _test_specials(achievements)
	await _test_window(achievements)
	achievements.reset_progress()
	print("")
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_data(achievements: Node) -> void:
	_check(achievements.list.size() >= 10, "se cargan los logros (%d)" % achievements.list.size())
	var ids := {}
	var bad := []
	for a: Dictionary in achievements.list:
		ids[a.id] = true
		if not a.stat in STATS or a.goal < 1 or a.name.is_empty() or a.description.is_empty():
			bad.append(a.id)
	_check(ids.size() == achievements.list.size(), "no hay logros repetidos")
	_check(bad.is_empty(), "todos tienen nombre, descripción, estadística válida y meta (%s)" % [bad])


func _test_match(achievements: Node) -> void:
	change_scene_to_file("res://scenes/maps/test_map.tscn")
	await _frames(10)
	var player: Node = get_first_node_in_group("player")
	var mode: Node = get_first_node_in_group(&"game_mode")
	var toast: Node = current_scene.find_children("AchievementToast", "", true, false)[0]
	var target: Health = current_scene.find_child("PracticeTarget2", true, false).get_node("Health")
	await _frames(20)

	# Fuera de partida no cuenta.
	player.weapons.killed.emit(target, DamageInfo.make(100.0, &"usp", player))
	_check(achievements.get_stat("kills") == 0, "fuera de una partida las bajas no cuentan")

	var unlocked := []
	achievements.unlocked.connect(func(a: Dictionary) -> void: unlocked.append(a.id))
	mode.start()
	mode._set_phase(PHASE_PLAYING)
	await _frames(2)

	var head := DamageInfo.make(100.0, &"usp", player)
	head.zone = &"head"
	player.weapons.killed.emit(target, head)
	await _frames(3)
	_check(achievements.get_stat("kills") == 1 and achievements.get_stat("headshots") == 1, "una baja a la cabeza cuenta como baja y como tiro a la cabeza")
	_check("first_blood" in unlocked and "headhunter" in unlocked, "se desbloquean Primera sangre y Al cráneo")
	_check(toast.is_showing(), "sale el aviso de logro desbloqueado")
	_check(achievements.get_stat("levels_up") == 1, "subir de nivel cuenta")

	player.weapons.killed.emit(target, DamageInfo.make(100.0, mode.ladder.melee.id, player))
	await _frames(3)
	_check(achievements.is_unlocked("sharp"), "una baja con cuchillo desbloquea Afilado")
	for i in 3:
		player.weapons.killed.emit(target, DamageInfo.make(100.0, &"akm", player))
		await _frames(3)
	_check(achievements.get_stat("best_streak") == 5 and achievements.is_unlocked("streak_5"), "5 bajas sin morir desbloquean En racha")

	# Que te bajen con el cuchillo y luego ganar: Humillado y Remontada.
	mode._set_level(player, 1)
	await _frames(2)
	_check(achievements.is_unlocked("humiliated"), "bajar de nivel desbloquea Humillado")
	mode._set_level(player, mode.round_ladder.level_count() - 1)
	player.weapons.killed.emit(target, DamageInfo.make(100.0, mode.ladder.melee.id, player))
	await _frames(3)
	_check(mode.winner == player and achievements.get_stat("wins") == 1 and achievements.get_stat("matches") == 1, "ganar cuenta la victoria y la partida")
	_check(achievements.is_unlocked("champion") and achievements.is_unlocked("flawless") and achievements.is_unlocked("comeback"), "ganar sin morir y tras el cuchillo desbloquea Campeón, Sin despeinarse y Remontada")

	# Guardado local.
	var count: int = achievements.unlocked_count()
	achievements.load_progress()
	_check(achievements.unlocked_count() == count and achievements.get_stat("kills") == 6, "los logros y estadísticas se recuperan del archivo (%d logros)" % count)
	mode.stop()


func _test_specials(achievements: Node) -> void:
	achievements.reset_progress()
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")

	# Konami en el menú principal.
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await _frames(10)
	for key in [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFT]:
		_key(key)
		await _frames(1)
	_check(not achievements.is_unlocked("konami"), "el código a medias no cuenta")
	_key(KEY_RIGHT)
	await _frames(2)
	_check(achievements.is_unlocked("konami"), "↑↑↓↓←→←→ en el menú desbloquea Konami")

	change_scene_to_file("res://scenes/maps/test_map.tscn")
	await _frames(10)
	var player: Node = get_first_node_in_group("player")
	var mode: Node = get_first_node_in_group(&"game_mode")
	var target: Health = current_scene.find_child("PracticeTarget2", true, false).get_node("Health")
	await _frames(20)

	# Noclip: caer al vacío (la zona de muerte del pozo).
	player.health.kill(DamageInfo.make(1000.0, DamageInfo.CAUSE_VOID))
	await _frames(2)
	_check(achievements.is_unlocked("noclip"), "caer al vacío desbloquea Noclip")
	await _frames(int(player.respawn_delay * 66) + 10)

	# Error 404: acercarse al objeto sin modelo.
	var missing: Node3D = current_scene.get_node("MissingModel")
	player.global_position = missing.global_position + Vector3(1.2, 0.05, 0)
	player.velocity = Vector3.ZERO
	await _frames(10)
	_check(achievements.is_unlocked("error_404"), "acercarse al objeto sin modelo desbloquea Error 404")

	# Partida sin matar a nadie: Where is my sandwich?
	mode.start()
	mode._set_phase(PHASE_PLAYING)
	await _frames(2)
	# Gana otro (un blanco de práctica hace de rival) y el jugador no mató a nadie.
	mode.player_won.emit(target.get_parent())
	await _frames(2)
	_check(achievements.is_unlocked("sandwich"), "terminar una partida sin bajas desbloquea Where is my sandwich?")

	# Pantalla azul: 7 muertes en la misma partida.
	mode.restart()
	mode._set_phase(PHASE_PLAYING)
	await _frames(2)
	for i in 7:
		player.health.kill(DamageInfo.make(1000.0, &"akm", null))
		await _frames(2)
		player.respawn()
		await _frames(2)
	_check(achievements.is_unlocked("bsod"), "morir 7 veces en una partida desbloquea Pantalla azul de la muerte")
	var gag := current_scene.find_children("BsodGag", "", true, false)
	_check(gag.size() == 1 and gag[0].find_child("Blue", true, false) != null, "sale la pantalla azul con la carita feliz")
	await create_timer(2.6).timeout
	_check(current_scene.find_children("BsodGag", "", true, false).is_empty(), "la pantalla azul se va sola")

	# Jedi, Speedrun y Lag Master: ganar rápido, a cuchillo y con pocos FPS.
	mode.restart()
	mode._set_phase(PHASE_PLAYING)
	await _frames(2)
	achievements.debug_fps = 12
	mode.match_time = 30.0
	mode._set_level(player, mode.round_ladder.level_count() - 1)
	player.weapons.killed.emit(target, DamageInfo.make(100.0, mode.ladder.melee.id, player))
	await _frames(3)
	achievements.debug_fps = -1
	_check(mode.winner == player, "se gana la partida")
	_check(achievements.is_unlocked("jedi"), "ganar solo con cuchillo desbloquea el logro jedi")
	_check(achievements.is_unlocked("speedrun"), "ganar en el primer 20 % del tiempo desbloquea I'm John Speedrun")
	_check(achievements.is_unlocked("lag_master"), "ganar con menos de 20 FPS desbloquea Lag Master")
	mode.stop()

	# Rage Quit: morir en un servidor y salir.
	network.host(27998)
	await _frames(2)
	player.health.kill(DamageInfo.make(1000.0, &"akm", null))
	await _frames(2)
	network.leave(true)
	await _frames(10)
	_check(achievements.is_unlocked("rage_quit"), "salir del servidor después de morir desbloquea Rage Quit")
	settings.set_value("host_port", 7777)


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	Input.parse_input_event(event)
	var up := event.duplicate()
	up.pressed = false
	Input.parse_input_event(up)


func _test_window(achievements: Node) -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await _frames(10)
	var window: Node = current_scene._achievements
	window.open()
	await _frames(3)
	_check(window.visible, "el botón Logros abre la ventana")
	var summary: String = window._summary.text
	_check(summary.begins_with(str(achievements.unlocked_count())), "la ventana dice cuántos hay (%s)" % summary)
	var texts := []
	for label in window._rows.find_children("*", "Label", true, false):
		texts.append(label.text)
	_check("???" in texts, "los ocultos sin conseguir salen como ???")
	_check("Especiales" in texts and "Konami" in texts, "los especiales tienen su propia sección")
	_check(texts.any(func(t: String) -> bool: return t.ends_with(" / 100")), "muestra el progreso de los que tienen meta")
	window.close()
	_check(not window.visible, "se cierra")


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
