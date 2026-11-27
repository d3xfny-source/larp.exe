extends SceneTree
## Ayudante de tests/test_red_vs_blue.gd: un cliente de la partida 2 contra 2.
## Recibe su equipo y su set de armas y, si es el 1 (azul), acuchilla al host
## cuando el host se lo pide. Espera a que gane el equipo rojo y escribe el
## resultado en user://prueba_rvb_<n>.txt. No se corre solo.

const MAP := "res://scenes/maps/test_map.tscn"
const GO := "user://prueba_rvb_go.txt"
const PLAYING := 2
const ENDED := 3
const RED := 1
const BLUE := 2

var _lines: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var port := int(args[0]) if args.size() > 0 else 27993
	var role := int(args[1]) if args.size() > 1 else 1
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	var achievements: Node = root.get_node("Achievements")
	settings.save_path = "user://opciones_prueba_rvb_%d.cfg" % role
	settings.reset_to_defaults()
	settings.player_name = "Cliente%d" % role
	achievements.save_path = "user://logros_prueba_rvb_%d.cfg" % role
	achievements.reset_progress()

	network.join("127.0.0.1:%d" % port)
	var connected := await _wait(func() -> bool: return network.is_online(), 10.0)
	_check(connected, "se conecta al host")
	if connected:
		_check(network.mode_id == &"rvb", "recibe el modo Red vs Blue")
		change_scene_to_file(MAP)
		await _wait(func() -> bool: return current_scene != null and current_scene.has_node("GunGame"), 5.0)
		await _play(role)
	var file := FileAccess.open("user://prueba_rvb_%d.txt" % role, FileAccess.WRITE)
	file.store_string("\n".join(_lines))
	file.close()
	achievements.reset_progress()
	network.leave(false)
	await create_timer(0.5).timeout
	quit()


func _play(role: int) -> void:
	var network: Node = root.get_node("Network")
	var mode: Node = current_scene.get_node("GunGame")
	var net: Node = current_scene.get_node("NetPlayers")
	var expected := BLUE if role % 2 == 1 else RED
	var started := await _wait(func() -> bool: return mode.active and mode.phase == PLAYING, 40.0)
	_check(started and mode.teams, "recibe la partida por equipos")
	if not started:
		return
	_check(network.my_team() == expected, "queda en el equipo %s" % ("azul" if expected == BLUE else "rojo"))
	var player: Node3D = get_first_node_in_group("player")
	var ids: Array = []
	for weapon in player.weapons.loadout:
		ids.append(weapon.id)
	var want: Array = []
	for weapon in mode.team_set(expected):
		want.append(weapon.id)
	want.append(&"knife")
	_check(ids == want, "lleva el set de armas de su equipo (%s)" % [ids])
	_check(player.avatar.team == expected, "su polera es de su equipo")
	var colors_ok := await _wait(func() -> bool:
		for id: int in network.players:
			var remote: Node = net.get_remote(id)
			if id != network.my_id() and (remote == null or remote.body.team != network.team_of(id)):
				return false
		return true, 10.0)
	_check(colors_ok, "ve a los demás con la polera de su equipo")
	_check(mode.team_goal == 20, "la meta es de 20 bajas (2 contra 2)")

	if role == 1:
		var go := await _wait(func() -> bool: return FileAccess.file_exists(GO), 40.0)
		_check(go, "el host pide que lo acuchille")
		var host_body: Node3D = net.get_remote(1)
		for i in 10:
			if host_body.is_dead:
				break
			player.global_position = host_body.global_position + Vector3(0, 0, -1.2)
			player.velocity = Vector3.ZERO
			await create_timer(0.6).timeout
			var eye: Vector3 = player.global_position + Vector3(0, 1.2, 0)
			var chest: Vector3 = host_body.global_position + Vector3(0, 0.9, 0)
			net.send_shot(&"knife", eye, PackedVector3Array([(chest - eye).normalized()]), true, true)
		var scored := await _wait(func() -> bool: return mode.get_team_kills(BLUE) == 1, 10.0)
		_check(scored, "su baja suma una al equipo azul")

	var tie := await _wait(func() -> bool: return mode.phase == ENDED, 40.0)
	_check(tie and mode.winner_team == 0, "la primera partida termina en empate por tiempo")
	var red_won := await _wait(func() -> bool: return mode.phase == ENDED and mode.winner_team == RED, 40.0)
	_check(red_won, "gana el equipo rojo")
	for i in 2:
		await process_frame
	var text: String = current_scene.get_node("HUD/MatchEnd")._winner_label.text
	_check(text == ("¡Ganó tu equipo!" if expected == RED else "Ganó el equipo rojo"), "la ventana de fin dice \"%s\"" % text)
	_check((mode.winner == player) == (expected == RED), "solo el equipo rojo cuenta como ganador")


func _wait(condition: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await process_frame
	return condition.call()


func _check(condition: bool, label: String) -> void:
	_lines.append(("OK " if condition else "FALLO ") + label)
