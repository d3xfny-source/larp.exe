class_name GunGameMode
extends Node
## Reglas y partida de Dexgar's Classic Gun Game: cada baja sube un nivel de
## arma y la baja con el arma cuerpo a cuerpo baja un nivel a la víctima.
## Gana quien consigue una baja con la última arma de la lista (o quien vaya
## más alto al acabarse el tiempo).
##
## Partida: cuenta atrás → juego → pantalla de fin → reinicio automático.
## Por ahora se prueba en el mapa de prototipo contra los blancos de práctica:
## F3 empieza o termina el Gun Game.

signal started
signal stopped
signal phase_changed(phase: Phase)
signal level_changed(player: Player, level: int)
signal player_won(player: Player)
## Se sorteó un orden de armas nuevo (al empezar y en cada reinicio).
signal round_changed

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

var active := false
var phase: Phase = Phase.IDLE
## Segundos que quedan de la fase actual (cuenta atrás o pantalla de fin).
var phase_time_left := 0.0
## Segundos jugados desde que terminó la cuenta atrás.
var match_time := 0.0
var winner: Player
## Lista de la ronda actual, con el orden ya sorteado. El HUD la lee de aquí.
var round_ladder: GunGameLadder
## Semilla del sorteo de la ronda (en red la mandará el host a los clientes).
var round_seed := 0
## Player -> {"level", "kills" (del nivel), "total_kills", "deaths", "free_loadout"}
var _state := {}


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if autostart:
		start.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_gun_game"):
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
			if time_limit > 0.0 and match_time >= time_limit:
				_end(get_leader())
		Phase.ENDED:
			phase_time_left -= delta
			if phase_time_left <= 0.0:
				restart()


# --- Partida -----------------------------------------------------------------

## Empieza una partida nueva con todos los jugadores del mapa.
func start() -> void:
	if ladder == null or not ladder.validate().is_empty():
		push_warning("Gun Game: la lista de armas tiene errores: %s" % [ladder.validate() if ladder else "sin lista"])
		return
	if active:
		stop()
	active = true
	_roll_round()
	for node in get_tree().get_nodes_in_group("player"):
		_register(node as Player)
	_begin_round()
	started.emit()


## Vuelve a empezar con los mismos jugadores, todos desde el nivel 1.
func restart() -> void:
	if not active:
		start()
		return
	_roll_round()
	for player: Player in _state:
		var state: Dictionary = _state[player]
		state.level = 0
		state.kills = 0
		state.total_kills = 0
		state.deaths = 0
		_apply_loadout(player)
	_begin_round()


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
	winner = null
	round_ladder = null
	_set_phase(Phase.IDLE)
	stopped.emit()


func _begin_round() -> void:
	winner = null
	match_time = 0.0
	for player: Player in _state:
		player.respawn()
	_set_phase(Phase.COUNTDOWN if countdown_time > 0.0 else Phase.PLAYING)


## Sortea el orden de armas de una ronda nueva. Sin semilla, se elige una al azar.
func _roll_round(seed_value: int = -1) -> void:
	round_seed = seed_value if seed_value >= 0 else randi()
	round_ladder = ladder.build_round(round_seed)
	round_changed.emit()


func _end(won_by: Player) -> void:
	if phase == Phase.ENDED:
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
			phase_time_left = end_screen_time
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


## Arma del nivel más el arma cuerpo a cuerpo (si el nivel no es ya esa).
func _apply_loadout(player: Player) -> void:
	var weapon := round_ladder.weapon_at(get_level(player))
	var loadout: Array[WeaponData] = [weapon]
	if ladder.melee != null and ladder.melee != weapon:
		loadout.append(ladder.melee)
	player.weapons.set_loadout(loadout, 0)


func _on_died(_info: DamageInfo, player: Player) -> void:
	if _state.has(player):
		_state[player].deaths += 1


func _on_kill(target: Health, info: DamageInfo, player: Player) -> void:
	if not active or phase != Phase.PLAYING or not _state.has(player):
		return
	# Baja con el arma cuerpo a cuerpo: la víctima baja un nivel.
	if ladder.melee_steals_level and ladder.melee != null and info.cause == ladder.melee.id:
		var victim := target.get_parent() as Player
		if victim != null and victim != player and _state.has(victim):
			_set_level.call_deferred(victim, maxi(get_level(victim) - 1, 0))
	var state: Dictionary = _state[player]
	state.total_kills += 1
	state.kills += 1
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
