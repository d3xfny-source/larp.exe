extends SceneTree
## Mide FPS y tiempos de un mapa: quieto, caminando y disparando en ráfaga con
## la AKM. Sirve para encontrar caídas de FPS como la de los agujeros de bala
## en las formas CSG (D-041). "phys" es el tiempo de física por cuadro.
##
## Uso: godot --headless --script tools/bench/medir_fps.gd [-- res://scenes/maps/gg_india.tscn] [--bots N]
## (sin --headless también mide el dibujo, con la ventana abierta).
var _map := "res://scenes/maps/gg_azotea.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _measure(label: String, seconds: float) -> void:
	var frames := 0
	var start := Time.get_ticks_usec()
	var proc := 0.0
	var phys := 0.0
	var worst := 0.0
	var last := start
	while Time.get_ticks_usec() - start < seconds * 1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		frames += 1
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var total := (Time.get_ticks_usec() - start) / 1e6
	print("%-28s fps %.1f  proc %.2f ms  phys %.2f ms  peor %.1f ms  draws %d  objs %d  nodos %d" % [label, frames / total, proc / frames * 1000, phys / frames * 1000, worst,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].begins_with("res://"):
		_map = args[0]
	# Con bots (D-043), para ver cuánto cuestan.
	var bots_at := args.find("--bots")
	load("res://scripts/game/bot_manager.gd").practice_override = int(args[bots_at + 1]) if bots_at >= 0 and bots_at + 1 < args.size() else 0
	change_scene_to_file(_map)
	for i in 30:
		await process_frame
	var player: Node = get_first_node_in_group("player")
	var lo: Array[WeaponData] = [load("res://data/weapons/akm.tres")]
	player.weapons.set_loadout(lo, 0)
	player.weapons.ammo[&"akm"].mag = 100000
	await create_timer(1.0).timeout
	await _measure("quieto", 3.0)
	Input.action_press("move_forward")
	await _measure("caminando", 3.0)
	Input.action_press("fire")
	await _measure("caminando + disparando", 4.0)
	Input.action_release("move_forward")
	await _measure("quieto + disparando", 3.0)
	Input.action_release("fire")
	await _measure("después", 2.0)
	quit()
