extends Node
## Conexión en red: crear servidor (host) o unirse a uno, con ENet.
## El host es la PC de un jugador (D-001). El host lleva la lista de
## jugadores (nombre y si ya cargó el mapa) y la reparte a todos (D-029).
##
## Robustez (D-034): al unirse, el cliente manda su nombre y su versión y solo
## entra al mapa cuando el host lo acepta; con otra versión el host lo rechaza
## con un mensaje. Si el host cierra o se cae, cada cliente vuelve al menú y
## el menú dice por qué (disconnect_reason). ENet da por caído a un PC que no
## responde en PEER_TIMEOUT_MS.

signal hosted
signal joined
signal join_failed(reason: String)
signal left
## La lista de jugadores cambió (alguien entró, salió o terminó de cargar).
signal roster_changed
## Llegó un mensaje de chat. sender_id es 0 para avisos del servidor.
signal chat_received(sender_id: int, sender_name: String, text: String)

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 8
## Segundos de espera al unirse antes de darse por vencido.
const JOIN_TIMEOUT := 8.0
## Mapa de siempre (practicar, pantalla dividida y si no se eligió otro).
const MAP := "res://scenes/maps/gg_azotea.tscn"
## Mapa de prueba oculto, para probar mecánicas. Se abre lanzando el juego con
## `-- --mapa-prueba` (en red, todos tienen que usarlo).
const TEST_MAP := "res://scenes/maps/test_map.tscn"
## Mapas que se pueden jugar. En red los elige el host al crear el servidor
## (D-040) y cada cliente lo recibe; sin red se elige con `-- --mapa <nombre>`.
## gg_india es para 1v1 y 2v2.
const MAPS := ["gg_azotea", "gg_india"]
const MENU := "res://scenes/ui/main_menu.tscn"
## Largo máximo de un mensaje de chat.
const MAX_CHAT_LENGTH := 120
## Cada cuántos segundos el host reparte el ping de todos.
const PING_INTERVAL := 1.0
## Milisegundos sin respuesta para dar por caído a un PC (ENet usa 30 s).
const PEER_TIMEOUT_MS := 8000
## Segundos que el servidor sigue abierto al cerrarlo, para avisar a los clientes.
const CLOSE_GRACE := 0.5
## Segundos que el host espera antes de cortar a un cliente rechazado.
const REJECT_GRACE := 1.0
## Bots (D-043): sus ids de red empiezan aquí (los de ENet son al azar y es
## casi imposible que choquen). Viven solo en el host, que los maneja.
const BOT_ID_BASE := 2000000000
const BOT_NAMES := ["Pancho", "Lucha", "Chema", "Toña", "Beto", "Chuy", "Lupita", "Nacho",
	"Rocío", "Memo", "Paty", "Güero", "Chabela", "Tito", "Fito", "Concha"]

## Las pruebas de mecánicas lo activan para jugar en el mapa de prueba.
static var use_test_map := false
## Mapa del servidor en el que se está (lo elige el host; "" sin red).
static var server_map := ""


## El mapa que se carga al jugar.
static func map_path() -> String:
	var args := OS.get_cmdline_user_args()
	if use_test_map or args.has("--mapa-prueba"):
		return TEST_MAP
	if MAPS.has(server_map):
		return "res://scenes/maps/%s.tscn" % server_map
	var i := args.find("--mapa")
	if i >= 0 and i + 1 < args.size() and MAPS.has(args[i + 1]):
		return "res://scenes/maps/%s.tscn" % args[i + 1]
	return MAP


enum State { OFFLINE, HOSTING, CONNECTING, CONNECTED }

var state: State = State.OFFLINE
## Dirección a la que se está conectando o conectado (host:puerto).
var address := ""
var _timeout := 0.0
## Jugadores conectados: id de red -> {"name": String, "ready": bool, "team": int}.
## "ready" es true cuando ese jugador ya está en el mapa. "team" es su equipo
## (GameModes.RED o BLUE) en los modos con equipos, y NO_TEAM en los demás.
var players := {}
var _ping_timer := 0.0
## Por qué se cortó la última partida en red ("" si se salió uno mismo).
## El menú principal lo muestra y lo borra.
var disconnect_reason := ""
## Servidor que se está cerrando: sigue vivo CLOSE_GRACE segundos para que
## el aviso de cierre llegue a los clientes.
var _closing_peer: ENetMultiplayerPeer
var _closing_time := 0.0
## Modo de juego del servidor (D-037): lo elige el host y lo recibe cada
## cliente al entrar. Sin red es siempre el modo por defecto.
var mode_id: StringName = GameModes.DEFAULT
## Solo para pruebas: hacerse pasar por otra versión del juego.
var version_override := ""
## Solo el host: hasta cuántos jugadores rellena con bots (0 = sin bots) y su
## dificultad. Los bots salen solos cuando entra gente.
var bot_fill := 0
var bot_difficulty := 3
var _next_bot := 0


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed.bind("No se pudo conectar con el servidor."))
	multiplayer.server_disconnected.connect(_on_server_lost)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.peer_connected.connect(_on_peer_connected)


func _notification(what: int) -> void:
	# Cerrar la ventana estando en un servidor también es salir de él.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_online():
		leave(false)


func _process(delta: float) -> void:
	if _closing_peer != null:
		_closing_peer.poll()
		_closing_time -= delta
		if _closing_time <= 0.0:
			_finish_closing()
	if state == State.HOSTING:
		_ping_timer -= delta
		if _ping_timer <= 0.0:
			_ping_timer = PING_INTERVAL
			_share_pings()
	if state == State.CONNECTING:
		_timeout -= delta
		if _timeout <= 0.0:
			_on_failed("Se agotó el tiempo de espera (%d s). Revisa la dirección y que el servidor esté abierto." % JOIN_TIMEOUT)


## Abre un servidor en este PC con ese modo de juego. Devuelve un texto con
## el error, o "" si salió bien.
func host(port: int = DEFAULT_PORT, mode: StringName = GameModes.DEFAULT, map := "", bots := 0, difficulty := 3) -> String:
	leave(false)
	_finish_closing()
	disconnect_reason = ""
	if not GameModes.has(mode):
		return "No existe el modo de juego \"%s\"." % mode
	if map == "":
		map = GameModes.default_map(mode)
	if not MAPS.has(map):
		return "No existe el mapa \"%s\"." % map
	if port < 1 or port > 65535:
		return "El puerto tiene que estar entre 1 y 65535."
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		return "No se pudo abrir el puerto %d (%s). ¿Hay otro servidor abierto?" % [port, error_string(err)]
	multiplayer.multiplayer_peer = peer
	state = State.HOSTING
	mode_id = mode
	server_map = map
	address = "0.0.0.0:%d" % port
	players = {1: {"name": Settings.player_name, "ready": false,
		"team": GameModes.RED if GameModes.has_teams(mode) else GameModes.NO_TEAM}}
	bot_fill = maxi(bots, 0)
	bot_difficulty = difficulty
	_next_bot = 0
	roster_changed.emit()
	print("[red] Servidor abierto en el puerto %d como %s" % [port, Settings.player_name])
	hosted.emit()
	return ""


## Se une a "host:puerto" (IP, nombre de host o dirección de playit.gg).
## Devuelve un texto con el error, o "" si empezó a conectar.
func join(text: String) -> String:
	leave(false)
	disconnect_reason = ""
	var parsed := parse_address(text)
	if parsed.is_empty():
		return "Escribe una dirección, por ejemplo 192.168.1.20 o nombre.playit.gg:12345."
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(parsed.host, parsed.port)
	if err != OK:
		return "No se pudo conectar con %s:%d (%s)." % [parsed.host, parsed.port, error_string(err)]
	multiplayer.multiplayer_peer = peer
	state = State.CONNECTING
	address = "%s:%d" % [parsed.host, parsed.port]
	_timeout = JOIN_TIMEOUT
	return ""


## Versión del juego (la de project.godot) que se compara al unirse.
func game_version() -> String:
	if version_override != "":
		return version_override
	return str(ProjectSettings.get_setting("application/config/version", "dev"))


## Corta la conexión. Con to_menu vuelve al menú principal.
func leave(to_menu := true) -> void:
	var was_online := state != State.OFFLINE
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if state == State.HOSTING and enet != null and not multiplayer.get_peers().is_empty():
		# Avisa a los clientes antes de cerrar, para que sepan por qué vuelven al
		# menú, y deja el servidor abierto un momento para que el aviso salga.
		_host_closing.rpc()
		for id in multiplayer.get_peers():
			enet.get_peer(id).peer_disconnect_later()
		_finish_closing()
		_closing_peer = enet
		_closing_time = CLOSE_GRACE
	elif multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	state = State.OFFLINE
	address = ""
	mode_id = GameModes.DEFAULT
	server_map = ""
	bot_fill = 0
	if not players.is_empty():
		players = {}
		roster_changed.emit()
	if was_online:
		left.emit()
	if to_menu:
		get_tree().change_scene_to_file(MENU)


func _finish_closing() -> void:
	if _closing_peer != null:
		_closing_peer.close()
		_closing_peer = null


func is_online() -> bool:
	return state == State.HOSTING or state == State.CONNECTED


## Id de red de este PC (1 si es el host o si se juega sin red).
func my_id() -> int:
	return multiplayer.get_unique_id()


## Nombre de un jugador conectado.
func player_name(id: int) -> String:
	return players.get(id, {}).get("name", "Jugador")


## Los demás jugadores que ya están en el mapa (a quienes mandar el estado).
func peers_in_game() -> Array[int]:
	var result: Array[int] = []
	var me := my_id()
	for id: int in players:
		if id != me and players[id].get("ready", false) and not is_bot(id):
			result.append(id)
	return result


# --- Bots (D-043) ------------------------------------------------------------

func is_bot(id: int) -> bool:
	return bool(players.get(id, {}).get("bot", false))


func bot_ids() -> Array[int]:
	var result: Array[int] = []
	for id: int in players:
		if is_bot(id):
			result.append(id)
	result.sort()
	return result


## Id de red de un nodo de jugador (Player local o bot, o RemotePlayer); 0 si no es.
func id_of(node: Node) -> int:
	if node == null:
		return 0
	if node.has_method("network_id"):
		return int(node.network_id())
	if node.get("peer_id") != null:
		return int(node.peer_id)
	return 0


## Jugadores de verdad (sin contar los bots).
func human_count() -> int:
	return players.size() - bot_ids().size()


## Cuántos jugadores en total tiene que haber con los bots, según el modo.
func bot_target() -> int:
	if bot_fill <= 0:
		return 0
	var info := GameModes.info(mode_id)
	var target := clampi(bot_fill, int(info.min_players), mini(int(info.max_players), MAX_PLAYERS))
	if info.even_players and target % 2 == 1:
		target += 1 if target < mini(int(info.max_players), MAX_PLAYERS) else -1
	return target


## Solo el host, ya en el mapa: agrega o saca bots hasta llegar a bot_target().
## Devuelve true si cambió algo.
func refill_bots() -> bool:
	if state != State.HOSTING or not players.get(1, {}).get("ready", false):
		return false
	var changed := false
	var wanted := maxi(bot_target() - human_count(), 0)
	var bots := bot_ids()
	while bots.size() > wanted:
		players.erase(bots.pop_back())
		changed = true
	while bots.size() < wanted:
		bots.append(_add_bot())
		changed = true
	if changed:
		_broadcast_roster()
	return changed


func _add_bot() -> int:
	var id := BOT_ID_BASE + _next_bot
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var level := BotBrain.pick_level(bot_difficulty, rng)
	var bot_name := bot_display_name(_next_bot, level)
	_next_bot += 1
	players[id] = {"name": _unique_name(bot_name, id), "ready": true, "bot": true, "level": level,
		"team": smaller_team() if GameModes.has_teams(mode_id) else GameModes.NO_TEAM}
	return id


## Nombre de un bot con su nivel: "Pancho [PRO]".
static func bot_display_name(index: int, level: int) -> String:
	return "%s [%s]" % [BOT_NAMES[index % BOT_NAMES.size()], BotBrain.DIFFICULTY_TAGS[clampi(level, 0, 2)]]


## Nivel de un bot de la lista (BotBrain.Difficulty).
func bot_level(id: int) -> int:
	return int(players.get(id, {}).get("level", 1))


## Saca un bot para dejar sitio (el último que entró). Devuelve false si no hay.
func _drop_one_bot() -> bool:
	var bots := bot_ids()
	if bots.is_empty():
		return false
	players.erase(bots[-1])
	return true


# --- Equipos (D-038) ---------------------------------------------------------

## Equipo de un jugador (GameModes.NO_TEAM si el modo no tiene equipos).
func team_of(id: int) -> int:
	return int(players.get(id, {}).get("team", GameModes.NO_TEAM))


func my_team() -> int:
	return team_of(my_id())


## Si los dos jugadores están en el mismo equipo (sin equipos, nunca).
func same_team(a: int, b: int) -> bool:
	var team := team_of(a)
	return team != GameModes.NO_TEAM and team == team_of(b)


## Ids de los jugadores de un equipo, de menor a mayor.
func team_members(team: int) -> Array[int]:
	var result: Array[int] = []
	for id: int in players:
		if team_of(id) == team:
			result.append(id)
	result.sort()
	return result


## El equipo con menos jugadores (rojo si están iguales): ahí entra el siguiente.
func smaller_team() -> int:
	return GameModes.BLUE if team_members(GameModes.BLUE).size() < team_members(GameModes.RED).size() else GameModes.RED


## Solo el host: si un equipo tiene dos o más jugadores que el otro, pasa al
## otro a los últimos que entraron. Devuelve true si cambió algo.
func balance_teams() -> bool:
	if state != State.HOSTING or not GameModes.has_teams(mode_id):
		return false
	var changed := false
	while true:
		var red := team_members(GameModes.RED)
		var blue := team_members(GameModes.BLUE)
		# Quien no tiene equipo (no debería pasar) entra al más chico.
		var loose := team_members(GameModes.NO_TEAM)
		if not loose.is_empty():
			players[loose[0]]["team"] = smaller_team()
			changed = true
			continue
		if absi(red.size() - blue.size()) < 2:
			break
		var bigger := red if red.size() > blue.size() else blue
		var moved: int = bigger[-1]
		players[moved]["team"] = GameModes.other_team(team_of(moved))
		_relay_chat(0, "%s pasa al equipo %s" % [player_name(moved), GameModes.team_name(team_of(moved))])
		changed = true
	if changed:
		_broadcast_roster()
	return changed


## Etiqueta de los puntos de aparición de este PC ("" sin equipos).
func spawn_team() -> StringName:
	return GameModes.spawn_tag(my_team()) if is_online() else &""


## Avisa que este PC ya cargó el mapa y puede recibir a los demás.
func mark_ready() -> void:
	if state == State.HOSTING:
		players[1]["ready"] = true
		if not refill_bots():
			_broadcast_roster()
	elif state == State.CONNECTED:
		_set_ready.rpc_id(1)


## Ping de un jugador en milisegundos (el host tiene 0).
func ping_of(id: int) -> int:
	return int(players.get(id, {}).get("ping", 0))


## Manda un mensaje al chat. Devuelve false si no se mandó (vacío o sin red).
func send_chat(text: String) -> bool:
	var clean := clean_chat(text)
	if clean.is_empty() or not is_online():
		return false
	if state == State.HOSTING:
		_relay_chat(1, clean)
	else:
		_chat_request.rpc_id(1, clean)
	return true


## Quita espacios de los bordes, saltos de línea y lo que pase del largo máximo.
static func clean_chat(text: String) -> String:
	var clean := text.replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges()
	return clean.left(MAX_CHAT_LENGTH)


## Texto corto para el HUD.
func describe() -> String:
	match state:
		State.HOSTING:
			return "SERVIDOR :%s  %s  %s" % [address.get_slice(":", 1), GameModes.info(mode_id).short, server_map]
		State.CONNECTED:
			return "CONECTADO A %s  %s  %s" % [address, GameModes.info(mode_id).short, server_map]
	return ""


## Separa "host:puerto". Acepta IPv4, nombres de host y [IPv6]:puerto.
## Sin puerto usa DEFAULT_PORT. Devuelve {} si no es válida.
static func parse_address(text: String) -> Dictionary:
	var s := text.strip_edges()
	for prefix in ["enet://", "udp://"]:
		if s.begins_with(prefix):
			s = s.substr(prefix.length())
	if s.is_empty() or " " in s:
		return {}
	var host := s
	var port := DEFAULT_PORT
	if s.begins_with("["):
		var close := s.find("]")
		if close < 0:
			return {}
		host = s.substr(1, close - 1)
		var rest := s.substr(close + 1)
		if rest.begins_with(":"):
			if not rest.substr(1).is_valid_int():
				return {}
			port = rest.substr(1).to_int()
	elif s.count(":") == 1:
		host = s.get_slice(":", 0)
		var port_text := s.get_slice(":", 1)
		if not port_text.is_valid_int():
			return {}
		port = port_text.to_int()
	if host.is_empty() or port < 1 or port > 65535:
		return {}
	return {"host": host, "port": port}


func _on_connected() -> void:
	if state != State.CONNECTING:
		return
	_set_timeout(1)
	# Se sigue "conectando" hasta que el host acepte el nombre y la versión.
	_register.rpc_id(1, Settings.player_name, game_version())


func _on_peer_connected(id: int) -> void:
	if state == State.HOSTING:
		_set_timeout(id)


func _set_timeout(id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null or id not in multiplayer.get_peers():
		return
	var peer := enet.get_peer(id)
	if peer != null:
		peer.set_timeout(32, PEER_TIMEOUT_MS / 2, PEER_TIMEOUT_MS)


func _on_failed(reason: String) -> void:
	if state != State.CONNECTING:
		return
	leave(false)
	join_failed.emit(reason)


func _on_server_lost() -> void:
	if state == State.CONNECTING:
		_on_failed("El servidor cortó la conexión.")
		return
	if disconnect_reason == "":
		disconnect_reason = "Se perdió la conexión con el servidor."
	print("[red] %s" % disconnect_reason)
	leave(true)


func _on_peer_disconnected(id: int) -> void:
	if state == State.HOSTING and players.has(id):
		var gone := player_name(id)
		print("[red] Salió %s" % gone)
		players.erase(id)
		if not refill_bots():
			_broadcast_roster()
		_relay_chat(0, "%s salió del servidor" % gone)


func _broadcast_roster() -> void:
	roster_changed.emit()
	_receive_roster.rpc(players)


## Un cliente le dice al host cómo se llama y qué versión tiene.
@rpc("any_peer", "reliable")
func _register(name_text: String, version := "") -> void:
	if state != State.HOSTING:
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		return
	if version != game_version():
		print("[red] Rechazado %s: versión %s (el servidor tiene %s)" % [name_text, version if version != "" else "?", game_version()])
		_rejected.rpc_id(id, "El servidor tiene la versión %s y tú la %s. Tienen que jugar con la misma." % [
			game_version(), version if version != "" else "anterior a la 0.1.29"])
		get_tree().create_timer(REJECT_GRACE).timeout.connect(_drop_peer.bind(id))
		return
	var full := GameModes.join_problem(mode_id, players.size())
	# Si el servidor está lleno de bots, uno le deja el sitio.
	if full != "" and _drop_one_bot():
		full = GameModes.join_problem(mode_id, players.size())
	if full != "":
		print("[red] Rechazado %s: %s" % [name_text, full])
		_rejected.rpc_id(id, full)
		get_tree().create_timer(REJECT_GRACE).timeout.connect(_drop_peer.bind(id))
		return
	players[id] = {"name": _unique_name(Settings.clean_name(name_text), id), "ready": false,
		"team": smaller_team() if GameModes.has_teams(mode_id) else GameModes.NO_TEAM}
	_accepted.rpc_id(id, mode_id, server_map)
	print("[red] Entró %s" % players[id].name)
	if not refill_bots():
		_broadcast_roster()
	_relay_chat(0, "%s entró al servidor" % players[id].name)


## El host acepta al cliente: ahora sí puede cargar el mapa.
@rpc("authority", "reliable")
func _accepted(mode: StringName = GameModes.DEFAULT, map := "") -> void:
	if state != State.CONNECTING:
		return
	state = State.CONNECTED
	mode_id = mode if GameModes.has(mode) else GameModes.DEFAULT
	server_map = map if MAPS.has(map) else GameModes.default_map(mode_id)
	print("[red] Conectado a %s como %s" % [address, Settings.player_name])
	joined.emit()


## El host no deja entrar al cliente (por ejemplo, otra versión).
@rpc("authority", "reliable")
func _rejected(reason: String) -> void:
	_on_failed(reason)


## El host va a cerrar el servidor.
@rpc("authority", "reliable")
func _host_closing() -> void:
	disconnect_reason = "El host cerró el servidor."


func _drop_peer(id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if state == State.HOSTING and enet != null and not players.has(id) and id in multiplayer.get_peers():
		enet.disconnect_peer(id)


## Un cliente avisa al host que ya cargó el mapa.
@rpc("any_peer", "reliable")
func _set_ready() -> void:
	var id := multiplayer.get_remote_sender_id()
	if state != State.HOSTING or not players.has(id):
		return
	players[id]["ready"] = true
	_broadcast_roster()


## El host reparte la lista completa.
@rpc("authority", "reliable")
func _receive_roster(data: Dictionary) -> void:
	players = data
	roster_changed.emit()


## Si el nombre ya está en uso le agrega un número: "Connie (2)".
func _unique_name(wanted: String, id: int) -> String:
	var taken := []
	for other: int in players:
		if other != id:
			taken.append(players[other].name)
	var result := wanted
	var n := 2
	while result in taken:
		result = "%s (%d)" % [wanted, n]
		n += 1
	return result


## El host mide el ping de cada cliente con ENet y lo reparte.
func _share_pings() -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return
	var pings := {}
	var connected := multiplayer.get_peers()
	for id: int in players:
		if id == 1 or id not in connected:
			continue
		var peer := enet.get_peer(id)
		if peer != null:
			pings[id] = int(peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	_apply_pings(pings)
	_receive_pings.rpc(pings)


@rpc("authority", "unreliable")
func _receive_pings(pings: Dictionary) -> void:
	_apply_pings(pings)


func _apply_pings(pings: Dictionary) -> void:
	for id: int in pings:
		if players.has(id):
			players[id]["ping"] = pings[id]


## Un cliente pide mandar un mensaje; el host lo limpia y lo reparte.
@rpc("any_peer", "reliable")
func _chat_request(text: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if state != State.HOSTING or not players.has(id):
		return
	var clean := clean_chat(text)
	if not clean.is_empty():
		_relay_chat(id, clean)


## Aviso del servidor en el chat de todos (solo el host).
func announce(text: String) -> void:
	if state == State.HOSTING:
		_relay_chat(0, text)


func _relay_chat(sender_id: int, text: String) -> void:
	var sender_name := player_name(sender_id) if sender_id != 0 else ""
	chat_received.emit(sender_id, sender_name, text)
	_receive_chat.rpc(sender_id, sender_name, text)


@rpc("authority", "reliable")
func _receive_chat(sender_id: int, sender_name: String, text: String) -> void:
	chat_received.emit(sender_id, sender_name, text)
