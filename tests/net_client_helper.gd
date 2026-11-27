extends SceneTree
## Ayudante de tests/test_network_players.gd: se une al servidor como
## "Cliente", se para en un punto, se agacha, comprueba que ve al host,
## manda y recibe mensajes de chat, revisa la lista de jugadores y
## escribe el resultado en user://prueba_red_cliente.txt. No se corre solo.

const MAP := "res://scenes/maps/test_map.tscn"
const RESULT := "user://prueba_red_cliente.txt"
const CLIENT_SPOT := Vector3(4.0, 0.05, 10.0)

var _lines: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var port := int(args[0]) if args.size() > 0 else 27998
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	settings.save_path = "user://opciones_prueba_cliente.cfg"
	settings.reset_to_defaults()
	settings.player_name = "Cliente"

	_check(network.join("127.0.0.1:%d" % port) == "", "empieza a conectar")
	var connected := await _wait(func() -> bool: return network.is_online(), 10.0)
	_check(connected, "se conecta al host")
	if connected:
		change_scene_to_file(MAP)
		await _wait(func() -> bool: return current_scene != null and current_scene.has_node("NetPlayers"), 5.0)
		var net: Node = current_scene.get_node("NetPlayers")
		var sees_host := await _wait(func() -> bool: return net.get_remote(1) != null, 10.0)
		_check(sees_host, "ve al host en el mapa")
		if sees_host:
			_check(net.get_remote(1).player_name == "Host", "el host se llama Host")
		await _frames(3)
		var player: Node3D = get_first_node_in_group("player")
		player.global_position = CLIENT_SPOT
		player.velocity = Vector3.ZERO
		Input.action_press("crouch")
		_check(network.send_chat("hola host"), "manda un mensaje")
		var chat: Node = current_scene.get_node("HUD/ChatBox")
		var got := await _wait(func() -> bool: return "Host: hola cliente" in chat.get_lines(), 10.0)
		_check(got, "le llega el mensaje del host")
		var rows: Array = current_scene.get_node("HUD/PlayerList").rows_data()
		_check(rows.size() == 2 and rows[0].host and rows[1].me, "la lista muestra al host y a sí mismo")
		await create_timer(2.5).timeout
		Input.action_release("crouch")
	var file := FileAccess.open(RESULT, FileAccess.WRITE)
	file.store_string("\n".join(_lines))
	file.close()
	network.leave(false)
	await create_timer(0.5).timeout
	quit()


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
	_lines.append(("OK " if condition else "FALLO ") + label)
