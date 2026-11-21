class_name KillFeed
extends VBoxContainer
## Registro de bajas arriba a la derecha: "quién [arma] a quién".
## Health avisa a este grupo cada vez que algo muere.

const GROUP := &"kill_feed"
const MAX_ENTRIES := 5
const ENTRY_TIME := 6.0

## El jugador de esta pantalla, para escribir "Tú" y resaltar sus bajas.
var local_player: Node


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -424
	offset_right = -16
	offset_top = 12
	offset_bottom = 12
	alignment = BoxContainer.ALIGNMENT_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)


## Lo llama Health al morir algo (con call_group).
func report_death(victim: Node, info: DamageInfo) -> void:
	var attacker := info.attacker if info != null else null
	var cause := info.cause_name if info != null and info.cause_name != "" else (str(info.cause) if info != null else "")
	var text := ""
	if attacker == null or attacker == victim:
		text = "%s  [%s]" % [_name_of(victim), cause.to_upper()]
	else:
		text = "%s  [%s%s]  %s" % [_name_of(attacker), cause.to_upper(),
			"  CABEZA" if info.zone == &"head" else "", _name_of(victim)]
	var involved := local_player != null and (attacker == local_player or victim == local_player)
	_add_entry(text, involved)


func _add_entry(text: String, highlight: bool) -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.55)
	style.border_color = Color(0.85, 0.15, 0.1) if highlight else Color(0, 0, 0, 0)
	style.set_border_width_all(1 if highlight else 0)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text
	UiFonts.apply(label, UiFonts.HUD)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	panel.add_child(label)
	add_child(panel)
	while get_child_count() > MAX_ENTRIES:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var tween := panel.create_tween()
	tween.tween_interval(ENTRY_TIME)
	tween.tween_property(panel, "modulate:a", 0.0, 0.6)
	tween.tween_callback(panel.queue_free)


func _name_of(node: Node) -> String:
	if node == null:
		return "?"
	if node == local_player:
		return "Tú"
	if node.has_meta(&"display_name"):
		return str(node.get_meta(&"display_name"))
	return node.name
