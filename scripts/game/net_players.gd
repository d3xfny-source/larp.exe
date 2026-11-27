extends Node
## Jugadores en red dentro del mapa (D-029). Va en el mapa con el nombre
## "NetPlayers" para que tenga la misma ruta en todos los PC.
##
## - Crea un RemotePlayer por cada jugador que ya cargó el mapa y lo quita
##   cuando se va.
## - Manda el estado del jugador local a los demás unas 20 veces por segundo.
## Sin red no hace nada.

const REMOTE_PLAYER := preload("res://scenes/player/remote_player.tscn")
const REMOTE_SCRIPT := preload("res://scenes/player/remote_player.gd")
## Estados por segundo que se mandan.
const SEND_RATE := 20.0

var _remotes := {}
var _send_timer := 0.0


func _ready() -> void:
	Network.roster_changed.connect(_sync_roster)
	if Network.is_online():
		_start_online.call_deferred()


func _start_online() -> void:
	# Cada uno aparece en el punto libre más alejado de los demás.
	var player := _local_player()
	if player != null:
		player.respawn()
	Network.mark_ready()
	_sync_roster()


## El jugador remoto con ese id de red, o null.
func get_remote(id: int) -> Node:
	return _remotes.get(id)


func remote_count() -> int:
	return _remotes.size()


func _sync_roster() -> void:
	var me := Network.my_id()
	for id: int in Network.players:
		var info: Dictionary = Network.players[id]
		if id == me or not info.get("ready", false):
			continue
		if not _remotes.has(id):
			var remote := REMOTE_PLAYER.instantiate()
			remote.setup(id, info.get("name", "Jugador"))
			get_parent().add_child(remote)
			_remotes[id] = remote
		elif _remotes[id].player_name != info.get("name", ""):
			_remotes[id].setup(id, info.get("name", "Jugador"))
	for id: int in _remotes.keys():
		if not Network.players.has(id):
			_remotes[id].queue_free()
			_remotes.erase(id)


func _physics_process(delta: float) -> void:
	if not Network.is_online():
		return
	_send_timer -= delta
	if _send_timer > 0.0:
		return
	_send_timer += 1.0 / SEND_RATE
	if _send_timer < 0.0:
		_send_timer = 0.0
	var player := _local_player()
	if player == null:
		return
	var flags: int = REMOTE_SCRIPT.flags_for(player.is_crouching, player.is_on_floor() and not player.noclip, player.is_dead)
	for id in Network.peers_in_game():
		_receive_state.rpc_id(id, player.global_position, player.get_yaw(), player.get_pitch(), player.velocity, flags)


@rpc("any_peer", "unreliable_ordered")
func _receive_state(pos: Vector3, yaw: float, pitch: float, vel: Vector3, flags: int) -> void:
	var remote: Node = _remotes.get(multiplayer.get_remote_sender_id())
	if remote != null:
		remote.push_state(pos, yaw, pitch, vel, flags)


func _local_player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player
