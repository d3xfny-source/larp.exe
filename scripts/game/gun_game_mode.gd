class_name GunGameMode
extends Node
## Reglas y partida de Dexgar's Classic Gun Game: cada baja sube un nivel de
## arma y la baja con el arma cuerpo a cuerpo baja un nivel a la víctima.
## Gana quien consigue una baja con la última arma de la lista (o quien vaya
## más alto al acabarse el tiempo).
##
## Partida: cuenta atrás → juego → pantalla de fin → reinicio automático.
## Sin red se juega contra los blancos de práctica. En red (D-032) el host
## manda la partida: F3 la empieza o la termina, reparte la semilla del orden
## de armas y la fase, decide el ganador y reinicia. Cada jugador lleva su
## propio nivel (sube con las bajas que le confirma el host) y lo reparte a
## todos para la lista (Tab) y la pantalla de fin.
##
## Red vs Blue (D-038): en un modo con equipos no se sube de nivel. Cada equipo
## recibe un set de armas sorteado con la semilla de la ronda (un arma
## principal y una pistola, más el cuchillo) y el host cuenta las bajas de cada
## equipo. Gana el primero que llega a la meta o, al acabarse el tiempo, el que
## tiene más (si empatan, nadie).
##
## Rondas (D-040): en un modo con varias rondas (1v1, al mejor de 3) cada
## ronda es un Gun Game entero. El host cuenta las rondas que gana cada uno;
## entre ronda y ronda se ve la ventana de fin un momento más corto, y la
## partida termina cuando alguien gana la mayoría.
##
## Bots (D-043): un bot es un Player más (grupo "bot") y juega con las mismas
## reglas. En red solo existen en el host, que reparte su progreso con su id.

signal started
signal stopped
signal phase_changed(phase: Phase)
signal level_changed(player: Player, level: int)
signal player_won(player: Player)
## El host intentó empezar pero el modo no lo permite (faltan jugadores…).
signal start_blocked(reason: String)
## Se sorteó un orden de armas nuevo (al empezar y en cada reinicio).
signal round_changed
## Cambiaron las bajas de algún equipo (Red vs Blue).
signal team_score_changed

enum Phase { IDLE, COUNTDOWN, PLAYING, ENDED }

const GROUP := &"game_mode"

## Lista de armas de la partida (la plantilla). Cada ronda sortea su orden
## a partir de ella en round_ladder.
@export var ladder: GunGameLadder
## Empieza solo al cargar el mapa.
@export var autostart := false
## Segundos de cuenta atrás antes de poder disparar.
@export var countdown_time := 3.0
## Duración máxima de la partida en segundos (0 = sin límite).
@export var time_limit := 600.0
## Segundos que se ve la pantalla de fin antes de reiniciar.
@export var end_screen_time := 8.0
## Segundos que se ve el resultado de una ronda antes de la siguiente.
@export var round_end_time := 4.0

## Solo cuentan las bajas a otros jugadores (pantalla dividida, D-033).
var players_only := false
var active := false
var phase: Phase = Phase.IDLE
## Segundos que quedan de la fase actual (cuenta atrás o pantalla de fin).
var phase_time_left := 0.0
## Segundos jugados desde que terminó la cuenta atrás.
var match_time := 0.0
var winner: Player
## Ganador en red: id de red y nombre (winner solo es el Player si gana este PC).
var winner_id := 0
var winner_name := ""
## Progreso de los demás jugadores en red: id -> {"level", "total_kills", "deaths"}.
var remote_stats := {}
## Lista de la ronda actual, con el orden ya sorteado. El HUD la lee de aquí.
var round_ladder: GunGameLadder
## Semilla del sorteo de la ronda (en red la mandará el host a los clientes).
var round_seed := 0
## Player -> {"level", "kills" (del nivel), "total_kills", "deaths", "free_loadout"}
var _state := {}
## Si la partida es por equipos (se decide al empezar, según el modo del servidor).
var teams := false
## Set de armas de cada equipo en esta ronda: GameModes.RED/BLUE -> [principal, pistola].
var team_sets := {}
## Bajas de cada equipo (las cuenta el host y las reparte).
var team_kills := {GameModes.RED: 0, GameModes.BLUE: 0}
## Bajas que necesita un equipo para ganar.
var team_goal := 0
## Equipo ganador (GameModes.NO_TEAM si nadie o si fue empate).
var winner_team := GameModes.NO_TEAM
## Rondas de la partida (1 salvo en los modos al mejor de N, y solo en red).
var rounds := 1
## Ronda que se juega ahora (empieza en 1).
var round_number := 1
## Rondas ganadas: id de red -> rondas.
var round_wins := {}
## Si la última pantalla de fin cierra la partida (y no solo una ronda).
var match_over := false


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	Network.roster_changed.connect(_forget_gone_players)
	if get_node_or_null(^"Bots") == null:
		var bots := BotManager.new()
		bots.name = "Bots"
		add_child(bots)
	if autostart:
		start.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_gun_game"):
		# En red solo el host empieza o termina la partida.
		if Network.state == Network.State.CONNECTED:
			return
		if active:
			stop()
		else:
			start()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	match phase:
		Phase.COUNTDOWN:
			phase_time_left -= delta
			if phase_time_left <= 0.0:
				_set_phase(Phase.PLAYING)
		Phase.PLAYING:
			match_time += delta
			if time_limit > 0.0 and match_time >= time_limit and not _is_client():
				_end_by_time()
		Phase.ENDED:
			phase_time_left -= delta
			if phase_time_left <= 0.0 and not _is_client():
				restart()


# --- Partida -----------------------------------------------------------------

## Por qué el host no puede empezar ahora según las reglas del modo ("" si
## puede). Sin red no hay requisitos.
func start_problem() -> String:
	if Network.state != Network.State.HOSTING:
		return ""
	return GameModes.start_problem(Network.mode_id, Network.players.size())


## Como start_problem, pero para seguir jugando una partida ya empezada.
func continue_problem() -> String:
	if Network.state != Network.State.HOSTING:
		return ""
	return GameModes.continue_problem(Network.mode_id, Network.players.size())


## Empieza una partida nueva con todos los jugadores del mapa.
func start() -> void:
	var problem := start_problem()
	if problem != "":
		start_blocked.emit(problem)
		Network.announce(problem)
		return
	if ladder == null or not ladder.validate().is_empty():
		push_warning("Gun Game: la lista de armas tiene errores: %s" % [ladder.validate() if ladder else "sin lista"])
		return
	if active:
		stop()
	active = true
	teams = Network.is_online() and GameModes.has_teams(Network.mode_id)
	rounds = int(GameModes.info(Network.mode_id).rounds) if Network.is_online() else 1
	round_number = 1
	round_wins = {}
	match_over = false
	# El reparto de equipos sale antes que la partida, así cada uno ya sabe
	# su set de armas al empezar.
	Network.balance_teams()
	_roll_round()
	_register_all()
	_begin_round()
	started.emit()
	if _is_host():
		_to_peers(&"_net_start", [round_seed, phase, match_time, round_number, round_wins])


## Vuelve a empezar con los mismos jugadores, todos desde el nivel 1.
func restart() -> void:
	if not active:
		start()
		return
	# Si se fueron jugadores y el modo ya no se puede jugar, se termina.
	var problem := continue_problem()
	if problem != "":
		stop()
		start_blocked.emit(problem)
		Network.announce(problem)
		return
	# Después de una partida entera se vuelve a la ronda 1; si no, sigue la siguiente.
	if match_over or rounds <= 1:
		round_number = 1
		round_wins = {}
	else:
		round_number += 1
	match_over = false
	Network.balance_teams()
	_roll_round()
	for player: Player in _state:
		var state: Dictionary = _state[player]
		state.level = 0
		state.kills = 0
		state.total_kills = 0
		state.deaths = 0
		_apply_loadout(player)
	remote_stats.clear()
	_begin_round()
	if _is_host():
		_to_peers(&"_net_start", [round_seed, phase, match_time, round_number, round_wins])


func stop() -> void:
	active = false
	for player: Player in _state:
		if is_instance_valid(player):
			if player.weapons.killed.is_connected(_on_kill):
				player.weapons.killed.disconnect(_on_kill)
			if player.health.died.is_connected(_on_died):
				player.health.died.disconnect(_on_died)
			player.weapons.locked = false
			player.weapons.set_loadout(_state[player].free_loadout)
	_state.clear()
	remote_stats.clear()
	winner = null
	winner_id = 0
	winner_name = ""
	winner_team = GameModes.NO_TEAM
	teams = false
	team_sets = {}
	rounds = 1
	round_number = 1
	round_wins = {}
	match_over = false
	_reset_team_kills()
	round_ladder = null
	_set_phase(Phase.IDLE)
	stopped.emit()
	if _is_host():
		_to_peers(&"_net_stop", [])


## Los jugadores de este PC y los bots.
func _register_all() -> void:
	for group in [&"player", &"bot"]:
		for node in get_tree().get_nodes_in_group(group):
			_register(node as Player)


## Un jugador (un bot) que llega con la partida empezada entra desde el nivel 1.
func add_late_player(player: Player) -> void:
	if not active or _state.has(player):
		return
	_register(player)
	player.weapons.locked = phase == Phase.COUNTDOWN or phase == Phase.ENDED
	_share_progress()


## Un jugador (un bot) que sale de la partida.
func forget_player(player: Player) -> void:
	if not _state.has(player):
		return
	if player.weapons.killed.is_connected(_on_kill):
		player.weapons.killed.disconnect(_on_kill)
	if player.health.died.is_connected(_on_died):
		player.health.died.disconnect(_on_died)
	_state.erase(player)
	remote_stats.erase(player.net_id)


func _begin_round() -> void:
	winner = null
	winner_id = 0
	winner_name = ""
	winner_team = GameModes.NO_TEAM
	_reset_team_kills()
	match_time = 0.0
	for player: Player in _state:
		player.respawn()
	_set_phase(Phase.COUNTDOWN if countdown_time > 0.0 else Phase.PLAYING)


## Sortea el orden de armas de una ronda nueva. Sin semilla, se elige una al azar.
func _roll_round(seed_value: int = -1) -> void:
	round_seed = seed_value if seed_value >= 0 else randi()
	round_ladder = ladder.build_round(round_seed)
	team_sets = build_team_sets(ladder, round_seed) if teams else {}
	round_changed.emit()


## Sets de armas de los dos equipos para esa semilla: un arma principal
## (subfusil, escopeta, fusil automático o rifle) y una pistola de la lista.
## Los dos equipos tienen armas principales distintas si la lista tiene más
## de una. Misma semilla, mismos sets en todos los PC.
static func build_team_sets(from: GunGameLadder, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var primaries: Array[WeaponData] = []
	var pistols: Array[WeaponData] = []
	for weapon in from.weapons:
		if weapon == null or weapon.is_melee():
			continue
		if weapon.category == WeaponData.Category.PISTOL:
			pistols.append(weapon)
		else:
			primaries.append(weapon)
	var sets := {}
	var taken: Array[WeaponData] = []
	for team in GameModes.TEAMS:
		var set_weapons: Array[WeaponData] = []
		var pool := primaries.filter(func(w: WeaponData) -> bool: return not w in taken)
		if pool.is_empty():
			pool = primaries
		if not pool.is_empty():
			var primary: WeaponData = pool[rng.randi_range(0, pool.size() - 1)]
			taken.append(primary)
			set_weapons.append(primary)
		if not pistols.is_empty():
			set_weapons.append(pistols[rng.randi_range(0, pistols.size() - 1)])
		sets[team] = set_weapons
	return sets


## Set de armas de un equipo en la ronda actual (vacío sin equipos).
func team_set(team: int) -> Array:
	return team_sets.get(team, [])


func get_team_kills(team: int) -> int:
	return team_kills.get(team, 0)


func _reset_team_kills() -> void:
	team_kills = {GameModes.RED: 0, GameModes.BLUE: 0}
	team_goal = GameModes.team_kill_goal(Network.mode_id, _biggest_team()) if teams else 0
	team_score_changed.emit()


func _biggest_team() -> int:
	return maxi(Network.team_members(GameModes.RED).size(), Network.team_members(GameModes.BLUE).size())


func _end(won_by: Player) -> void:
	if phase == Phase.ENDED:
		return
	if Network.is_online():
		# En red gana quien el host diga: un cliente solo avisa que llegó.
		if _is_client():
			if won_by != null:
				_net_claim_win.rpc_id(1)
			return
		_finish_online(won_by.network_id() if won_by != null else _leader_id())
		return
	winner = won_by
	_set_phase(Phase.ENDED)
	if won_by != null:
		player_won.emit(won_by)


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	match phase:
		Phase.COUNTDOWN:
			phase_time_left = countdown_time
		Phase.ENDED:
			phase_time_left = end_screen_time if match_over or rounds <= 1 else round_end_time
		_:
			phase_time_left = 0.0
	var locked := phase == Phase.COUNTDOWN or phase == Phase.ENDED
	for player: Player in _state:
		if is_instance_valid(player):
			player.weapons.locked = locked
	phase_changed.emit(phase)


# --- Consultas ---------------------------------------------------------------

func get_level(player: Player) -> int:
	return _state[player].level if _state.has(player) else 0


func get_kills(player: Player) -> int:
	return _state[player].kills if _state.has(player) else 0


func get_total_kills(player: Player) -> int:
	return _state[player].total_kills if _state.has(player) else 0


func get_deaths(player: Player) -> int:
	return _state[player].deaths if _state.has(player) else 0


func is_playing(player: Player) -> bool:
	return active and _state.has(player)


func get_players() -> Array[Player]:
	var players: Array[Player] = []
	for player: Player in _state:
		players.append(player)
	return players


## Tabla de la partida para la lista (Tab) y la pantalla de fin: un
## diccionario por jugador {id, name, level, total_kills, deaths, me},
## ordenada por nivel y después por bajas.
func get_scoreboard() -> Array:
	var rows := []
	for player: Player in _state:
		var id := player.network_id() if Network.is_online() else 0
		rows.append({"id": id,
			"name": Network.player_name(id) if Network.is_online() else display_name(player),
			"level": get_level(player), "total_kills": get_total_kills(player),
			"deaths": get_deaths(player), "me": not player.is_bot(), "node": player,
			"team": Network.team_of(id) if Network.is_online() else GameModes.NO_TEAM})
	for id: int in remote_stats:
		if Network.players.has(id):
			var stats: Dictionary = remote_stats[id]
			rows.append({"id": id, "name": Network.player_name(id), "level": stats.level,
				"total_kills": stats.total_kills, "deaths": stats.deaths, "me": false,
				"team": Network.team_of(id)})
	if teams:
		# Por equipos: rojo arriba, azul abajo, y dentro de cada uno por bajas.
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.team < b.team or (a.team == b.team and a.total_kills > b.total_kills))
	else:
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.level > b.level or (a.level == b.level and a.total_kills > b.total_kills))
	return rows


## Quien sale del servidor a mitad de partida deja de salir en la lista.
func _forget_gone_players() -> void:
	for id: int in remote_stats.keys():
		if not Network.players.has(id):
			remote_stats.erase(id)


## Nombre de un jugador de este PC ("Jugador 2" en pantalla dividida).
static func display_name(player: Node) -> String:
	return str(player.get_meta(&"display_name", player.name))


## Quien va más alto (desempata quien tiene más bajas).
func get_leader() -> Player:
	var best: Player = null
	for player: Player in _state:
		if best == null or get_level(player) > get_level(best) \
				or (get_level(player) == get_level(best) and get_total_kills(player) > get_total_kills(best)):
			best = player
	return best


func get_time_left() -> float:
	return maxf(time_limit - match_time, 0.0) if time_limit > 0.0 else INF


# --- Progresión --------------------------------------------------------------

func _register(player: Player) -> void:
	if player == null or _state.has(player):
		return
	_state[player] = {
		"level": 0, "kills": 0, "total_kills": 0, "deaths": 0,
		"free_loadout": player.weapons.loadout.duplicate(),
	}
	player.weapons.killed.connect(_on_kill.bind(player))
	player.health.died.connect(_on_died.bind(player))
	_apply_loadout(player)


## Equipo de un jugador de este PC (el suyo o el del bot).
func _team_of(player: Player) -> int:
	return Network.team_of(player.network_id()) if Network.is_online() else GameModes.NO_TEAM


## Arma del nivel más el arma cuerpo a cuerpo (si el nivel no es ya esa).
func _apply_loadout(player: Player) -> void:
	if teams:
		var team_loadout: Array[WeaponData] = []
		for weapon: WeaponData in team_set(_team_of(player)):
			team_loadout.append(weapon)
		if ladder.melee != null:
			team_loadout.append(ladder.melee)
		if not team_loadout.is_empty():
			player.weapons.set_loadout(team_loadout, 0)
			return
	var weapon := round_ladder.weapon_at(get_level(player))
	var loadout: Array[WeaponData] = [weapon]
	if ladder.melee != null and ladder.melee != weapon:
		loadout.append(ladder.melee)
	player.weapons.set_loadout(loadout, 0)


func _on_died(info: DamageInfo, player: Player) -> void:
	if not _state.has(player):
		return
	_state[player].deaths += 1
	# En red la víctima se baja sola el nivel si la mataron con el cuchillo.
	if Network.is_online() and not teams and phase == Phase.PLAYING and info != null and info.attacker != null \
			and info.attacker != player and ladder.melee_steals_level and ladder.melee != null \
			and info.cause == ladder.melee.id:
		_set_level.call_deferred(player, maxi(get_level(player) - 1, 0))
	_share_progress()


func _on_kill(target: Health, info: DamageInfo, player: Player) -> void:
	if not active or phase != Phase.PLAYING or not _state.has(player):
		return
	var victim_node: Node = target.get_parent() if target != null else null
	# En red solo cuentan las bajas a otros jugadores (o bots), no a los blancos.
	if Network.is_online() and (victim_node == null or victim_node == player or not (
			victim_node.is_in_group(&"remote_player") or victim_node is Player)):
		return
	# En pantalla dividida tampoco.
	if players_only and (target == null or not target.get_parent() is Player):
		return
	# Por equipos no hay niveles: la baja suma al equipo (el host la cuenta).
	if teams:
		if Network.same_team(player.network_id(), Network.id_of(victim_node)):
			return
		_state[player].total_kills += 1
		if _is_host():
			_add_team_kill(_team_of(player), 1)
		_share_progress()
		return
	# Baja con el arma cuerpo a cuerpo: la víctima baja un nivel. En red se lo
	# baja la víctima misma (_on_died).
	if not Network.is_online() and ladder.melee_steals_level and ladder.melee != null and info.cause == ladder.melee.id:
		var victim := target.get_parent() as Player
		if victim != null and victim != player and _state.has(victim):
			_set_level.call_deferred(victim, maxi(get_level(victim) - 1, 0))
	var state: Dictionary = _state[player]
	state.total_kills += 1
	state.kills += 1
	_share_progress()
	if state.kills < ladder.kills_per_level:
		return
	if round_ladder.is_last_level(state.level):
		_end(player)
		return
	# Se cambia de arma después del disparo, no en medio.
	_set_level.call_deferred(player, state.level + 1)


func _set_level(player: Player, level: int) -> void:
	if not _state.has(player):
		return
	var state: Dictionary = _state[player]
	if state.level == level:
		return
	state.level = level
	state.kills = 0
	_apply_loadout(player)
	level_changed.emit(player, level)
	_share_progress()


# --- Red (D-032) -------------------------------------------------------------

## Manda un RPC solo a los jugadores que ya están en el mapa.
func _to_peers(method: StringName, args: Array) -> void:
	for id in Network.peers_in_game():
		callv(&"rpc_id", [id, method] + args)


func _is_host() -> bool:
	return Network.state == Network.State.HOSTING


func _is_client() -> bool:
	return Network.state == Network.State.CONNECTED


## Un cliente que acaba de cargar el mapa pide la partida en curso.
func request_state() -> void:
	if _is_client():
		_net_request_state.rpc_id(1)


@rpc("any_peer", "reliable")
func _net_request_state() -> void:
	if _is_host() and active:
		_net_start.rpc_id(multiplayer.get_remote_sender_id(), round_seed, phase, match_time, round_number, round_wins)
		for player: Player in _state:
			if player.is_bot():
				_net_bot_progress.rpc_id(multiplayer.get_remote_sender_id(), player.net_id, get_level(player), get_total_kills(player), get_deaths(player), round_seed)
			else:
				_net_progress.rpc_id(multiplayer.get_remote_sender_id(), get_level(player), get_total_kills(player), get_deaths(player), round_seed)
		if teams:
			_net_team_score.rpc_id(multiplayer.get_remote_sender_id(), get_team_kills(GameModes.RED), get_team_kills(GameModes.BLUE), team_goal)


## El host empieza (o reinicia) la partida en los clientes con su misma semilla.
@rpc("authority", "reliable")
func _net_start(seed_value: int, start_phase: int, played: float, number := 1, wins := {}) -> void:
	teams = GameModes.has_teams(Network.mode_id)
	rounds = int(GameModes.info(Network.mode_id).rounds)
	round_number = number
	round_wins = wins.duplicate()
	match_over = false
	_roll_round(seed_value)
	if not active:
		active = true
		_register_all()
		started.emit()
	remote_stats.clear()
	for player: Player in _state:
		var state: Dictionary = _state[player]
		state.level = 0
		state.kills = 0
		state.total_kills = 0
		state.deaths = 0
		_apply_loadout(player)
	_begin_round()
	match_time = played
	if start_phase != Phase.COUNTDOWN:
		_set_phase(start_phase as Phase)
	_share_progress()


@rpc("authority", "reliable")
func _net_stop() -> void:
	if active:
		stop()


## Cada jugador reparte su nivel, bajas y muertes.
func _share_progress() -> void:
	if not Network.is_online() or not active:
		return
	for player: Player in _state:
		if player.is_bot():
			if _is_host():
				_to_peers(&"_net_bot_progress", [player.net_id, get_level(player), get_total_kills(player), get_deaths(player), round_seed])
		else:
			_to_peers(&"_net_progress", [get_level(player), get_total_kills(player), get_deaths(player), round_seed])


## El host reparte el progreso de uno de sus bots.
@rpc("authority", "reliable")
func _net_bot_progress(bot_id: int, level: int, total_kills: int, deaths: int, seed_value: int = -1) -> void:
	if seed_value != round_seed or not Network.is_bot(bot_id):
		return
	remote_stats[bot_id] = {"level": level, "total_kills": total_kills, "deaths": deaths}


## `seed_value` es la ronda del que manda: lo de una ronda anterior no cuenta.
@rpc("any_peer", "reliable")
func _net_progress(level: int, total_kills: int, deaths: int, seed_value: int = -1) -> void:
	var id := multiplayer.get_remote_sender_id()
	if seed_value != round_seed:
		return
	var before: int = remote_stats.get(id, {}).get("total_kills", 0)
	remote_stats[id] = {"level": level, "total_kills": total_kills, "deaths": deaths}
	# Por equipos, el host suma al equipo de quien mató las bajas nuevas.
	if teams and _is_host() and total_kills > before:
		_add_team_kill(Network.team_of(id), total_kills - before)


## Solo el host: suma bajas a un equipo, las reparte y mira si ya ganó.
func _add_team_kill(team: int, amount: int) -> void:
	if not active or phase != Phase.PLAYING or not team_kills.has(team):
		return
	team_kills[team] += amount
	team_score_changed.emit()
	_to_peers(&"_net_team_score", [get_team_kills(GameModes.RED), get_team_kills(GameModes.BLUE), team_goal])
	if team_goal > 0 and team_kills[team] >= team_goal:
		_finish_team(team)


@rpc("authority", "reliable")
func _net_team_score(red: int, blue: int, goal: int) -> void:
	team_kills = {GameModes.RED: red, GameModes.BLUE: blue}
	team_goal = goal
	team_score_changed.emit()


## El equipo que va ganando (NO_TEAM si empatan).
func leading_team() -> int:
	var red := get_team_kills(GameModes.RED)
	var blue := get_team_kills(GameModes.BLUE)
	if red == blue:
		return GameModes.NO_TEAM
	return GameModes.RED if red > blue else GameModes.BLUE


func _finish_team(team: int) -> void:
	_apply_team_end(team)
	_to_peers(&"_net_end_team", [team])


@rpc("authority", "reliable")
func _net_end_team(team: int) -> void:
	_apply_team_end(team)


func _apply_team_end(team: int) -> void:
	if phase == Phase.ENDED or not active:
		return
	winner_team = team
	match_over = true
	winner_id = 0
	winner_name = "Equipo %s" % GameModes.team_name(team) if team != GameModes.NO_TEAM else ""
	winner = null
	if team != GameModes.NO_TEAM and team == Network.my_team():
		for player: Player in _state:
			if not player.is_bot():
				winner = player
	_set_phase(Phase.ENDED)
	if team != GameModes.NO_TEAM:
		player_won.emit(winner)


## Un cliente avisa que consiguió la baja con la última arma.
@rpc("any_peer", "reliable")
func _net_claim_win() -> void:
	if _is_host() and active and phase == Phase.PLAYING:
		_finish_online(multiplayer.get_remote_sender_id())


func _end_by_time() -> void:
	if teams:
		_finish_team(leading_team())
	elif Network.is_online():
		_finish_online(_leader_id())
	else:
		_end(get_leader())


## Id de red de quien va primero (0 si no hay nadie).
func _leader_id() -> int:
	var rows := get_scoreboard()
	return rows[0].id if not rows.is_empty() else 0


func _finish_online(winner_peer: int) -> void:
	if phase == Phase.ENDED or not active:
		return
	var wins := round_wins.duplicate()
	var over := true
	if rounds > 1:
		if winner_peer != 0:
			wins[winner_peer] = int(wins.get(winner_peer, 0)) + 1
		over = winner_peer != 0 and wins[winner_peer] >= GameModes.rounds_to_win(Network.mode_id)
	_apply_end(winner_peer, wins, over)
	_to_peers(&"_net_end", [winner_peer, wins, over])


@rpc("authority", "reliable")
func _net_end(winner_peer: int, wins := {}, over := true) -> void:
	_apply_end(winner_peer, wins, over)


## Rondas ganadas por un jugador (por su id de red).
func get_round_wins(id: int) -> int:
	return int(round_wins.get(id, 0))


func _apply_end(winner_peer: int, wins := {}, over := true) -> void:
	if phase == Phase.ENDED or not active:
		return
	round_wins = wins.duplicate()
	match_over = over
	winner_id = winner_peer
	winner_name = Network.player_name(winner_peer) if winner_peer != 0 else ""
	winner = null
	for player: Player in _state:
		if player.network_id() == winner_peer:
			winner = player
	_set_phase(Phase.ENDED)
	# Al mejor de N, ganar una ronda no es ganar la partida (ni cuenta para los logros).
	if winner_peer != 0 and match_over:
		player_won.emit(winner)
