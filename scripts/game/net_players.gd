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
## - Bots (D-043): viven solo en el host, que los maneja como jugadores
##   normales y manda su estado a los clientes; cada cliente los ve como un
##   RemotePlayer más. El host decide sus disparos igual que los de todos.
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
	var hosting := Network.state == Network.State.HOSTING
	for id: int in Network.players:
		var info: Dictionary = Network.players[id]
		if id == me or not info.get("ready", false):
			continue
		# En el host los bots son jugadores de verdad (los crea BotManager).
		if hosting and Network.is_bot(id):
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
		if not Network.players.has(id) or (hosting and Network.is_bot(id)):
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
	var peers := Network.peers_in_game()
	for id in peers:
		_receive_state.rpc_id(id, player.global_position, CheatBridge.sent_yaw(player, player.get_yaw()), CheatBridge.sent_pitch(player, player.get_pitch()), player.velocity, flags)
	if Network.state == Network.State.HOSTING:
		for bot in bots():
			var bot_flags: int = REMOTE_SCRIPT.flags_for(bot.is_crouching, bot.is_on_floor(), bot.is_dead)
			for id in peers:
				_receive_bot_state.rpc_id(id, bot.net_id, bot.global_position, bot.get_yaw(), bot.get_pitch(), bot.velocity, bot_flags)


@rpc("any_peer", "unreliable_ordered")
func _receive_state(pos: Vector3, yaw: float, pitch: float, vel: Vector3, flags: int) -> void:
	var remote: Node = _remotes.get(multiplayer.get_remote_sender_id())
	if remote != null:
		remote.push_state(pos, yaw, pitch, vel, flags)


## El host manda el estado de uno de sus bots.
@rpc("authority", "unreliable_ordered")
func _receive_bot_state(bot_id: int, pos: Vector3, yaw: float, pitch: float, vel: Vector3, flags: int) -> void:
	var remote: Node = _remotes.get(bot_id)
	if remote != null and Network.is_bot(bot_id):
		remote.push_state(pos, yaw, pitch, vel, flags)


func _local_player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


## Los bots del host (Player con cerebro).
func bots() -> Array[Player]:
	var result: Array[Player] = []
	for node in get_tree().get_nodes_in_group(&"bot"):
		if node is Player and (node as Player).net_id != 0:
			result.append(node)
	return result


func _bot(id: int) -> Player:
	for bot in bots():
		if bot.net_id == id:
			return bot
	return null


## El nodo de un jugador por su id de red en este PC: el jugador local, un bot
## del host o un RemotePlayer.
func node_for(id: int) -> Node:
	if id == 0:
		return null
	if id == Network.my_id():
		return _local_player()
	var bot := _bot(id)
	return bot if bot != null else get_remote(id)


func id_of(node: Node) -> int:
	return Network.id_of(node)


# --- Combate -----------------------------------------------------------------

## Lo llama el arma del jugador local al disparar: manda las direcciones de
## cada perdigón (o de cada rayo del cuchillo) al host para que decida.
func send_shot(weapon_id: StringName, origin: Vector3, dirs: PackedVector3Array, alt: bool, melee: bool, shooter := 0) -> void:
	if not Network.is_online():
		return
	_share_shot_sound(weapon_id, shooter)
	if Network.state == Network.State.HOSTING:
		_process_shot(shooter if Network.is_bot(shooter) else 1, weapon_id, origin, dirs, alt, melee)
	else:
		_shot.rpc_id(1, weapon_id, origin, dirs, alt, melee)


## Los demás oyen el disparo donde está el tirador (D-046). Va aparte del
## disparo que decide el host, a todos y sin garantía de llegada: es solo sonido.
func _share_shot_sound(weapon_id: StringName, shooter: int) -> void:
	var bot_id := shooter if Network.is_bot(shooter) and Network.state == Network.State.HOSTING else 0
	for id in Network.peers_in_game():
		_shot_sound.rpc_id(id, weapon_id, bot_id)


@rpc("any_peer", "unreliable")
func _shot_sound(weapon_id: StringName, bot_id := 0) -> void:
	var sender := multiplayer.get_remote_sender_id()
	var id := bot_id if bot_id != 0 and sender == 1 else sender
	var remote: Node3D = get_remote(id)
	var weapon := _weapon(weapon_id)
	if remote == null or weapon == null:
		return
	Sfx.play_at(remote, weapon.fire_sound, remote.global_position + Vector3.UP * 1.2, weapon.fire_volume_db)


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
	var rewind := 0.0 if shooter == 1 or Network.is_bot(shooter) else minf(Network.ping_of(shooter) / 2000.0, REWIND_MAX)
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
		elif Network.is_bot(id):
			_apply_bot_hit(id, shooter, weapon_id, hit.amount, hit.zone, hit.dir)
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
	var dealt := _damage(player, attacker_id, weapon_id, amount, zone, dir)
	if dealt <= 0.0 or attacker_id == Network.my_id():
		return
	_confirm(attacker_id, Network.my_id(), weapon_id, dealt, zone, player.health.is_dead())


## Solo en el host: un disparo le dio a uno de sus bots.
func _apply_bot_hit(bot_id: int, attacker_id: int, weapon_id: StringName, amount: float, zone: StringName, dir: Vector3) -> void:
	var bot := _bot(bot_id)
	if bot == null or bot.is_dead:
		return
	var dealt := _damage(bot, attacker_id, weapon_id, amount, zone, dir)
	if dealt > 0.0 and attacker_id != bot_id:
		_confirm(attacker_id, bot_id, weapon_id, dealt, zone, bot.health.is_dead())


## Aplica el daño a un jugador de este PC (el local o un bot). Devuelve el daño hecho.
func _damage(victim: Player, attacker_id: int, weapon_id: StringName, amount: float, zone: StringName, dir: Vector3) -> float:
	var weapon := _weapon(weapon_id)
	var info := DamageInfo.make(amount, weapon_id, node_for(attacker_id))
	info.cause_name = weapon.display_name if weapon != null else str(weapon_id)
	info.zone = zone
	info.direction = dir
	info.position = victim.global_position
	return victim.health.take_damage(info)


## Le avisa al tirador que le dio a la víctima: a su PC, o al host si el
## tirador es un bot (y directo si el tirador está en este PC).
func _confirm(attacker_id: int, victim_id: int, weapon_id: StringName, dealt: float, zone: StringName, killed: bool) -> void:
	var hosting := Network.state == Network.State.HOSTING
	if attacker_id == Network.my_id() or (hosting and Network.is_bot(attacker_id)):
		_confirm_here(attacker_id, victim_id, weapon_id, dealt, zone, killed)
	elif Network.is_bot(attacker_id):
		_hit_confirmed.rpc_id(1, victim_id, weapon_id, dealt, zone, killed, attacker_id)
	elif Network.players.has(attacker_id):
		_hit_confirmed.rpc_id(attacker_id, victim_id, weapon_id, dealt, zone, killed)


## La víctima le confirma al tirador que le dio (para el marcador y las bajas).
## `bot_id` es el tirador cuando es un bot del host.
@rpc("any_peer", "reliable")
func _hit_confirmed(victim_id: int, weapon_id: StringName, dealt: float, zone: StringName, killed: bool, bot_id := 0) -> void:
	var shooter := Network.my_id()
	if bot_id != 0:
		if Network.state != Network.State.HOSTING or not Network.is_bot(bot_id):
			return
		shooter = bot_id
	_confirm_here(shooter, victim_id, weapon_id, dealt, zone, killed)


func _confirm_here(shooter_id: int, victim_id: int, weapon_id: StringName, dealt: float, zone: StringName, killed: bool) -> void:
	var shooter := node_for(shooter_id) as Player
	var victim := node_for(victim_id)
	if shooter == null or victim == null or shooter.weapons == null:
		return
	var proxy: Health = victim.get_node("Health")
	var weapon := _weapon(weapon_id)
	var info := DamageInfo.make(dealt, weapon_id, shooter)
	info.cause_name = weapon.display_name if weapon != null else str(weapon_id)
	info.zone = zone
	# La vida de un RemotePlayer es un espejo; la de un jugador de aquí ya bajó.
	if victim.is_in_group(&"remote_player"):
		if killed:
			proxy.health = 0.0
		else:
			proxy.health = maxf(proxy.health - dealt, 1.0)
	shooter.weapons.hit.emit(proxy, dealt, info)
	if killed:
		shooter.weapons.killed.emit(proxy, info)


## Cuando el jugador local muere (por un disparo, una caída o el vacío) avisa a
## los demás para su registro de bajas.
func _watch_local_death() -> void:
	var player := _local_player()
	if player != null and player.health != _connected_health:
		_connected_health = player.health
		_connected_health.died.connect(_on_local_died.bind(Network.my_id()))
	# En el host, también la muerte de cada bot.
	if Network.state == Network.State.HOSTING:
		for bot in bots():
			if not bot.has_meta(&"net_death_watched"):
				bot.set_meta(&"net_death_watched", true)
				bot.health.died.connect(_on_local_died.bind(bot.net_id))


func _on_local_died(info: DamageInfo, victim_id: int) -> void:
	if not Network.is_online():
		return
	var attacker_id := 0
	if info != null and info.attacker != null:
		attacker_id = id_of(info.attacker)
	var cause := info.cause if info != null else &""
	var cause_name := info.cause_name if info != null else ""
	var zone := info.zone if info != null else &"body"
	for id in Network.peers_in_game():
		_report_death.rpc_id(id, victim_id, attacker_id, cause, cause_name, zone)


@rpc("any_peer", "reliable")
func _report_death(victim_id: int, attacker_id: int, cause: StringName, cause_name: String, zone: StringName) -> void:
	# Solo el host habla por sus bots.
	if Network.is_bot(victim_id) and multiplayer.get_remote_sender_id() != 1:
		return
	var victim: Node = node_for(victim_id)
	if victim == null or victim == _local_player():
		return
	var attacker: Node = node_for(attacker_id)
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
	for bot in bots():
		_push_history(bot.net_id, now, bot.global_position, bot.is_crouching, bot.is_dead)
	for id: int in _remotes:
		var remote: Node3D = _remotes[id]
		_push_history(id, now, remote.global_position, remote.is_crouching, remote.is_dead)
	for id: int in _history.keys():
		if id != 1 and not _remotes.has(id) and _bot(id) == null:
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
	for bot in bots():
		exclude.append(bot.get_rid())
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
