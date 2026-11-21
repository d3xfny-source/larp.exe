class_name GunGameMode
extends Node
## Reglas de Dexgar's Classic Gun Game: cada baja sube un nivel de arma y la
## baja con el arma cuerpo a cuerpo baja un nivel a la víctima. Gana quien
## consigue una baja con la última arma de la lista.
##
## Por ahora se prueba en el mapa de prototipo contra los blancos de práctica:
## F3 empieza o termina el Gun Game.

signal started
signal stopped
signal level_changed(player: Player, level: int)
signal player_won(player: Player)

const GROUP := &"game_mode"

@export var ladder: GunGameLadder
## Empieza solo al cargar el mapa.
@export var autostart := false

var active := false
## Player -> {"level": int, "kills": int, "free_loadout": Array[WeaponData]}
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


func start() -> void:
	if ladder == null or not ladder.validate().is_empty():
		push_warning("Gun Game: la lista de armas tiene errores: %s" % [ladder.validate() if ladder else "sin lista"])
		return
	if active:
		stop()
	active = true
	for node in get_tree().get_nodes_in_group("player"):
		_register(node as Player)
	started.emit()


func stop() -> void:
	active = false
	for player: Player in _state:
		if is_instance_valid(player):
			var killed_signal := player.weapons.killed
			if killed_signal.is_connected(_on_kill):
				killed_signal.disconnect(_on_kill)
			player.weapons.set_loadout(_state[player].free_loadout)
	_state.clear()
	stopped.emit()


func get_level(player: Player) -> int:
	return _state[player].level if _state.has(player) else 0


func get_kills(player: Player) -> int:
	return _state[player].kills if _state.has(player) else 0


func is_playing(player: Player) -> bool:
	return active and _state.has(player)


func _register(player: Player) -> void:
	if player == null or _state.has(player):
		return
	_state[player] = {"level": 0, "kills": 0, "free_loadout": player.weapons.loadout.duplicate()}
	player.weapons.killed.connect(_on_kill.bind(player))
	_apply_loadout(player)


## Arma del nivel más el arma cuerpo a cuerpo (si el nivel no es ya esa).
func _apply_loadout(player: Player) -> void:
	var weapon := ladder.weapon_at(get_level(player))
	var loadout: Array[WeaponData] = [weapon]
	if ladder.melee != null and ladder.melee != weapon:
		loadout.append(ladder.melee)
	player.weapons.set_loadout(loadout, 0)


func _on_kill(target: Health, info: DamageInfo, player: Player) -> void:
	if not active or not _state.has(player):
		return
	# Baja con el arma cuerpo a cuerpo: la víctima baja un nivel.
	if ladder.melee_steals_level and ladder.melee != null and info.cause == ladder.melee.id:
		var victim := target.get_parent() as Player
		if victim != null and victim != player and _state.has(victim):
			_set_level.call_deferred(victim, maxi(get_level(victim) - 1, 0))
	var state: Dictionary = _state[player]
	state.kills += 1
	if state.kills < ladder.kills_per_level:
		return
	if ladder.is_last_level(state.level):
		player_won.emit(player)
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
