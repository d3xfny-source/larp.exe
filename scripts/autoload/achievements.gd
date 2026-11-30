extends Node
## Logros: cuentan estadísticas del jugador local y se guardan en este PC
## (user://logros.cfg). La lista está en data/achievements/logros.json y se
## edita sin tocar código. Solo cuenta lo que pasa en una partida de Gun Game
## en curso, así que disparar a los blancos fuera de partida no suma.

signal unlocked(achievement: Dictionary)
signal stats_changed

const DATA_PATH := "res://data/achievements/logros.json"
const SAVE_PATH := "user://logros.cfg"

## Segundos después de morir en los que salir del servidor cuenta como Rage Quit.
const RAGE_QUIT_WINDOW := 15.0
## FPS por debajo de los que ganar cuenta como Lag Master.
const LAG_FPS := 20
## Muertes en una partida para la pantalla azul.
const BSOD_DEATHS := 7
## Parte del tiempo de partida para I'm John Speedrun.
const SPEEDRUN_FRACTION := 0.2

## Logros en orden: {id, name, description, stat, goal, hidden, special}.
var list: Array[Dictionary] = []
## Estadísticas acumuladas: nombre -> número.
var stats := {}
## Logros conseguidos: id -> fecha ("2026-11-26 11:30").
var done := {}
## Archivo de guardado; las pruebas lo cambian para no tocar los logros reales.
var save_path := SAVE_PATH

var _mode: Node  # GunGameMode (sin tipo: usa autoloads)
var _player: Node  # Player
var _streak := 0
var _deaths_this_match := 0
var _knifed_this_match := false
var _kills_this_match := 0
var _gun_kills_this_match := 0
var _last_death_msec := -1
## Las pruebas lo cambian para simular FPS bajos (-1 = FPS reales).
var debug_fps := -1
## Los logros de ganar piden al menos un rival humano (en red). Las pruebas
## de un jugador lo apagan.
var require_human_rival := true
## Cuadros y segundos jugados en la partida, para el FPS promedio (Lag Master).
var _match_frames := 0
var _match_seconds := 0.0


func _ready() -> void:
	load_definitions()
	load_progress()
	get_tree().node_added.connect(_on_node_added)
	Network.left.connect(_on_left_server)


func _process(_delta: float) -> void:
	if _counting():
		_match_frames += 1
		_match_seconds += _delta
	# Velocidad máxima (bunny hop). Solo durante una partida y sin noclip.
	if _counting() and is_instance_valid(_player) and not _player.noclip:
		var speed: float = _player.get_horizontal_speed() * _player.UNITS_PER_METER
		if speed > get_stat("top_speed"):
			_set_max("top_speed", floorf(speed))


# --- Datos ------------------------------------------------------------------

func load_definitions() -> void:
	list.clear()
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_warning("Logros: no se encontró %s" % DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or not parsed.get("logros") is Array:
		push_warning("Logros: %s no tiene una lista \"logros\"" % DATA_PATH)
		return
	for entry: Variant in parsed.logros:
		if entry is Dictionary and entry.has("id") and entry.has("stat"):
			list.append({
				"id": String(entry.id), "name": String(entry.get("name", entry.id)),
				"description": String(entry.get("description", "")),
				"stat": String(entry.stat), "goal": int(entry.get("goal", 1)),
				"hidden": bool(entry.get("hidden", false)),
				"special": bool(entry.get("special", false)),
			})


func load_progress() -> void:
	stats.clear()
	done.clear()
	var file := ConfigFile.new()
	if file.load(save_path) != OK:
		return
	for key: String in file.get_section_keys("estadisticas") if file.has_section("estadisticas") else []:
		stats[key] = int(file.get_value("estadisticas", key, 0))
	for key: String in file.get_section_keys("logros") if file.has_section("logros") else []:
		done[key] = String(file.get_value("logros", key, ""))


func save_progress() -> void:
	var file := ConfigFile.new()
	for key: String in stats:
		file.set_value("estadisticas", key, stats[key])
	for key: String in done:
		file.set_value("logros", key, done[key])
	file.save(save_path)


## Borra todo el progreso (botón "Reiniciar logros").
func reset_progress() -> void:
	stats.clear()
	done.clear()
	save_progress()
	stats_changed.emit()


func get_stat(stat: String) -> int:
	return int(stats.get(stat, 0))


func is_unlocked(id: String) -> bool:
	return done.has(id)


func unlocked_count() -> int:
	return done.size()


## Progreso de un logro entre 0 y 1.
func progress(achievement: Dictionary) -> float:
	return clampf(float(get_stat(achievement.stat)) / maxf(achievement.goal, 1), 0.0, 1.0)


## Suma a una estadística (y desbloquea lo que toque).
func add_stat(stat: String, amount := 1) -> void:
	# Con trucos puestos (D-044) no cuenta nada.
	if CheatBridge.cheating():
		return
	stats[stat] = get_stat(stat) + amount
	_after_change(stat)


## Logros especiales que se cumplen una sola vez (Konami, Noclip…).
func trigger(stat: String) -> void:
	if get_stat(stat) > 0:
		return
	add_stat(stat)


func _set_max(stat: String, value: float) -> void:
	stats[stat] = int(value)
	_after_change(stat)


func _after_change(stat: String) -> void:
	for achievement in list:
		if achievement.stat == stat and not done.has(achievement.id) and get_stat(stat) >= achievement.goal:
			done[achievement.id] = Time.get_datetime_string_from_system(false, true).substr(0, 16)
			unlocked.emit(achievement)
	save_progress()
	stats_changed.emit()


# --- Eventos del juego ------------------------------------------------------

func _on_node_added(node: Node) -> void:
	if node.is_in_group(&"game_mode") or node.get_script() != null and node.has_signal("player_won") and node.has_signal("level_changed"):
		_watch_mode(node)
	elif node.is_in_group(&"player") or node.has_method("get_horizontal_speed"):
		_watch_player.call_deferred(node)


func _watch_mode(mode: Node) -> void:
	if mode == _mode:
		return
	_mode = mode
	mode.level_changed.connect(_on_level_changed)
	mode.player_won.connect(_on_player_won)
	mode.phase_changed.connect(_on_phase_changed)


## Solo el jugador local (en red: el que controla este PC).
func _watch_player(player: Node) -> void:
	if not is_instance_valid(player) or player == _player:
		return
	# Los demás jugadores en red (RemotePlayer) y los bots (D-043) no cuentan.
	if player.is_in_group(&"remote_player") or player.is_in_group(&"bot") or player.get("brain") != null:
		return
	# En pantalla dividida los logros son del jugador 1 (teclado y ratón).
	if player.get("input_prefix") == "p2_":
		return
	if not player.has_node("Health") or player.get("weapons") == null:
		return
	_player = player
	player.weapons.killed.connect(_on_kill)
	player.weapons.weapon_changed.connect(_on_weapon_changed)
	player.health.died.connect(_on_died)


func _counting() -> bool:
	return is_instance_valid(_mode) and _mode.active and _mode.phase == 2 and is_instance_valid(_player) and _mode.is_playing(_player)


func _on_kill(target: Health, info: DamageInfo) -> void:
	if not _counting() or target == null or target.get_parent() == _player:
		return
	add_stat("kills")
	_kills_this_match += 1
	if _mode.ladder != null and _mode.ladder.melee != null and info.cause == _mode.ladder.melee.id:
		add_stat("knife_kills")
	else:
		_gun_kills_this_match += 1
	if info.zone == &"head":
		add_stat("headshots")
	_streak += 1
	if _streak > get_stat("best_streak"):
		_set_max("best_streak", _streak)


func _on_died(info: DamageInfo) -> void:
	_streak = 0
	_last_death_msec = Time.get_ticks_msec()
	if info != null and info.cause == DamageInfo.CAUSE_VOID:
		trigger("void_falls")
	if _counting():
		_deaths_this_match += 1
		if _deaths_this_match >= BSOD_DEATHS:
			trigger("bsod")


## Un arma de fuego sin modelo (por ejemplo una mal configurada): Error 404.
func _on_weapon_changed(weapon: WeaponData) -> void:
	if weapon != null and not weapon.is_melee() and weapon.model == null:
		trigger("missing_models")


## Salir de un servidor (o cerrar el juego estando en uno) poco después de morir.
func _on_left_server() -> void:
	if _last_death_msec < 0:
		return
	var dead_now: bool = is_instance_valid(_player) and _player.is_dead
	if dead_now or (Time.get_ticks_msec() - _last_death_msec) / 1000.0 <= RAGE_QUIT_WINDOW:
		trigger("rage_quits")


## Ganchito del menú principal para el código Konami.
func konami() -> void:
	trigger("konami")


func current_fps() -> float:
	return float(debug_fps) if debug_fps >= 0 else Engine.get_frames_per_second()


## FPS promedio de toda la partida (Lag Master). Sin datos, el FPS actual.
func match_average_fps() -> float:
	if debug_fps >= 0 or _match_seconds <= 0.0:
		return current_fps()
	return _match_frames / _match_seconds


## Hay al menos otra persona en la partida (no solo blancos de práctica ni
## bots): en red o en pantalla dividida.
func has_human_rival() -> bool:
	return not require_human_rival or Network.human_count() >= 2 \
		or (is_inside_tree() and get_tree().get_nodes_in_group(&"player").size() >= 2)


func _on_level_changed(player: Node, level: int) -> void:
	if player != _player or not is_instance_valid(_mode):
		return
	var previous: int = player.get_meta("achievements_level", 0)
	player.set_meta("achievements_level", level)
	if not _counting():
		return
	if level > previous:
		add_stat("levels_up", level - previous)
	elif level < previous:
		_knifed_this_match = true
		add_stat("knifed")


func _on_phase_changed(phase: int) -> void:
	if phase == 1:  # Cuenta atrás: empieza una partida nueva.
		_deaths_this_match = 0
		_knifed_this_match = false
		_kills_this_match = 0
		_gun_kills_this_match = 0
		_streak = 0
		_match_frames = 0
		_match_seconds = 0.0
		if is_instance_valid(_player):
			_player.set_meta("achievements_level", 0)


func _on_player_won(player: Node) -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_mode) or not _mode.is_playing(_player):
		return
	add_stat("matches")
	if _kills_this_match == 0:
		trigger("pacifist")
	if player != _player or not has_human_rival():
		return
	add_stat("wins")
	if _gun_kills_this_match == 0 and _kills_this_match > 0:
		trigger("jedi")
	if _mode.time_limit > 0.0 and _mode.match_time <= _mode.time_limit * SPEEDRUN_FRACTION:
		trigger("speedrun")
	if match_average_fps() < LAG_FPS:
		trigger("lag_wins")
	if _deaths_this_match == 0:
		add_stat("flawless_wins")
	if _knifed_this_match:
		add_stat("comeback_wins")
