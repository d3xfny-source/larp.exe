extends Node
## Jugadores en red dentro del mapa (D-029). Va en el mapa con el nombre
## "NetPlayers" para que tenga la misma ruta en todos los PC.
##
## - Crea un RemotePlayer por cada jugador que ya cargó el mapa y lo quita
##   cuando se va.
## - Manda el estado del jugador local a los demás unas 20 veces por segundo.
## - Combate (D-031): quien dispara manda el disparo al host; el host rebobina a
##   los jugadores al momento en que el tirador los vio, decide a quién le dio
##   y se lo dice a la víctima, que se aplica el daño y avisa si murió.
## - Equipos (D-038): pinta la polera de cada jugador con su equipo y, si el
##   modo no tiene fuego amigo, el host no deja que se dañen los del mismo equipo.
## Sin red no hace nada.

const REMOTE_PLAYER := preload("res://scenes/player/remote_player.tscn")
const REMOTE_SCRIPT := preload("res://scenes/player/remote_player.gd")
## Estados por segundo que se mandan.
const SEND_RATE := 20.0
const GROUP := &"net_players"
## Máximo que el host rebobina a los jugadores para validar un disparo (s).
const REWIND_MAX := 0.2
## Segundos de historial de posiciones que guarda el host.
const HISTORY_TIME := 0.5
## Medidas del cilindro de cada jugador para los disparos.
const RADIUS := 0.34
const STAND_HEIGHT := 1.37
const CROUCH_HEIGHT := 0.69
## Zonas por altura relativa: cabeza arriba de HEAD_FROM, piernas abajo de LEGS_UNDER.
const HEAD_FROM := 0.8
const LEGS_UNDER := 0.45
## Distancia máxima entre el origen del disparo y el tirador (anti-trampas básico).
const MAX_ORIGIN_OFFSET := 3.0
const WEAPONS_DIR := "res://data/weapons/%s.tres"

var _remotes := {}
var _send_timer := 0.0
## Solo en el host: id -> [[hora, posición de los pies, agachado, muerto], ...].
var _history := {}
var _weapons := {}
var _connected_health: Health


func _enter_tree() -> void:
	add_to_group(GROUP)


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
	var mode := get_tree().get_first_node_in_group(&"game_mode")
	if mode != null:
		mode.request_state()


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
		_remotes[id].set_team(Network.team_of(id))
	for id: int in _remotes.keys():
		if not Network.players.has(id):
			_remotes[id].queue_free()
			_remotes.erase(id)
	var player := _local_player()
	if player != null and player.avatar != null:
		player.avatar.set_team(Network.my_team())
	# Quien salió deja de tener historial de posiciones.
	for id: int in _history.keys():
		if not Network.players.has(id):
			_history.erase(id)


func _physics_process(delta: float) -> void:
	if not Network.is_online():
		return
	_watch_local_death()
	if Network.state == Network.State.HOSTING:
		_record_history()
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


# --- Combate -----------------------------------------------------------------

## Lo llama el arma del jugador local al disparar: manda las direcciones de
## cada perdigón (o de cada rayo del cuchillo) al host para que decida.
func send_shot(weapon_id: StringName, origin: Vector3, dirs: PackedVector3Array, alt: bool, melee: bool) -> void:
	if not Network.is_online():
		return
	if Network.state == Network.State.HOSTING:
		_process_shot(1, weapon_id, origin, dirs, alt, melee)
	else:
		_shot.rpc_id(1, weapon_id, origin, dirs, alt, melee)


@rpc("any_peer", "reliable")
func _shot(weapon_id: StringName, origin: Vector3, dirs: PackedVector3Array, alt: bool, melee: bool) -> void:
	if Network.state != Network.State.HOSTING:
		return
	_process_shot(multiplayer.get_remote_sender_id(), weapon_id, origin, dirs, alt, melee)


## Solo en el host: rebobina, busca a quién le dio cada rayo y reparte el daño.
func _process_shot(shooter: int, weapon_id: StringName, origin: Vector3, dirs: PackedVector3Array, alt: bool, melee: bool) -> void:
	var weapon := _weapon(weapon_id)
	if weapon == null or dirs.size() > 32:
		return
	var rewind := 0.0 if shooter == 1 else minf(Network.ping_of(shooter) / 2000.0, REWIND_MAX)
	var at := _now() - rewind
	var shooter_state := state_at(shooter, at)
	if shooter_state.is_empty() or shooter_state.dead:
		return
	if (shooter_state.pos as Vector3).distance_to(origin) > MAX_ORIGIN_OFFSET:
		return
	var friendly_fire: bool = GameModes.info(Network.mode_id).friendly_fire
	var targets := {}
	for id: int in _history:
		if id == shooter:
			continue
		# Sin fuego amigo, las balas atraviesan a los compañeros.
		if not friendly_fire and Network.same_team(shooter, id):
			continue
		var state := state_at(id, at)
		if not state.is_empty() and not state.dead:
			targets[id] = state
	var reach := weapon.melee_range if melee else weapon.max_range
	var base := weapon.alt_damage if alt else weapon.damage
	var totals := {}
	for dir: Vector3 in dirs:
		dir = dir.normalized()
		var wall := _world_distance(origin, dir, reach)
		var best_id := 0
		var best_t := wall
		var best_zone := &"body"
		for id: int in targets:
			var height := CROUCH_HEIGHT if targets[id].crouch else STAND_HEIGHT
			var t := ray_cylinder(origin, dir, targets[id].pos, RADIUS, height)
			if t >= 0.0 and t < best_t:
				best_t = t
				best_id = id
				best_zone = zone_for((origin + dir * t).y - (targets[id].pos as Vector3).y, height)
		if best_id == 0:
			continue
		var falloff := 1.0 if melee else pow(weapon.falloff_per_10m, best_t / 10.0)
		var amount := base * weapon.get_zone_multiplier(best_zone) * falloff
		if not totals.has(best_id):
			totals[best_id] = {"amount": 0.0, "zone": best_zone, "dir": dir}
		totals[best_id].amount += amount
		if best_zone == &"head":
			totals[best_id].zone = &"head"
		if melee:
			break
	for id: int in totals:
		var hit: Dictionary = totals[id]
		if id == 1:
			_apply_hit(shooter, weapon_id, hit.amount, hit.zone, hit.dir)
		else:
			_take_hit.rpc_id(id, shooter, weapon_id, hit.amount, hit.zone, hit.dir)


## El host le dice a esta víctima cuánto daño recibió y de quién.
@rpc("authority", "reliable")
func _take_hit(attacker_id: int, weapon_id: StringName, amount: float, zone: StringName, dir: Vector3) -> void:
	_apply_hit(attacker_id, weapon_id, amount, zone, dir)


func _apply_hit(attacker_id: int, weapon_id: StringName, amount: float, zone: StringName, dir: Vector3) -> void:
	var player := _local_player()
	if player == null or player.is_dead:
		return
	var weapon := _weapon(weapon_id)
	var info := DamageInfo.make(amount, weapon_id, get_remote(attacker_id))
	info.cause_name = weapon.display_name if weapon != null else str(weapon_id)
	info.zone = zone
	info.direction = dir
	info.position = player.global_position
	var dealt := player.health.take_damage(info)
	if dealt <= 0.0:
		return
	var killed := player.health.is_dead()
	if attacker_id == Network.my_id():
		return
	_hit_confirmed.rpc_id(attacker_id, Network.my_id(), weapon_id, dealt, zone, killed)


## La víctima le confirma al tirador que le dio (para el marcador y las bajas).
@rpc("any_peer", "reliable")
func _hit_confirmed(victim_id: int, weapon_id: StringName, dealt: float, zone: StringName, killed: bool) -> void:
	var player := _local_player()
	var remote: Node = get_remote(victim_id)
	if player == null or remote == null or player.weapons == null:
		return
	var proxy: Health = remote.get_node("Health")
	var weapon := _weapon(weapon_id)
	var info := DamageInfo.make(dealt, weapon_id, player)
	info.cause_name = weapon.display_name if weapon != null else str(weapon_id)
	info.zone = zone
	if killed:
		proxy.health = 0.0
	else:
		proxy.health = maxf(proxy.health - dealt, 1.0)
	player.weapons.hit.emit(proxy, dealt, info)
	if killed:
		player.weapons.killed.emit(proxy, info)


## Cuando el jugador local muere (por un disparo, una caída o el vacío) avisa a
## los demás para su registro de bajas.
func _watch_local_death() -> void:
	var player := _local_player()
	if player == null or player.health == _connected_health:
		return
	_connected_health = player.health
	_connected_health.died.connect(_on_local_died)


func _on_local_died(info: DamageInfo) -> void:
	if not Network.is_online():
		return
	var attacker_id := 0
	if info != null and info.attacker != null and info.attacker.get("peer_id") != null:
		attacker_id = info.attacker.peer_id
	var cause := info.cause if info != null else &""
	var cause_name := info.cause_name if info != null else ""
	var zone := info.zone if info != null else &"body"
	for id in Network.peers_in_game():
		_report_death.rpc_id(id, Network.my_id(), attacker_id, cause, cause_name, zone)


@rpc("any_peer", "reliable")
func _report_death(victim_id: int, attacker_id: int, cause: StringName, cause_name: String, zone: StringName) -> void:
	var victim: Node = get_remote(victim_id)
	if victim == null:
		return
	var attacker: Node = null
	if attacker_id == Network.my_id():
		attacker = _local_player()
	elif attacker_id != 0:
		attacker = get_remote(attacker_id)
	var info := DamageInfo.make(0.0, cause, attacker)
	info.cause_name = cause_name
	info.zone = zone
	get_tree().call_group(&"kill_feed", &"report_death", victim, info)


## Solo en el host: guarda dónde estaba cada jugador en cada cuadro de física.
func _record_history() -> void:
	var now := _now()
	var player := _local_player()
	if player != null:
		_push_history(1, now, player.global_position, player.is_crouching, player.is_dead)
	for id: int in _remotes:
		var remote: Node3D = _remotes[id]
		_push_history(id, now, remote.global_position, remote.is_crouching, remote.is_dead)
	for id: int in _history.keys():
		if id != 1 and not _remotes.has(id):
			_history.erase(id)


func _push_history(id: int, now: float, pos: Vector3, crouch: bool, dead: bool) -> void:
	if not _history.has(id):
		_history[id] = []
	var list: Array = _history[id]
	list.append([now, pos, crouch, dead])
	while list.size() > 2 and (list[0][0] as float) < now - HISTORY_TIME:
		list.pop_front()


## Dónde estaba un jugador en ese momento según el host: {pos, crouch, dead}.
func state_at(id: int, at: float) -> Dictionary:
	var list: Array = _history.get(id, [])
	if list.is_empty():
		return {}
	var pick: Array = list[0]
	for entry: Array in list:
		if (entry[0] as float) <= at:
			pick = entry
		else:
			break
	return {"pos": pick[1], "crouch": pick[2], "dead": pick[3]}


func _world_distance(origin: Vector3, dir: Vector3, reach: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * reach)
	var exclude: Array[RID] = []
	var player := _local_player()
	if player != null:
		exclude.append(player.get_rid())
	for id: int in _remotes:
		exclude.append((_remotes[id] as CollisionObject3D).get_rid())
	query.exclude = exclude
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(query)
	return reach if hit.is_empty() else origin.distance_to(hit.position)


func _weapon(weapon_id: StringName) -> WeaponData:
	if not _weapons.has(weapon_id):
		var path := WEAPONS_DIR % weapon_id
		_weapons[weapon_id] = load(path) if ResourceLoader.exists(path) else null
	return _weapons[weapon_id]


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Distancia a lo largo del rayo hasta un cilindro vertical (pies en `feet`), o -1.
static func ray_cylinder(origin: Vector3, dir: Vector3, feet: Vector3, radius: float, height: float) -> float:
	var best := -1.0
	var ox := origin.x - feet.x
	var oz := origin.z - feet.z
	var a := dir.x * dir.x + dir.z * dir.z
	if a > 0.000001:
		var b := 2.0 * (ox * dir.x + oz * dir.z)
		var c := ox * ox + oz * oz - radius * radius
		var disc := b * b - 4.0 * a * c
		if disc >= 0.0:
			var root := sqrt(disc)
			for t: float in [(-b - root) / (2.0 * a), (-b + root) / (2.0 * a)]:
				var y := origin.y + dir.y * t - feet.y
				if t >= 0.0 and y >= 0.0 and y <= height and (best < 0.0 or t < best):
					best = t
	if absf(dir.y) > 0.000001:
		for cap_y: float in [feet.y, feet.y + height]:
			var t := (cap_y - origin.y) / dir.y
			var px := ox + dir.x * t
			var pz := oz + dir.z * t
			if t >= 0.0 and px * px + pz * pz <= radius * radius and (best < 0.0 or t < best):
				best = t
	return best


## Zona del cuerpo según la altura del impacto sobre los pies.
static func zone_for(height_above_feet: float, body_height: float) -> StringName:
	var ratio := height_above_feet / maxf(body_height, 0.01)
	if ratio >= HEAD_FROM:
		return &"head"
	if ratio < LEGS_UNDER:
		return &"legs"
	return &"body"
