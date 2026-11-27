extends SceneTree
## Prueba de Red vs Blue (D-038). Primero las reglas sin red (requisitos, sets
## de armas por equipo, puntos de aparición por bando, textos) y después una
## partida 2 contra 2 de verdad: este proceso es el host (rojo) y lanza tres
## clientes (tests/net_red_vs_blue_helper.gd). Se comprueba el reparto de
## equipos, los sets de armas, que no hay fuego amigo, que las bajas suman al
## equipo, el empate por tiempo y la victoria al llegar a la meta.
##
## Uso: godot --headless --script tests/test_red_vs_blue.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const MAP := "res://scenes/maps/test_map.tscn"
const PORT := 27993
const GO := "user://prueba_rvb_go.txt"
const PLAYING := 2
const ENDED := 3
const RED := 1
const BLUE := 2
const CLIENTS := 3

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_rules()
	await _spawns()
	await _match()
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _rules() -> void:
	_check(GameModes.has(&"rvb") and GameModes.has_teams(&"rvb") and not GameModes.has_teams(&"ffa"), "existe Red vs Blue y es por equipos")
	_check("al menos 4" in GameModes.start_problem(&"rvb", 3), "con 3 no se puede empezar")
	_check("par" in GameModes.start_problem(&"rvb", 5), "con 5 tampoco (impar)")
	_check(GameModes.start_problem(&"rvb", 4) == "" and GameModes.start_problem(&"rvb", 8) == "", "con 4 u 8 sí")
	_check(GameModes.continue_problem(&"rvb", 5) == "" and GameModes.continue_problem(&"rvb", 3) != "", "una partida empezada sigue con 5 pero no con 3")
	_check(GameModes.team_kill_goal(&"rvb", 2) == 20 and GameModes.team_kill_goal(&"rvb", 4) == 40, "la meta es 10 bajas por jugador del equipo más grande")
	_check(not GameModes.info(&"rvb").friendly_fire, "sin fuego amigo")

	# Se cargan aquí y no por su class_name: usan los autoloads, que aún no
	# existen cuando se compila esta prueba.
	var gun_game: GDScript = load("res://scripts/game/gun_game_mode.gd")
	var end_window: GDScript = load("res://scenes/ui/match_end_window.gd")
	var ladder: GunGameLadder = load("res://data/gun_game/clasica.tres")
	var a: Dictionary = gun_game.build_team_sets(ladder, 1234)
	var b: Dictionary = gun_game.build_team_sets(ladder, 1234)
	_check(str(a) == str(b), "misma semilla, mismos sets")
	var distinct := true
	var shaped := true
	var varied := {}
	for seed_value in 40:
		var sets: Dictionary = gun_game.build_team_sets(ladder, seed_value)
		var red: Array = sets[RED]
		var blue: Array = sets[BLUE]
		distinct = distinct and red[0] != blue[0]
		for set_weapons: Array in [red, blue]:
			shaped = shaped and set_weapons.size() == 2 and set_weapons[0].category != WeaponData.Category.PISTOL \
				and not set_weapons[0].is_melee() and set_weapons[1].category == WeaponData.Category.PISTOL
		varied[red[0].id] = true
	_check(distinct, "los dos equipos tienen armas principales distintas")
	_check(shaped, "cada set es un arma principal y una pistola")
	_check(varied.size() >= 3, "el arma principal cambia de una ronda a otra (%d distintas)" % varied.size())

	_check(end_window.team_result(RED, RED) == "¡Ganó tu equipo!", "fin: ganó tu equipo")
	_check(end_window.team_result(RED, BLUE) == "Ganó el equipo rojo", "fin: ganó el otro equipo")
	_check(end_window.team_result(0, BLUE) == "Empate", "fin: empate")


func _spawns() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	for tag: StringName in [&"", &"red", &"blue"]:
		var point := SpawnPoint.new()
		point.team = tag
		point.name = "Spawn_%s" % (tag if tag != &"" else &"any")
		holder.add_child(point)
	await process_frame
	var picks := {}
	for tag: StringName in [&"", &"red", &"blue"]:
		picks[tag] = SpawnPoint.pick(self, [], tag).team
	_check(picks[&""] == &"" and picks[&"red"] == &"red" and picks[&"blue"] == &"blue", "cada bando aparece en sus puntos y el FFA en los sin bando")
	holder.get_node("Spawn_red").queue_free()
	await process_frame
	_check(SpawnPoint.pick(self, [], &"red").team == &"", "si el mapa no tiene puntos de un bando se usan los sin bando")
	holder.queue_free()
	await process_frame


func _match() -> void:
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	var achievements: Node = root.get_node("Achievements")
	settings.save_path = "user://opciones_prueba.cfg"
	settings.reset_to_defaults()
	settings.player_name = "Host"
	achievements.save_path = "user://logros_prueba_host.cfg"
	achievements.reset_progress()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GO))
	for role in range(1, CLIENTS + 1):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://prueba_rvb_%d.txt" % role))

	_check(network.host(PORT, &"rvb") == "", "se abre un servidor de Red vs Blue")
	_check(network.my_team() == RED, "el host es del equipo rojo")
	change_scene_to_file(MAP)
	await _frames(5)
	var net: Node = current_scene.get_node("NetPlayers")
	var mode: Node = current_scene.get_node("GunGame")
	mode.countdown_time = 0.5
	mode.end_screen_time = 2.0
	mode.start()
	_check(not mode.active, "solo no se puede empezar")

	var pids: Array[int] = []
	for role in range(1, CLIENTS + 1):
		var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/net_red_vs_blue_helper.gd", "--", str(PORT), str(role)]
		pids.append(OS.create_process(OS.get_executable_path(), args))
		# Uno por uno, así el reparto de equipos es siempre el mismo.
		var count := role
		_check(await _wait(func() -> bool: return net.remote_count() == count, 30.0), "entra el cliente %d" % role)
	var red: Array = network.team_members(RED)
	var blue: Array = network.team_members(BLUE)
	_check(red.size() == 2 and blue.size() == 2, "quedan dos rojos y dos azules")
	if red.size() != 2 or blue.size() != 2:
		_finish(pids)
		return
	var rows: Array = current_scene.get_node("HUD/PlayerList").rows_data()
	_check(rows.size() == 4 and rows[0].team == RED and rows[3].team == BLUE, "la lista (Tab) muestra los equipos")
	await create_timer(1.0).timeout

	mode.start()
	_check(mode.active and mode.teams, "con cuatro el host empieza Red vs Blue")
	_check(await _wait(func() -> bool: return mode.phase == PLAYING, 5.0), "termina la cuenta atrás")
	var player: Node3D = get_first_node_in_group("player")
	var ids: Array = []
	for weapon in player.weapons.loadout:
		ids.append(weapon.id)
	_check(ids.size() == 3 and ids[0] == mode.team_set(RED)[0].id and ids[2] == &"knife", "el host lleva el set rojo más el cuchillo")
	_check(player.avatar.team == RED, "la polera del host es roja")
	_check(mode.team_goal == 20, "la meta es 20 bajas")
	var hud_text: String = current_scene.get_node("HUD/GunGame").text
	_check("EQUIPO ROJO" in hud_text and "ROJO 0 - 0 AZUL" in hud_text, "el HUD muestra el equipo y el marcador")
	var all_in := await _wait(func() -> bool:
		for id: int in network.players:
			if id != 1 and not mode.remote_stats.has(id):
				return false
		return true, 15.0)
	_check(all_in, "los tres clientes se suman a la partida")

	# Sin fuego amigo: el compañero no recibe daño.
	var hits := [0]
	player.weapons.hit.connect(func(_t: Health, _a: float, _i: DamageInfo) -> void: hits[0] += 1)
	var mate: Node = net.get_remote(red.filter(func(id: int) -> bool: return id != 1)[0])
	await _shoot_at(player, net, mate, 3)
	await create_timer(1.0).timeout
	_check(hits[0] == 0 and not mate.is_dead, "las balas no dañan a un compañero")

	# El host mata a un azul: suma al rojo.
	var enemy: Node = net.get_remote(blue[-1])
	for i in 8:
		if mode.get_team_kills(RED) > 0:
			break
		await _shoot_at(player, net, enemy, 1)
		await create_timer(0.4).timeout
	_check(await _wait(func() -> bool: return mode.get_team_kills(RED) == 1, 5.0), "la baja del host suma una al equipo rojo")
	_check(hits[0] > 0, "y a un enemigo sí le da")

	# Un azul acuchilla al host: suma al azul (llega por el progreso del cliente).
	player.health.health = 10.0
	FileAccess.open(GO, FileAccess.WRITE).store_string("go")
	_check(await _wait(func() -> bool: return player.is_dead, 25.0), "un azul acuchilla al host")
	_check(await _wait(func() -> bool: return mode.get_team_kills(BLUE) == 1, 5.0), "y suma una al equipo azul")
	await _frames(2)
	_check("ROJO 1 - 1 AZUL" in current_scene.get_node("HUD/GunGame").text, "el marcador del HUD sube")

	# Se acaba el tiempo con 1 a 1: empate.
	mode.time_limit = mode.match_time + 0.3
	_check(await _wait(func() -> bool: return mode.phase == ENDED, 5.0), "se acaba el tiempo")
	mode.time_limit = 600.0
	await _frames(2)
	_check(mode.winner_team == 0 and mode.winner == null, "empate: no gana nadie")
	_check(current_scene.get_node("HUD/MatchEnd")._winner_label.text == "Empate", "la ventana de fin dice Empate")

	# Nueva partida: el rojo llega a la meta.
	_check(await _wait(func() -> bool: return mode.phase == PLAYING, 8.0), "se reinicia sola")
	_check(mode.get_team_kills(RED) == 0 and mode.get_team_kills(BLUE) == 0, "el marcador vuelve a cero")
	mode._add_team_kill(RED, mode.team_goal)
	_check(mode.phase == ENDED and mode.winner_team == RED and mode.winner == player, "el rojo llega a la meta y gana")
	await _frames(2)
	_check(current_scene.get_node("HUD/MatchEnd")._winner_label.text == "¡Ganó tu equipo!", "la ventana de fin del host dice ¡Ganó tu equipo!")

	for role in range(1, CLIENTS + 1):
		await _read_client(role)
	_finish(pids)


func _shoot_at(player: Node3D, net: Node, target: Node3D, shots: int) -> void:
	await _wait(func() -> bool: return not target.is_dead and not target.is_crouching, 10.0)
	player.global_position = target.global_position + Vector3(0, 0, 3)
	player.velocity = Vector3.ZERO
	await _frames(3)
	for i in shots:
		var eye: Vector3 = player.global_position + Vector3(0, 1.2, 0)
		var head: Vector3 = target.global_position + Vector3(0, 1.3, 0)
		net.send_shot(&"akm", eye, PackedVector3Array([(head - eye).normalized()]), false, false)
		await create_timer(0.3).timeout


func _read_client(role: int) -> void:
	var path := "user://prueba_rvb_%d.txt" % role
	var done := await _wait(func() -> bool: return FileAccess.file_exists(path), 30.0)
	_check(done, "el cliente %d terminó su parte" % role)
	if not done:
		return
	await create_timer(0.2).timeout
	for line in FileAccess.get_file_as_string(path).strip_edges().split("\n"):
		_check(line.begins_with("OK"), "cliente %d: %s" % [role, line.substr(line.find(" ") + 1).strip_edges()])


func _finish(pids: Array[int]) -> void:
	var network: Node = root.get_node("Network")
	network.leave(false)
	await create_timer(0.5).timeout
	for pid in pids:
		OS.kill(pid)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GO))


func _wait(condition: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await process_frame
	return condition.call()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
