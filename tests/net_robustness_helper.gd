extends SceneTree
## Ayudante de tests/test_network_robustness.gd. Según el modo (primer
## argumento después del puerto) hace una cosa y escribe el resultado en
## user://prueba_robustez_<modo>.txt. No se corre solo.
##   old    se une con otra versión y espera que el host lo rechace.
##   leave  se une, carga el mapa y se va a mitad de partida.
##   crash  se une, carga el mapa y se queda (la prueba lo mata).
##   stay   se une, carga el mapa y espera a que el host cierre.

const MAP := "res://scenes/maps/test_map.tscn"
const MENU := "res://scenes/ui/main_menu.tscn"

var _lines: PackedStringArray = []
var _mode := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var port := int(args[0]) if args.size() > 0 else 27997
	_mode = args[1] if args.size() > 1 else "leave"
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	settings.save_path = "user://opciones_prueba_robustez.cfg"
	settings.reset_to_defaults()
	settings.player_name = "Cliente"
	if _mode == "old":
		network.version_override = "0.0.1"

	var failed := [""]
	network.join_failed.connect(func(reason: String) -> void: failed[0] = reason)
	_check(network.join("127.0.0.1:%d" % port) == "", "empieza a conectar")

	if _mode == "old":
		var rejected := await _wait(func() -> bool: return failed[0] != "", 10.0)
		_check(rejected and "0.0.1" in failed[0] and "misma" in failed[0], "el host lo rechaza por la versión (%s)" % failed[0])
		_check(not network.is_online(), "no queda conectado")
		_finish(network)
		return

	var connected := await _wait(func() -> bool: return network.is_online(), 10.0)
	_check(connected, "se conecta al host")
	_check(String(network.mode_id) == "ffa" and "FFA" in network.describe(), "recibe el modo del servidor (%s)" % network.describe())
	if not connected:
		_finish(network)
		return
	change_scene_to_file(MAP)
	var loaded := await _wait(func() -> bool: return current_scene != null and current_scene.has_node("NetPlayers"), 5.0)
	_check(loaded, "carga el mapa")
	var net: Node = current_scene.get_node("NetPlayers")
	_check(await _wait(func() -> bool: return net.get_remote(1) != null, 10.0), "ve al host")

	match _mode:
		"leave":
			var mode: Node = current_scene.get_node("GunGame")
			_check(await _wait(func() -> bool: return mode.active, 10.0), "se suma a la partida en curso")
			await create_timer(1.5).timeout
			network.leave(false)
			_check(not network.is_online(), "sale del servidor")
		"crash":
			_check(true, "queda esperando")
			_save()
			await create_timer(60.0).timeout
		"stay":
			var back := await _wait(func() -> bool: return current_scene != null and current_scene.scene_file_path == MENU, 20.0)
			_check(back, "vuelve al menú cuando el host cierra")
			if back:
				await _frames(3)
				var status: Label = current_scene.find_child("Status", true, false)
				_check(status != null and status.text == "El host cerró el servidor.", "el menú dice que el host cerró (%s)" % (status.text if status else "?"))
				_check(network.disconnect_reason == "", "el aviso se muestra una sola vez")
	_finish(network)


func _finish(network: Node) -> void:
	_save()
	network.leave(false)
	await create_timer(0.3).timeout
	quit()


func _save() -> void:
	var file := FileAccess.open("user://prueba_robustez_%s.txt" % _mode, FileAccess.WRITE)
	file.store_string("\n".join(_lines))
	file.close()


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
	_lines.append(("OK    " if condition else "FALLO ") + label)
