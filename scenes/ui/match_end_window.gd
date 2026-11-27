class_name MatchEndWindow
extends Control
## Ventana de fin de partida del Gun Game, con el estilo Windows retro del
## menú de pausa: ganador, tiempo y tabla de niveles, bajas y muertes.

const UI_SCALE := 2.0

var _window: PanelContainer
var _winner_label: Label
var _time_label: Label
var _table: GridContainer
var _restart_label: Label
var _title: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	theme = RetroTheme.build(11)

	_window = PanelContainer.new()
	_window.scale = Vector2(UI_SCALE, UI_SCALE)
	_window.custom_minimum_size = Vector2(240, 0)
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_window)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	_window.add_child(layout)

	var title_bar := PanelContainer.new()
	title_bar.theme_type_variation = "TitleBar"
	layout.add_child(title_bar)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	_title.text = "Fin de la partida - Gun Game"
	title_bar.add_child(_title)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	var margin := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_child(body)
	layout.add_child(margin)

	_winner_label = Label.new()
	_winner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(_winner_label, UiFonts.TITLE)
	_winner_label.add_theme_font_size_override("font_size", 18)
	body.add_child(_winner_label)
	_time_label = Label.new()
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_time_label)

	var frame := PanelContainer.new()
	frame.theme_type_variation = "Sunken"
	body.add_child(frame)
	_table = GridContainer.new()
	_table.columns = 4
	_table.add_theme_constant_override("h_separation", 14)
	frame.add_child(_table)

	body.add_child(HSeparator.new())
	_restart_label = Label.new()
	_restart_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_restart_label.add_theme_color_override("font_color", RetroTheme.TEXT_DISABLED)
	body.add_child(_restart_label)
	resized.connect(_center)
	_window.resized.connect(_center)


## Rellena la ventana. `local` es el jugador de esta pantalla ("Tú").
func show_results(mode: GunGameMode, local: Player) -> void:
	var winner_name := "Nadie"
	if mode.winner != null:
		winner_name = _name_of(mode.winner, local)
	elif mode.winner_name != "":
		winner_name = mode.winner_name
	_winner_label.text = "¡Ganaste!" if mode.winner == local and local != null else "Ganador: %s" % winner_name
	_winner_label.remove_theme_color_override("font_color")
	_time_label.text = "Tiempo: %s" % format_time(mode.match_time)
	_title.text = "Fin de la partida - %s" % ("Red vs Blue" if mode.teams else "Gun Game")
	if mode.teams:
		_winner_label.text = team_result(mode.winner_team, Network.my_team())
		if mode.winner_team != GameModes.NO_TEAM:
			_winner_label.add_theme_color_override("font_color", GameModes.team_color(mode.winner_team))
		_time_label.text = "Rojo %d - %d Azul  //  Tiempo: %s" % [mode.get_team_kills(GameModes.RED),
			mode.get_team_kills(GameModes.BLUE), format_time(mode.match_time)]
	if mode.rounds > 1:
		_title.text = "Fin de la partida - 1v1" if mode.match_over else "Fin de la ronda %d - 1v1" % mode.round_number
		_winner_label.text = round_result(mode.winner_id, Network.my_id(), mode.winner_name, mode.match_over)
		_time_label.text = "Rondas: %s  //  Tiempo: %s" % [rounds_line(mode), format_time(mode.match_time)]
	for child in _table.get_children():
		child.queue_free()
	for header in ["Jugador", "Equipo" if mode.teams else "Nivel", "Bajas", "Muertes"]:
		_cell(header, true)
	for row: Dictionary in mode.get_scoreboard():
		# En pantalla dividida las dos filas son de este PC: "Tú" solo la de esta mitad.
		var mine: bool = row.node == local if row.has("node") and local != null else row.me
		var color: Color = GameModes.team_color(row.get("team", 0)) if mode.teams else Color.TRANSPARENT
		_cell("Tú" if mine else row.name, false, color)
		_cell(GameModes.team_name(row.get("team", 0)).capitalize() if mode.teams else str(row.level + 1), false, color)
		_cell(str(row.total_kills), false)
		_cell(str(row.deaths), false)
	_center.call_deferred()


## Resultado de una ronda o de la partida en el 1v1, visto desde `me`.
static func round_result(winner_peer: int, me: int, winner_name: String, over: bool) -> String:
	if winner_peer == 0:
		return "Ronda sin ganador"
	if over:
		return "¡Ganaste el duelo!" if winner_peer == me else "Ganó el duelo: %s" % winner_name
	return "¡Ganaste la ronda!" if winner_peer == me else "Ronda para %s" % winner_name


## "Tú 2 - 1 Rival" con las rondas de cada jugador.
static func rounds_line(mode: GunGameMode) -> String:
	var parts := PackedStringArray()
	var ids: Array = Network.players.keys()
	ids.sort()
	for id: int in ids:
		parts.append("%s %d" % ["Tú" if id == Network.my_id() else Network.player_name(id), mode.get_round_wins(id)])
	return " - ".join(parts)


## Título de la ventana en Red vs Blue, visto desde ese equipo.
static func team_result(winner_team: int, my_team: int) -> String:
	if winner_team == GameModes.NO_TEAM:
		return "Empate"
	if winner_team == my_team:
		return "¡Ganó tu equipo!"
	return "Ganó el equipo %s" % GameModes.team_name(winner_team)


func update_restart(seconds: float) -> void:
	var mode := get_tree().get_first_node_in_group(&"game_mode") if is_inside_tree() else null
	if mode != null and mode.rounds > 1 and not mode.match_over:
		_restart_label.text = "Siguiente ronda en %d s" % ceili(seconds)
	elif Network.state == Network.State.CONNECTED:
		_restart_label.text = "Nueva partida en %d s  //  la empieza el host" % ceili(seconds)
	else:
		_restart_label.text = "Nueva partida en %d s  //  F3 para salir" % ceili(seconds)


static func format_time(seconds: float) -> String:
	var total := int(seconds)
	return "%02d:%02d" % [total / 60, total % 60]


func _name_of(player: Player, local: Player) -> String:
	return "Tú" if player == local else GunGameMode.display_name(player)


func _cell(text: String, header: bool, color := Color.TRANSPARENT) -> void:
	var label := Label.new()
	label.text = text
	if header:
		label.add_theme_color_override("font_color", RetroTheme.TITLE_BLUE)
	elif color.a > 0.0:
		# Sobre la ventana gris clara, el color del equipo un poco más oscuro.
		label.add_theme_color_override("font_color", color.darkened(0.25))
	_table.add_child(label)


func _center() -> void:
	var screen := get_viewport_rect().size
	_window.position = ((screen - _window.size * UI_SCALE) / 2.0).round()


func _process(_delta: float) -> void:
	if visible:
		_center()
