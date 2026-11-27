extends Node
## Conexión en red: crear servidor (host) o unirse a uno, con ENet.
## El host es la PC de un jugador (D-001). El host lleva la lista de
## jugadores (nombre y si ya cargó el mapa) y la reparte a todos (D-029).

signal hosted
signal joined
signal join_failed(reason: String)
signal left
## La lista de jugadores cambió (alguien entró, salió o terminó de cargar).
signal roster_changed

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 8
## Segundos de espera al unirse antes de darse por vencido.
const JOIN_TIMEOUT := 8.0
const MAP := "res://scenes/maps/test_map.tscn"
const MENU := "res://scenes/ui/main_menu.tscn"

enum State { OFFLINE, HOSTING, CONNECTING, CONNECTED }

var state: State = State.OFFLINE
## Dirección a la que se está conectando o conectado (host:puerto).
var address := ""
var _timeout := 0.0
## Jugadores conectados: id de red -> {"name": String, "ready": bool}.
## "ready" es true cuando ese jugador ya está en el mapa.
var players := {}


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed.bind("No se pudo conectar con el servidor."))
	multiplayer.server_disconnected.connect(_on_server_lost)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func _notification(what: int) -> void:
	# Cerrar la ventana estando en un servidor también es salir de él.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_online():
		leave(false)


func _process(delta: float) -> void:
	if state == State.CONNECTING:
		_timeout -= delta
		if _timeout <= 0.0:
			_on_failed("Se agotó el tiempo de espera (%d s). Revisa la dirección y que el servidor esté abierto." % JOIN_TIMEOUT)


## Abre un servidor en este PC. Devuelve un texto con el error, o "" si salió bien.
func host(port: int = DEFAULT_PORT) -> String:
	leave(false)
	if port < 1 or port > 65535:
		return "El puerto tiene que estar entre 1 y 65535."
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		return "No se pudo abrir el puerto %d (%s). ¿Hay otro servidor abierto?" % [port, error_string(err)]
	multiplayer.multiplayer_peer = peer
	state = State.HOSTING
	address = "0.0.0.0:%d" % port
	players = {1: {"name": Settings.player_name, "ready": false}}
	roster_changed.emit()
	print("[red] Servidor abierto en el puerto %d como %s" % [port, Settings.player_name])
	hosted.emit()
	return ""


## Se une a "host:puerto" (IP, nombre de host o dirección de playit.gg).
## Devuelve un texto con el error, o "" si empezó a conectar.
func join(text: String) -> String:
	leave(false)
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


## Corta la conexión. Con to_menu vuelve al menú principal.
func leave(to_menu := true) -> void:
	var was_online := state != State.OFFLINE
	if multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	state = State.OFFLINE
	address = ""
	if not players.is_empty():
		players = {}
		roster_changed.emit()
	if was_online:
		left.emit()
	if to_menu:
		get_tree().change_scene_to_file(MENU)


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
		if id != me and players[id].get("ready", false):
			result.append(id)
	return result


## Avisa que este PC ya cargó el mapa y puede recibir a los demás.
func mark_ready() -> void:
	if state == State.HOSTING:
		players[1]["ready"] = true
		_broadcast_roster()
	elif state == State.CONNECTED:
		_set_ready.rpc_id(1)


## Texto corto para el HUD.
func describe() -> String:
	match state:
		State.HOSTING:
			return "SERVIDOR :%s" % address.get_slice(":", 1)
		State.CONNECTED:
			return "CONECTADO A %s" % address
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
	state = State.CONNECTED
	print("[red] Conectado a %s como %s" % [address, Settings.player_name])
	_register.rpc_id(1, Settings.player_name)
	joined.emit()


func _on_failed(reason: String) -> void:
	if state != State.CONNECTING:
		return
	leave(false)
	join_failed.emit(reason)


func _on_server_lost() -> void:
	print("[red] Se perdió la conexión con el servidor")
	leave(true)


func _on_peer_disconnected(id: int) -> void:
	if state == State.HOSTING and players.has(id):
		print("[red] Salió %s" % player_name(id))
		players.erase(id)
		_broadcast_roster()


func _broadcast_roster() -> void:
	roster_changed.emit()
	_receive_roster.rpc(players)


## Un cliente le dice al host cómo se llama.
@rpc("any_peer", "reliable")
func _register(name_text: String) -> void:
	if state != State.HOSTING:
		return
	var id := multiplayer.get_remote_sender_id()
	players[id] = {"name": _unique_name(Settings.clean_name(name_text), id), "ready": false}
	print("[red] Entró %s" % players[id].name)
	_broadcast_roster()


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
