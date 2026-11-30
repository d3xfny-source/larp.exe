extends SceneTree
## Prueba de los bots (D-043): se mueven por el mapa con la malla de
## navegación, ven, apuntan y matan; juegan el Gun Game; no son el jugador
## (ni la cámara ni los logros); y el relleno de servidores con bots.
##
## Uso: godot --headless --script tests/test_bots.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const PHASE_PLAYING := 2
const BOT_MANAGER := "res://scripts/game/bot_manager.gd"
const BOT_BRAIN := "res://scripts/game/bot_brain.gd"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_s().save_path = "user://test_bots_opciones.cfg"
	_a().save_path = "user://test_bots_logros.cfg"
	await _test_practice()
	await _test_duel_of_bots()
	await _test_fill()
	print("")
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _load_map(map: String, bots: int) -> void:
	load(BOT_MANAGER).practice_override = bots
	change_scene_to_file("res://scenes/maps/%s.tscn" % map)
	for i in 4:
		await process_frame
	await physics_frame


func _bots() -> Array:
	return get_nodes_in_group(&"bot")


func _test_practice() -> void:
	await _load_map("gg_azotea", 3)
	var bots := _bots()
	_check(bots.size() == 3, "Practicar con 3 bots pone 3 bots (%d)" % bots.size())
	var human := get_first_node_in_group(&"player")
	_check(human != null and human.brain == null, "el jugador sigue siendo el único del grupo player")
	_check(get_first_node_in_group(&"bot_nav") != null, "se hornea la malla de navegación")
	var nav: NavigationRegion3D = get_first_node_in_group(&"bot_nav")
	_check(nav != null and nav.navigation_mesh.get_polygon_count() > 10, "la malla tiene polígonos")
	if bots.is_empty():
		return
	var bot = bots[0]
	_check(not bot.get_camera().current, "la cámara del bot no es la de la pantalla")
	_check(get_root().get_camera_3d() == human.get_camera(), "la pantalla sigue en la cámara del jugador")
	_check(not bot.weapons.visible, "el bot no tiene vista en primera persona")
	_check(_a()._player == human, "los logros siguen al jugador, no al bot")
	var names := {}
	for b: Node in bots:
		names[str(b.get_meta(&"display_name", ""))] = true
	_check(names.size() == 3 and str(names.keys()[0]).contains(" ["), "cada bot tiene su nombre y su nivel (%s)" % [names.keys()])

	# Sin enemigos a la vista caminan: el jugador se aparta lejos y se queda quieto.
	human.set_noclip(true)
	human.global_position = Vector3(0, 200, 0)
	var start := {}
	for b in bots:
		start[b] = b.global_position
	for i in 66 * 4:
		await physics_frame
	var moved := 0
	for b in bots:
		if b.global_position.distance_to(start[b]) > 3.0:
			moved += 1
	_check(moved >= 2, "los bots recorren el mapa (%d de 3 se movieron más de 3 m)" % moved)

	# Juegan el Gun Game entre ellos: alguien mata a alguien.
	var mode := get_first_node_in_group(&"game_mode")
	mode.countdown_time = 0.0
	mode.start()
	await physics_frame
	_check(mode.is_playing(bot), "los bots entran a la partida")
	var deaths := 0
	for i in 66 * 40:
		await physics_frame
		deaths = 0
		for b in bots:
			deaths += mode.get_deaths(b)
		if deaths >= 2:
			break
	_check(deaths >= 2, "los bots se matan entre ellos en el Gun Game (%d muertes)" % deaths)
	var kills := 0
	for b in bots:
		kills += mode.get_total_kills(b)
	_check(kills >= 1, "las bajas de los bots cuentan para su nivel (%d bajas)" % kills)
	var board: Array = mode.get_scoreboard()
	_check(board.size() == 4, "la tabla tiene al jugador y a los 3 bots (%d)" % board.size())
	var mine := board.filter(func(row: Dictionary) -> bool: return row.me)
	_check(mine.size() == 1 and mine[0].node == human, "solo la fila del jugador es \"Tú\"")
	mode.stop()

	# Se pueden quitar.
	get_first_node_in_group(&"bot_manager").set_practice_bots(1, 2)
	await process_frame
	await process_frame
	_check(_bots().size() == 1, "set_practice_bots(1) deja un bot (%d)" % _bots().size())
	_check(_bots()[0].brain.difficulty == 2, "y le cambia la dificultad")


## Un bot mata al jugador si lo tiene enfrente.
func _test_duel_of_bots() -> void:
	await _load_map("test_map", 1)
	var human = get_first_node_in_group(&"player")
	var bot = _bots()[0] if not _bots().is_empty() else null
	_check(bot != null, "hay un bot en el mapa de prueba")
	if bot == null:
		return
	bot.brain.difficulty = 2
	# El jugador queda quieto a 8 m del bot, en campo abierto.
	human.global_position = bot.global_position + Basis(Vector3.UP, bot.get_yaw()) * Vector3(0, 0, -8)
	human.end_spawn_protection()
	var died := [false]
	human.health.died.connect(func(info: DamageInfo) -> void: died[0] = info.attacker == bot)
	var hurt := [0.0]
	human.health.damaged.connect(func(amount: float, _info: DamageInfo) -> void: hurt[0] += amount)
	for i in 66 * 15:
		await physics_frame
		if died[0]:
			break
	_check(hurt[0] > 0.0, "el bot le dispara al jugador (%.0f de daño)" % hurt[0])
	_check(died[0], "el bot mata al jugador que tiene enfrente")
	var brain = load(BOT_BRAIN).new(0)
	_check(brain.profile().reaction > load(BOT_BRAIN).new(2).profile().reaction, "el noob reacciona más lento que el pro")
	_check(brain.profile().error > load(BOT_BRAIN).new(1).profile().error, "y apunta peor que el normal")
	# Al azar: salen los tres niveles.
	var seen := {}
	for i in 200:
		seen[load(BOT_BRAIN).new(3).difficulty] = true
	_check(seen.size() == 3 and not seen.has(3), "al azar salen noob, normal y pro (%s)" % [seen.keys()])


## Relleno del servidor: el host agrega bots hasta el número pedido y les deja
## el sitio a los que entran.
func _test_fill() -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 3:
		await process_frame
	var err: String = _n().host(7791, &"ffa", "", 4, 1)
	_check(err == "", "se abre un servidor con bots")
	_check(_n().bot_target() == 4, "rellenar hasta 4")
	_check(_n().bot_ids().is_empty(), "antes de entrar al mapa no hay bots")
	_n().players[1]["ready"] = true
	_n().refill_bots()
	_check(_n().bot_ids().size() == 3, "con el host en el mapa hay 3 bots (%d)" % _n().bot_ids().size())
	_check(_n().human_count() == 1, "y un solo humano")
	_check(_n().peers_in_game().is_empty(), "a los bots no se les manda nada por la red")
	# Entra alguien: sale un bot.
	_n().players[55] = {"name": "Amigo", "ready": false, "team": 0}
	_n().refill_bots()
	_check(_n().bot_ids().size() == 2, "entra un amigo y sale un bot (%d)" % _n().bot_ids().size())
	_n().players.erase(55)
	_n().refill_bots()
	_check(_n().bot_ids().size() == 3, "se va el amigo y vuelve un bot")
	# Lleno de bots: el que entra igual cabe.
	_n().bot_fill = 8
	_n().refill_bots()
	_check(_n().players.size() == 8, "rellenar hasta 8 llena el servidor")
	var problem: String = GameModes.join_problem(_n().mode_id, _n().players.size())
	_check(problem != "", "el servidor se ve lleno")
	_check(_n()._drop_one_bot() and _n().players.size() == 7, "un bot le deja el sitio al que entra")
	_n().leave(false)
	# Red vs Blue: los bots completan equipos parejos.
	_n().host(7792, &"rvb", "", 5, 1)
	_check(_n().bot_target() == 6, "en Red vs Blue rellena a un número par (%d)" % _n().bot_target())
	_n().players[1]["ready"] = true
	_n().refill_bots()
	_check(_n().team_members(GameModes.RED).size() == 3 and _n().team_members(GameModes.BLUE).size() == 3,
		"y reparte los bots en los dos equipos")
	_n().leave(false)
	_n().host(7793, &"1v1", "", 8, 1)
	_check(_n().bot_target() == 2, "en 1v1 solo un bot rival")
	_n().leave(false)
	_n().host(7794, &"ffa", "", 0, 1)
	_n().players[1]["ready"] = true
	_n().refill_bots()
	_check(_n().bot_ids().is_empty(), "sin bots pedidos no hay bots")
	_n().leave(false)


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok  ", what)
	else:
		_failures += 1
		print("  FALLA  ", what)


func _s() -> Node:
	return root.get_node("Settings")


func _n() -> Node:
	return root.get_node("Network")


func _a() -> Node:
	return root.get_node("Achievements")
