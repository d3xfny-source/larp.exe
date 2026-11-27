extends CanvasLayer
## Interfaz del juego: mira dinámica, marcador de impacto, vida, munición,
## arma y nivel del Gun Game, registro de bajas, velocímetro, ayuda y filtro retro.

const HELP_TEXT := """WASD  moverse
ESPACIO  saltar
SHIFT  correr
CTRL / C  agacharse
V  noclip (volar)
CLIC  disparar  (cuchillo: clic derecho, ataque fuerte)
R  recargar
1-9 / RUEDA  cambiar de arma, 0 cuchillo
Q  arma anterior
K  reaparecer
Y  chat (en red)
TAB  lista de jugadores
ESC  menú de pausa y opciones
F1  mostrar u ocultar ayuda
F2  filtro retro
F3  empezar o terminar el Gun Game (en red, solo el host)
F5  cámara en tercera persona

MANDO (DualSense / Xbox)
STICK IZQ.  moverse   L3  correr
STICK DER.  mirar
R2  disparar   L2  ataque fuerte del cuchillo
CRUZ  saltar   CÍRCULO / R3  agacharse
CUADRADO  recargar   TRIÁNGULO  arma anterior
R1 / L1 / CRUCETA  cambiar de arma (abajo: cuchillo)
OPTIONS  menú   CREATE  ayuda   PANEL TÁCTIL  Gun Game"""

## Con false no crea el menú de pausa, el chat, la lista Tab ni los avisos de
## logros: en pantalla dividida esos son de la pantalla entera (D-033).
var with_menus := true
var _player: Player
var _speed_label: Label
var _status_label: Label
var _help_label: Label
var _post: ColorRect
var _damage_flash: ColorRect
var _health_label: Label
var _death_label: Label
var _ammo_label: Label
var _game_label: Label
var _center_label: Label
var _clock_label: Label
var _end_window: MatchEndWindow
var _shown_phase := -1
var _go_timer := 0.0
var _weapon_label: Label
var _connected_health: Health
var _connected_weapons: WeaponHolder
var _connected_mode: GunGameMode
var _crosshair: Crosshair
var _kill_feed: KillFeed
var _level_label: Label
var _level_timer := 0.0
var _shown_level := -1
var _shown_count := -1
var _help_hint: Label
var _version := str(ProjectSettings.get_setting("application/config/version", "dev"))


func _ready() -> void:
	_post = ColorRect.new()
	_post.name = "RetroPost"
	_post.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/retro_post.gdshader")
	_post.material = material
	add_child(_post)

	# Destello rojo al recibir daño.
	_damage_flash = ColorRect.new()
	_damage_flash.name = "DamageFlash"
	_damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_flash.color = Color(0.8, 0.0, 0.0, 0.0)
	add_child(_damage_flash)

	_crosshair = Crosshair.new()
	_crosshair.name = "Crosshair"
	add_child(_crosshair)

	_kill_feed = KillFeed.new()
	_kill_feed.name = "KillFeed"
	add_child(_kill_feed)

	if with_menus:
		var chat := ChatBox.new()
		chat.name = "ChatBox"
		add_child(chat)

		var player_list := PlayerList.new()
		add_child(player_list)

		var toast := AchievementToast.new()
		toast.name = "AchievementToast"
		add_child(toast)

	_level_label = Label.new()
	_level_label.name = "LevelUp"
	_level_label.set_anchors_preset(Control.PRESET_CENTER)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.position = Vector2(-300, 40)
	_level_label.size = Vector2(600, 40)
	_style(_level_label, 26, Color(1.0, 0.85, 0.2))
	add_child(_level_label)

	_speed_label = Label.new()
	_speed_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_label.size = Vector2(320, 40)
	_speed_label.position = Vector2(-160, -64)
	_style(_speed_label, 24, Color(1.0, 0.85, 0.2), UiFonts.CONSOLE)
	add_child(_speed_label)

	_status_label = Label.new()
	_status_label.position = Vector2(16, 10)
	_style(_status_label, 16, Color(0.95, 0.2, 0.2), UiFonts.CONSOLE)
	add_child(_status_label)

	_help_hint = Label.new()
	_help_hint.text = "F1 / CREATE  ayuda"
	_help_hint.position = Vector2(16, 30)
	_style(_help_hint, 13, Color(0.9, 0.9, 0.9, 0.7))
	add_child(_help_hint)

	# La ayuda empieza oculta: F1 la muestra.
	_help_label = Label.new()
	_help_label.text = HELP_TEXT
	_help_label.position = Vector2(16, 52)
	_style(_help_label, 14, Color(0.9, 0.9, 0.9, 0.85))
	_help_label.visible = false
	add_child(_help_label)

	_health_label = Label.new()
	_health_label.name = "Health"
	_health_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_health_label.position = Vector2(24, -64)
	_health_label.size = Vector2(200, 48)
	_style(_health_label, 32, Color(1.0, 0.85, 0.2), UiFonts.HUD_BOLD)
	add_child(_health_label)

	_death_label = Label.new()
	_death_label.name = "Death"
	_death_label.set_anchors_preset(Control.PRESET_CENTER)
	_death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_label.size = Vector2(600, 90)
	_death_label.position = Vector2(-300, 60)
	_style(_death_label, 24, Color(0.95, 0.2, 0.2))
	_death_label.visible = false
	add_child(_death_label)

	_ammo_label = Label.new()
	_ammo_label.name = "Ammo"
	_ammo_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo_label.position = Vector2(-264, -64)
	_ammo_label.size = Vector2(240, 48)
	_style(_ammo_label, 32, Color(1.0, 0.85, 0.2), UiFonts.HUD_BOLD)
	add_child(_ammo_label)

	_weapon_label = Label.new()
	_weapon_label.name = "WeaponName"
	_weapon_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_label.position = Vector2(-264, -88)
	_weapon_label.size = Vector2(240, 28)
	_style(_weapon_label, 16, Color(0.9, 0.9, 0.9))
	add_child(_weapon_label)

	_game_label = Label.new()
	_game_label.name = "GunGame"
	_game_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_game_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_label.position = Vector2(-360, 12)
	_game_label.size = Vector2(720, 30)
	_style(_game_label, 18, Color(1.0, 0.85, 0.2))
	add_child(_game_label)

	_clock_label = Label.new()
	_clock_label.name = "Clock"
	_clock_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_label.position = Vector2(-100, 40)
	_clock_label.size = Vector2(200, 30)
	_style(_clock_label, 20, Color(0.95, 0.95, 0.95))
	add_child(_clock_label)

	_center_label = Label.new()
	_center_label.name = "Countdown"
	_center_label.set_anchors_preset(Control.PRESET_CENTER)
	_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center_label.position = Vector2(-300, -140)
	_center_label.size = Vector2(600, 100)
	_style(_center_label, 64, Color(1.0, 0.85, 0.2), UiFonts.HUD_BOLD)
	_center_label.add_theme_constant_override("outline_size", 10)
	add_child(_center_label)

	_end_window = MatchEndWindow.new()
	_end_window.name = "MatchEnd"
	_end_window.visible = false
	add_child(_end_window)

	if not with_menus:
		# En media pantalla el título del Gun Game baja para no tapar la versión.
		_game_label.position.y = 54
		_clock_label.position.y = 82
	if with_menus:
		var pause_menu := PauseMenu.new()
		pause_menu.name = "PauseMenu"
		add_child(pause_menu)
	Settings.changed.connect(_apply_settings)
	_apply_settings()


## El jugador de esta pantalla (sin llamarla, el primero del grupo "player").
func set_player(player: Player) -> void:
	_player = player


func get_player() -> Player:
	return _player


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_help"):
		_help_label.visible = not _help_label.visible
	elif event.is_action_pressed("toggle_post"):
		Settings.set_value("retro_filter", not Settings.retro_filter)


func _apply_settings() -> void:
	_post.visible = Settings.retro_filter


func _process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Player
		if _player == null:
			return
	if _connected_health != _player.health:
		_connected_health = _player.health
		_connected_health.damaged.connect(_on_player_damaged)
		_kill_feed.local_player = _player
	if _connected_weapons != _player.weapons and _player.weapons != null:
		_connected_weapons = _player.weapons
		_connected_weapons.hit.connect(_on_hit)
		_connected_weapons.killed.connect(_on_kill)
	_help_hint.visible = not _help_label.visible
	_crosshair.visible = not _player.is_dead and not Settings.menu_open
	if _player.weapons != null and _player.weapons.current != null:
		_crosshair.dot_only = _player.weapons.current.is_melee()
		_crosshair.set_spread(_player.weapons.get_current_spread(), Settings.fov)
	_level_timer = maxf(_level_timer - _delta, 0.0)
	_level_label.modulate.a = clampf(_level_timer * 2.0, 0.0, 1.0)
	_damage_flash.color.a = move_toward(_damage_flash.color.a, 0.0, _delta * 1.5)
	_health_label.text = "+ %d" % ceili(_player.health.health)
	var health_color := Color(1.0, 0.85, 0.2)
	if _player.is_spawn_protected():
		health_color = Color(0.5, 0.8, 1.0)
	elif _player.health.health <= 25.0:
		health_color = Color(0.95, 0.2, 0.2)
	_health_label.add_theme_color_override("font_color", health_color)
	_death_label.visible = _player.is_dead
	if _player.is_dead:
		var cause := str(_player.last_death.cause) if _player.last_death != null else ""
		_death_label.text = "HAS MUERTO%s\nreapareces en %.1f s" % [
			"  //  " + cause.to_upper() if cause != "" else "", _player.get_respawn_time_left()]

	var weapons := _player.weapons
	if weapons != null and weapons.current != null:
		_weapon_label.text = weapons.current.display_name.to_upper()
		if weapons.current.is_melee():
			_ammo_label.text = ""
		elif weapons.is_reloading:
			_ammo_label.text = "RECARGANDO"
		else:
			var reserve: int = weapons.get_reserve()
			_ammo_label.text = "%d / %s" % [weapons.get_mag(), "∞" if reserve < 0 else str(reserve)]
		_ammo_label.add_theme_color_override("font_color",
			Color(0.95, 0.2, 0.2) if weapons.get_mag() <= weapons.current.magazine / 4 else Color(1.0, 0.85, 0.2))

	var mode := get_tree().get_first_node_in_group(&"game_mode") as GunGameMode
	if mode != _connected_mode and mode != null:
		_connected_mode = mode
		mode.level_changed.connect(_on_level_changed)
	_update_match(mode, _delta)
	_game_label.visible = mode != null and mode.is_playing(_player)
	if _game_label.visible and mode.teams:
		_game_label.text = team_status(mode, Network.my_team())
		_game_label.add_theme_color_override("font_color", GameModes.team_color(Network.my_team()))
	elif _game_label.visible:
		_game_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
		var level := mode.get_level(_player)
		var count := mode.round_ladder.level_count()
		var next := "ÚLTIMA ARMA: UNA BAJA PARA GANAR" if mode.round_ladder.is_last_level(level) \
			else "SIGUIENTE: " + mode.round_ladder.weapon_at(level + 1).display_name.to_upper()
		var title := round_status(mode) if mode.rounds > 1 else "GUN GAME"
		_game_label.text = "%s  //  NIVEL %d/%d  //  %s" % [title, level + 1, count, next]

	var speed := _player.get_horizontal_speed()
	_speed_label.text = "%d u/s   %.1f m/s" % [roundi(speed * Player.UNITS_PER_METER), speed]
	var flags: PackedStringArray = ["LARP.EXE v%s  //  %d FPS" % [_version, Engine.get_frames_per_second()]]
	if _player.noclip:
		flags.append("NOCLIP")
	if _player.is_crouching:
		flags.append("AGACHADO")
	if _player.is_spawn_protected():
		flags.append("PROTEGIDO")
	var net := Network.describe()
	if not net.is_empty():
		flags.append(net)
	_status_label.text = "  ".join(flags)


## Inicio de la línea del 1v1: la ronda y cuántas lleva cada uno (tú primero).
static func round_status(mode: GunGameMode) -> String:
	var me := Network.my_id()
	var rival := 0
	for id: int in Network.players:
		if id != me:
			rival = id
	return "1V1  //  RONDA %d DE %d  //  %d - %d" % [mode.round_number, mode.rounds,
		mode.get_round_wins(me), mode.get_round_wins(rival)]


## Línea de Red vs Blue: tu equipo, el marcador y la meta.
static func team_status(mode: GunGameMode, team: int) -> String:
	return "RED VS BLUE  //  EQUIPO %s  //  ROJO %d - %d AZUL  //  META %d" % [
		GameModes.team_name(team).to_upper(), mode.get_team_kills(GameModes.RED),
		mode.get_team_kills(GameModes.BLUE), mode.team_goal]


## Aviso de la cuenta atrás en Red vs Blue: tu equipo y su set de armas.
static func team_loadout_text(mode: GunGameMode, team: int) -> String:
	var names := PackedStringArray()
	for weapon: WeaponData in mode.team_set(team):
		names.append(weapon.display_name.to_upper())
	return "EQUIPO %s  //  %s" % [GameModes.team_name(team).to_upper(), " + ".join(names)]


func _on_hit(target: Health, _amount: float, _info: DamageInfo) -> void:
	_crosshair.flash_hit(false)
	if not target.is_dead():  # Si murió suena la baja, no los dos.
		Sfx.play(self, "hitmarker", -6.0, 0.0)


func _on_kill(_target: Health, _info: DamageInfo) -> void:
	_crosshair.flash_hit(true)
	Sfx.play(self, "kill", -3.0, 0.0)


func _on_level_changed(player: Player, level: int) -> void:
	if player != _player:
		return
	if _shown_level >= 0 and level != _shown_level:
		Sfx.play(self, "level_up" if level > _shown_level else "level_down", -2.0, 0.0)
	_shown_level = level
	var mode := _connected_mode
	_level_label.text = "NIVEL %d  //  %s" % [level + 1, mode.round_ladder.weapon_at(level).display_name.to_upper()]
	_level_timer = 2.0


func _update_match(mode: GunGameMode, delta: float) -> void:
	var playing := mode != null and mode.is_playing(_player)
	var phase: int = mode.phase if playing else GunGameMode.Phase.IDLE
	if phase != _shown_phase:
		if phase == GunGameMode.Phase.PLAYING and _shown_phase == GunGameMode.Phase.COUNTDOWN:
			_go_timer = 1.0
			Sfx.play(self, "go", -2.0, 0.0)
		if phase == GunGameMode.Phase.ENDED:
			_end_window.show_results(mode, _player)
			Sfx.play(self, "win" if mode.winner == _player else "lose", 0.0, 0.0)
		if phase == GunGameMode.Phase.COUNTDOWN or phase == GunGameMode.Phase.IDLE:
			_shown_level = 0 if phase == GunGameMode.Phase.COUNTDOWN else -1
		if phase == GunGameMode.Phase.COUNTDOWN and mode.teams:
			_level_label.text = team_loadout_text(mode, Network.my_team())
			_level_label.add_theme_color_override("font_color", GameModes.team_color(Network.my_team()))
			_level_timer = mode.countdown_time + 1.5
		elif phase == GunGameMode.Phase.COUNTDOWN:
			_level_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
		_shown_phase = phase
	_end_window.visible = phase == GunGameMode.Phase.ENDED
	if _end_window.visible:
		_end_window.update_restart(mode.phase_time_left)

	_go_timer = maxf(_go_timer - delta, 0.0)
	if phase == GunGameMode.Phase.COUNTDOWN:
		var count := ceili(mode.phase_time_left)
		if count != _shown_count:
			_shown_count = count
			# Voz de locutor para 5..1 (Kenney); más largo, el pitido de siempre.
			Sfx.play(self, "voice_%d" % count if count >= 1 and count <= 5 else "countdown", -3.0, 0.0)
		_center_label.text = str(count)
	elif _go_timer > 0.0:
		_center_label.text = "¡A JUGAR!"
	else:
		_center_label.text = ""
	if phase != GunGameMode.Phase.COUNTDOWN:
		_shown_count = -1
	_clock_label.visible = playing and phase == GunGameMode.Phase.PLAYING and mode.time_limit > 0.0
	if _clock_label.visible:
		_clock_label.text = MatchEndWindow.format_time(mode.get_time_left())


func _on_player_damaged(amount: float, _info: DamageInfo) -> void:
	_damage_flash.color.a = clampf(_damage_flash.color.a + 0.15 + amount / 200.0, 0.0, 0.55)


func _style(label: Label, size: int, color: Color, font := UiFonts.HUD) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiFonts.apply(label, font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
