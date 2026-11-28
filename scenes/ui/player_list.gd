class_name PlayerList
extends PanelContainer
## Lista de jugadores al mantener Tab: nombre y ping de cada uno (D-030).
## Durante un Gun Game también el nivel y las bajas, ordenados por nivel.

const ROW_COLOR := Color(0.96, 0.94, 0.88)
const ME_COLOR := Color(1.0, 0.85, 0.2)
const ACCENT := Color(0.95, 0.2, 0.2)

var _grid: GridContainer
var _title: Label
var _shown_key := ""


func _ready() -> void:
	name = "PlayerList"
	visible = false
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -260
	offset_right = 260
	offset_top = 90
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.04, 0.05, 0.85)
	style.border_color = ACCENT
	style.border_width_top = 3
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 14
	add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	_title = Label.new()
	UiFonts.apply(_title, UiFonts.TITLE)
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", ROW_COLOR)
	box.add_child(_title)
	_grid = GridContainer.new()
	_grid.name = "Rows"
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 24)
	_grid.add_theme_constant_override("v_separation", 4)
	box.add_child(_grid)


func _process(_delta: float) -> void:
	var want := Input.is_action_pressed("player_list") and not Settings.menu_open
	if want != visible:
		visible = want
	if visible:
		refresh()


## Vuelve a llenar la lista si cambió algo.
func refresh() -> void:
	var rows := rows_data()
	var key := str(rows)
	if key == _shown_key:
		return
	_shown_key = key
	_title.text = "JUGADORES  (%d)  //  %s" % [rows.size(), GameModes.display_name(Network.mode_id).to_upper()]
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var with_game: bool = not rows.is_empty() and rows[0].has("level")
	var with_teams: bool = not rows.is_empty() and rows[0].get("team", 0) != GameModes.NO_TEAM
	_grid.columns = 2 + (2 if with_game or with_teams else 0)
	_add_cell("NOMBRE", ACCENT, true)
	if with_teams:
		_add_cell("EQUIPO", ACCENT, true)
		_add_cell("BAJAS", ACCENT, true)
	elif with_game:
		_add_cell("NIVEL", ACCENT, true)
		_add_cell("BAJAS", ACCENT, true)
	_add_cell("PING", ACCENT, true)
	for row: Dictionary in rows:
		var color := ME_COLOR if row.me else ROW_COLOR
		_add_cell(row.name + ("  (host)" if row.host else ""), color, false)
		if with_teams:
			_add_cell(GameModes.team_name(row.team).to_upper(), GameModes.team_color(row.team), false)
			_add_cell(str(row.get("kills", 0)), color, false)
		elif with_game:
			_add_cell(str(row.level + 1), color, false)
			_add_cell(str(row.kills), color, false)
		_add_cell(row.ping, color, false)


## Filas como diccionarios {name, ping, me, host}, ordenadas: host primero.
func rows_data() -> Array:
	var rows := []
	if not Network.is_online():
		rows.append({"name": Settings.player_name, "ping": "—", "me": true, "host": false})
		# Practicar con bots (D-043).
		var bots: Array = get_tree().get_nodes_in_group(&"bot") if is_inside_tree() else []
		for bot: Node in bots:
			rows.append({"name": str(bot.get_meta(&"display_name", bot.name)), "ping": "BOT", "me": false, "host": false})
		return rows
	var me := Network.my_id()
	var ids: Array = Network.players.keys()
	ids.sort()
	for id: int in ids:
		rows.append({
			"id": id,
			"name": Network.player_name(id),
			"ping": "BOT" if Network.is_bot(id) else ("—" if id == 1 else "%d ms" % Network.ping_of(id)),
			"me": id == me,
			"host": id == 1,
			"team": Network.team_of(id),
		})
	# Con un Gun Game en curso se suman nivel y bajas, y se ordena por nivel.
	var mode := get_tree().get_first_node_in_group(&"game_mode") if is_inside_tree() else null
	if mode != null and mode.active:
		var board := {}
		for entry: Dictionary in mode.get_scoreboard():
			board[entry.id] = entry
		for row: Dictionary in rows:
			var entry: Dictionary = board.get(row.id, {})
			row["level"] = entry.get("level", 0)
			row["kills"] = entry.get("total_kills", 0)
		if mode.teams:
			rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return a.team < b.team or (a.team == b.team and a.kills > b.kills))
		else:
			rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return a.level > b.level or (a.level == b.level and a.kills > b.kills))
	elif rows.any(func(row: Dictionary) -> bool: return row.team != GameModes.NO_TEAM):
		# Sin partida, por equipos se ve igual quién está en cada uno.
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.team < b.team or (a.team == b.team and a.id < b.id))
	return rows


func _add_cell(text: String, color: Color, header: bool) -> void:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiFonts.apply(label, UiFonts.HUD_BOLD if header else UiFonts.HUD)
	label.add_theme_font_size_override("font_size", 15 if header else 19)
	label.add_theme_color_override("font_color", color)
	if not header and _grid.get_child_count() % _grid.columns == 0:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_child(label)
