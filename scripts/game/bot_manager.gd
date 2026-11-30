class_name BotManager
extends Node
## Pone y saca los bots del mapa (D-043). Lo crea el GunGameMode al cargar el
## mapa, así cada mapa con Gun Game puede tener bots sin tocar su escena.
##
## - Practicar (sin red): Settings.practice_bots bots que pelean contra el
##   jugador y entre ellos. En pantalla dividida no hay bots.
## - Servidor: Network lleva la lista (los bots son jugadores más, con "bot":
##   true) y el host rellena hasta Settings.host_bots jugadores. Aquí se crea un
##   Player con cerebro por cada bot de la lista y se borra cuando sale. En los
##   clientes no hace nada: ven a los bots como cualquier otro jugador en red.

const GROUP := &"bot_manager"
const PLAYER_SCENE := "res://scenes/player/player.tscn"

## Las pruebas lo cambian para tener bots sin tocar las opciones (-1 = las opciones).
static var practice_override := -1

var _bots := {}
var _offline_count := 0
var _started := false


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	_start.call_deferred()


func _start() -> void:
	_started = true
	var mode := _mode()
	if mode != null and mode.players_only:
		return
	if Network.state == Network.State.HOSTING:
		Network.roster_changed.connect(_sync_online)
		_sync_online()
	elif not Network.is_online():
		var count := practice_override if practice_override >= 0 else Settings.practice_bots
		set_practice_bots(count, Settings.bot_level)


## Los bots que hay ahora en el mapa.
func get_bots() -> Array[Player]:
	var result: Array[Player] = []
	for key in _bots:
		if is_instance_valid(_bots[key]):
			result.append(_bots[key])
	return result


## Sin red: deja `count` bots con esa dificultad (saca o agrega los que falten).
func set_practice_bots(count: int, difficulty: int) -> void:
	if Network.is_online():
		return
	count = clampi(count, 0, Network.MAX_PLAYERS - 1)
	for key: int in _bots.keys():
		if key >= count:
			_remove(key)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in count:
		var level := BotBrain.pick_level(difficulty, rng)
		var bot_name := Network.bot_display_name(i, level)
		if not _bots.has(i):
			_offline_count += 1
			_bots[i] = _spawn(0, bot_name, level)
		else:
			_set_level(_bots[i], bot_name, level)


## En el host: un Player por cada bot de la lista de Network.
func _sync_online() -> void:
	if Network.state != Network.State.HOSTING:
		return
	for id: int in Network.bot_ids():
		if not _bots.has(id):
			_bots[id] = _spawn(id, Network.player_name(id), Network.bot_level(id))
		var bot: Player = _bots[id]
		if is_instance_valid(bot):
			_set_team(bot, Network.team_of(id))
	for id: int in _bots.keys():
		if not Network.is_bot(id):
			_remove(id)


func _spawn(id: int, bot_name: String, difficulty: int) -> Player:
	var bot: Player = (load(PLAYER_SCENE) as PackedScene).instantiate()
	bot.name = "Bot%d" % (id if id != 0 else _offline_count)
	bot.brain = BotBrain.new(difficulty)
	bot.net_id = id
	bot.body_always_visible = true
	bot.uses_mouse = false
	bot.joy_device = -2
	bot.set_meta(&"display_name", bot_name)
	# No es el jugador de este PC: ni la cámara ni el HUD ni los logros son suyos.
	bot.remove_from_group(&"player")
	bot.add_to_group(&"bot")
	(bot.get_node("Head/Camera") as Camera3D).current = false
	var tag := Label3D.new()
	tag.name = "NameTag"
	tag.text = bot_name
	tag.position = Vector3(0, 1.65, 0)
	tag.pixel_size = 0.004
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 40
	tag.outline_size = 10
	tag.modulate = Color(0.96, 0.94, 0.88)
	tag.outline_modulate = Color(0.08, 0.08, 0.08)
	bot.add_child(tag)
	_ensure_nav()
	_map_root().add_child(bot)
	bot.weapons.visible = false
	bot.health.died.connect(func(_info: DamageInfo) -> void: tag.visible = false)
	bot.health.revived.connect(func() -> void: tag.visible = true)
	bot.respawn()
	var mode := _mode()
	if mode != null:
		mode.add_late_player(bot)
	return bot


func _set_level(bot: Player, bot_name: String, level: int) -> void:
	bot.brain.difficulty = level
	bot.set_meta(&"display_name", bot_name)
	var tag := bot.get_node_or_null(^"NameTag") as Label3D
	if tag != null:
		tag.text = bot_name


func _remove(key: int) -> void:
	var bot: Player = _bots.get(key)
	_bots.erase(key)
	if is_instance_valid(bot):
		var mode := _mode()
		if mode != null:
			mode.forget_player(bot)
		bot.queue_free()


func _set_team(bot: Player, team: int) -> void:
	if bot.avatar != null:
		bot.avatar.set_team(team)
	var tag := bot.get_node_or_null(^"NameTag") as Label3D
	if tag != null:
		tag.modulate = GameModes.team_color(team) if team != GameModes.NO_TEAM else Color(0.96, 0.94, 0.88)


## Hornea la malla de navegación la primera vez que hace falta un bot.
func _ensure_nav() -> void:
	if BotNav.find(get_tree()) != null:
		return
	var nav := BotNav.new()
	nav.name = "BotNav"
	var root := _map_root()
	root.add_child(nav)
	nav.bake_from(root)


func _map_root() -> Node:
	var mode := _mode()
	if mode != null and mode.get_parent() != null:
		return mode.get_parent()
	return get_tree().current_scene


func _mode() -> GunGameMode:
	return get_parent() as GunGameMode
