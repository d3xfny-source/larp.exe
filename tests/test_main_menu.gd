extends SceneTree
## Prueba del menú principal y de la conexión en red (crear servidor y unirse).
##
## Uso: godot --headless --script tests/test_main_menu.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const MENU := "res://scenes/ui/main_menu.tscn"
const MAP := "res://scenes/maps/gg_azotea.tscn"
const PORT := 27999
# Estados de Network.State (sin nombrar la clase: usa autoloads).
const OFFLINE := 0
const HOSTING := 1

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings: Node = root.get_node("Settings")
	var network: Node = root.get_node("Network")
	settings.save_path = "user://opciones_prueba.cfg"
	settings.reset_to_defaults()
	_test_addresses(network)
	_test_names(settings)
	_test_chat_text(network)

	change_scene_to_file(MENU)
	await _frames(10)
	_check(current_scene != null and current_scene.name == "MainMenu", "se abre el menú principal")
	var menu: Node = current_scene
	_check(menu.has_node("Background") and menu.find_child("Logo", true, false) != null, "el menú tiene el fondo y el logo de LARP.EXE")
	var icon_path: String = ProjectSettings.get_setting("application/config/icon")
	_check(icon_path == "res://assets/branding/icon.png" and ResourceLoader.exists(icon_path), "el ícono del juego es el de LARP.EXE")
	_check(FileAccess.file_exists("res://assets/branding/icon.ico"), "hay ícono .ico para el ejecutable de Windows")

	# Nombre.
	menu._name.text = "  Dexgar  "
	menu._name.text_changed.emit(menu._name.text)
	_check(settings.player_name == "Dexgar", "el nombre se guarda limpio (%s)" % settings.player_name)
	settings.load_settings()
	_check(settings.player_name == "Dexgar", "el nombre se recupera de opciones.cfg")

	# Errores al unirse sin dirección o con un puerto malo.
	menu._address.text = ""
	menu._on_join_pressed()
	_check(network.state == OFFLINE and not menu._status.text.is_empty() and menu._status.text != "Listo.", "sin dirección avisa en vez de conectar")
	menu._port.text = "99999"
	menu._on_host_pressed()
	_check(network.state == OFFLINE and "puerto" in menu._status.text, "un puerto fuera de rango avisa")

	# Unirse a un servidor que no existe: se rinde con un aviso claro.
	menu._address.text = "127.0.0.1:%d" % (PORT + 1)
	menu._on_join_pressed()
	_check(network.state == 2 and menu._join_button.disabled, "al unirse se muestra que está conectando")
	network._timeout = 0.3
	await create_timer(0.8).timeout
	_check(network.state == OFFLINE and not menu._join_button.disabled, "si no responde, se rinde y deja volver a intentar")
	_check("tiempo" in menu._status.text or "conectar" in menu._status.text, "el aviso explica qué pasó (%s)" % menu._status.text)
	_check(settings.last_address == "127.0.0.1:%d" % (PORT + 1), "se recuerda la última dirección")

	# Opciones desde el menú.
	menu._options.open()
	await _frames(2)
	_check(menu._options.visible and not menu._options._to_menu.visible, "Opciones abre el menú de opciones, sin el botón de volver al menú")
	menu._options.close()
	await _frames(2)

	# Crear servidor: abre el puerto y carga el mapa.
	menu._port.text = str(PORT)
	menu._on_host_pressed()
	_check(network.state == HOSTING and root.multiplayer.is_server(), "crear servidor abre un host ENet")
	await _frames(20)
	_check(current_scene != null and current_scene.scene_file_path == MAP, "al crear el servidor se carga el mapa")
	_check(settings.host_port == PORT, "se recuerda el puerto")

	# Un cliente de verdad se conecta al servidor.
	var client := ENetMultiplayerPeer.new()
	client.create_client("127.0.0.1", PORT)
	var connected := [false]
	root.multiplayer.peer_connected.connect(func(_id: int) -> void: connected[0] = true)
	for i in 200:
		client.poll()
		await process_frame
		if connected[0] and client.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			break
	_check(connected[0] and client.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED, "un cliente se conecta al servidor por la red")
	client.close()

	var hud_text: String = current_scene.find_children("*", "CanvasLayer", true, false).filter(func(n: Node) -> bool: return n.has_method("_on_kill"))[0]._status_label.text
	_check("SERVIDOR" in hud_text, "el HUD muestra que se es el servidor (%s)" % hud_text)

	# Volver al menú cierra el servidor.
	var pause: Node = current_scene.find_children("PauseMenu", "", true, false)[0]
	pause.open()
	await _frames(2)
	_check(pause._to_menu.visible, "en partida, el menú de pausa ofrece volver al menú principal")
	pause._to_menu.pressed.emit()
	await _frames(20)
	_check(network.state == OFFLINE and root.multiplayer.multiplayer_peer is OfflineMultiplayerPeer, "volver al menú cierra el servidor")
	_check(current_scene != null and current_scene.scene_file_path == MENU, "y vuelve al menú principal")

	# Practicar: el mapa sin red.
	current_scene._on_practice_pressed()
	await _frames(20)
	_check(current_scene.scene_file_path == MAP and network.state == OFFLINE, "Practicar abre el mapa sin red")

	settings.reset_to_defaults()
	settings.set_value("player_name", "Jugador")
	settings.set_value("last_address", "")
	settings.set_value("host_port", 7777)
	print("")
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_addresses(network: Node) -> void:
	var cases := {
		"192.168.1.20": {"host": "192.168.1.20", "port": 7777},
		"192.168.1.20:27015": {"host": "192.168.1.20", "port": 27015},
		" amigo.playit.gg:41234 ": {"host": "amigo.playit.gg", "port": 41234},
		"100.101.102.103": {"host": "100.101.102.103", "port": 7777},
		"[fd7a:115c::1]:7000": {"host": "fd7a:115c::1", "port": 7000},
		"": {},
		"host:abc": {},
		"host:70000": {},
		"dos palabras": {},
	}
	for text: String in cases:
		var got: Dictionary = network.parse_address(text)
		_check(got == cases[text], "dirección '%s' → %s" % [text, got])


func _test_names(settings: Node) -> void:
	_check(settings.clean_name("   ") == "Jugador", "un nombre vacío queda como Jugador")
	_check(settings.clean_name("a".repeat(40)).length() == settings.MAX_NAME_LENGTH, "el nombre se corta a %d letras" % settings.MAX_NAME_LENGTH)


func _test_chat_text(network: Node) -> void:
	_check(network.clean_chat("  hola\nmundo  ") == "hola mundo", "el chat quita saltos de línea y espacios")
	_check(network.clean_chat("x".repeat(300)).length() == network.MAX_CHAT_LENGTH, "el chat corta a %d letras" % network.MAX_CHAT_LENGTH)
	_check(not network.send_chat("hola"), "sin red no se manda el chat")


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
