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
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = "Fin de la partida - Gun Game"
	title_bar.add_child(title)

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
	var winner_name := "Nadie" if mode.winner == null else _name_of(mode.winner, local)
	_winner_label.text = "¡Ganaste!" if mode.winner == local else "Ganador: %s" % winner_name
	_time_label.text = "Tiempo: %s" % format_time(mode.match_time)
	for child in _table.get_children():
		child.queue_free()
	for header in ["Jugador", "Nivel", "Bajas", "Muertes"]:
		_cell(header, true)
	var players := mode.get_players()
	players.sort_custom(func(a: Player, b: Player) -> bool: return mode.get_level(a) > mode.get_level(b))
	for player in players:
		_cell(_name_of(player, local), false)
		_cell(str(mode.get_level(player) + 1), false)
		_cell(str(mode.get_total_kills(player)), false)
		_cell(str(mode.get_deaths(player)), false)
	_center.call_deferred()


func update_restart(seconds: float) -> void:
	_restart_label.text = "Nueva partida en %d s  //  F3 para salir" % ceili(seconds)


static func format_time(seconds: float) -> String:
	var total := int(seconds)
	return "%02d:%02d" % [total / 60, total % 60]


func _name_of(player: Player, local: Player) -> String:
	return "Tú" if player == local else player.name


func _cell(text: String, header: bool) -> void:
	var label := Label.new()
	label.text = text
	if header:
		label.add_theme_color_override("font_color", RetroTheme.TITLE_BLUE)
	_table.add_child(label)


func _center() -> void:
	var screen := get_viewport_rect().size
	_window.position = ((screen - _window.size * UI_SCALE) / 2.0).round()


func _process(_delta: float) -> void:
	if visible:
		_center()
