extends Node
## Puente de trucos (D-044). Deja que el programa externo TRAMPAS.EXE (carpeta
## `trucos/`) controle trucos en este PC para divertirse con los amigos.
##
## Está apagado: solo se enciende si el juego se abre con `-- --trucos` (el
## programa externo tiene un botón que lo abre así). Encendido, escucha en
## 127.0.0.1 (solo este PC) y habla con líneas de JSON. Nada de esto aparece
## en los menús del juego.
##
## Los trucos solo cambian lo que pasa en el PC del tramposo: el host sigue
## decidiendo los impactos, la vida y las bajas. Mientras haya algún truco
## activo los logros no cuentan.

signal settings_changed

const FLAG := "--trucos"
const PORT := 27961
## Primera línea que manda el cliente; el juego la devuelve. Sin ella se corta
## la conexión (así un navegador u otro programa no puede mover nada).
const HELLO := "LARP-TRUCOS 1"
const STATE_INTERVAL := 1.0
## Cada cuánto se manda el radar a quien lo pidió (segundos).
const RADAR_INTERVAL := 0.1
## Versión de las órdenes (el saludo no cambia, así el menú viejo sigue sirviendo).
const PROTOCOL := 2
const SCAN_INTERVAL := 0.25
const MAX_LINE := 4096

## Valores en reposo (todo apagado). Los tipos se respetan al recibir cambios.
const DEFAULTS := {
	"wallhack": false,
	"aimbot": false,
	"aim_always": false,
	"aim_head": true,
	"aim_fov": 70.0,
	"aim_smooth": 0.0,
	"triggerbot": false,
	"no_reload": false,
	"no_recoil": false,
	"rapid_fire": false,
	"god": false,
	"bhop": false,
	"speed": 1.0,
	"jump": 1.0,
	"gravity": 1.0,
	# Avanzados (D-045)
	"aim_target": 0.0,
	"aim_humanize": 0.0,
	"spinbot": false,
	"spin_speed": 720.0,
	"anti_aim": false,
	"auto_bhop": false,
	"air_jump": false,
	"no_fall_damage": false,
	"noclip_speed": 1.0,
}
## Mínimo y máximo de los valores con número.
const LIMITS := {
	"aim_fov": Vector2(5.0, 360.0),
	"aim_smooth": Vector2(0.0, 0.98),
	"speed": Vector2(0.25, 6.0),
	"jump": Vector2(0.25, 6.0),
	"gravity": Vector2(0.05, 3.0),
	"aim_target": Vector2(0.0, 1.0),
	"aim_humanize": Vector2(0.0, 1.0),
	"spin_speed": Vector2(60.0, 3000.0),
	"noclip_speed": Vector2(0.25, 6.0),
}
## Cuántas veces más rápido es el tiempo entre disparos con `rapid_fire`.
const RAPID_FIRE_INTERVAL := 0.15
## Alturas del punto de mira sobre los pies: [de pie, agachado].
const HEAD_HEIGHT := [1.22, 0.56]
const CHEST_HEIGHT := [0.84, 0.4]
const AIM_RANGE := 150.0
const WALL_COLOR_ENEMY := Color(1.0, 0.15, 0.1, 0.6)
const WALL_COLOR_RED := Color(1.0, 0.1, 0.1, 0.6)
const WALL_COLOR_BLUE := Color(0.2, 0.45, 1.0, 0.6)

var settings: Dictionary = DEFAULTS.duplicate()
## Verdadero si el puente está escuchando (juego abierto con --trucos).
var enabled := false

var _server: TCPServer
var _client: StreamPeerTCP
var _buffer := ""
var _greeted := false
var _state_timer := 0.0
var _scan_timer := 0.0
var _marked := {}  # id de nodo -> {mesh: material_overlay anterior}
var _wall_material: StandardMaterial3D
var _god_forced := false
var _spin_angle := 0.0
var _radar := false
var _radar_timer := 0.0
## Enemigo al que el aimbot apunta primero (clave de `key_of`); "" = ninguno.
var _lock_key := ""
var _aim_key := ""
var _aim_hold := 0.0


func _ready() -> void:
	if OS.get_cmdline_user_args().has(FLAG):
		start()


## Empieza a escuchar. Devuelve verdadero si lo logró.
func start(port := PORT) -> bool:
	stop()
	_server = TCPServer.new()
	if _server.listen(port, "127.0.0.1") != OK:
		_server = null
		push_warning("Trucos: no pude abrir el puerto %d." % port)
		return false
	enabled = true
	return true


func stop() -> void:
	_clear_wallhack()
	_release_god()
	if _client != null:
		_client.disconnect_from_host()
		_client = null
	if _server != null:
		_server.stop()
		_server = null
	enabled = false
	_radar = false
	_lock_key = ""
	settings = DEFAULTS.duplicate()
	_buffer = ""
	_greeted = false


## Verdadero si hay algún truco puesto (los logros no cuentan).
func cheating() -> bool:
	if not enabled:
		return false
	for key: String in DEFAULTS:
		if settings[key] != DEFAULTS[key] and not _is_tuning(key):
			return true
	return false


## `aim_head`, `aim_fov` y `aim_smooth` solo afinan el aimbot: por sí solos no hacen trampa.
static func _is_tuning(key: String) -> bool:
	return key in ["aim_head", "aim_fov", "aim_smooth", "aim_always", "aim_target", "aim_humanize", "spin_speed", "noclip_speed"]


# --- Lo que consultan el jugador y las armas ---------------------------------

## Verdadero si los trucos valen para este jugador (el humano de este PC).
func applies_to(player: Node) -> bool:
	return enabled and player != null and player.get("brain") == null


func speed_factor(player: Node) -> float:
	return float(settings.speed) if applies_to(player) else 1.0


func jump_factor(player: Node) -> float:
	return float(settings.jump) if applies_to(player) else 1.0


func gravity_factor(player: Node) -> float:
	return float(settings.gravity) if applies_to(player) else 1.0


func allows_bunnyhop(player: Node) -> bool:
	return applies_to(player) and bool(settings.bhop)


func infinite_ammo(player: Node) -> bool:
	return applies_to(player) and bool(settings.no_reload)


func no_recoil(player: Node) -> bool:
	return applies_to(player) and bool(settings.no_recoil)


func rapid_fire(player: Node) -> bool:
	return applies_to(player) and bool(settings.rapid_fire)


func auto_jump(player: Node) -> bool:
	return applies_to(player) and bool(settings.auto_bhop)


func air_jump(player: Node) -> bool:
	return applies_to(player) and bool(settings.air_jump)


func no_fall_damage(player: Node) -> bool:
	return applies_to(player) and bool(settings.no_fall_damage)


func noclip_factor(player: Node) -> float:
	return float(settings.noclip_speed) if applies_to(player) else 1.0


## Hacia dónde dicen los demás que miras (spinbot: gira sin parar).
func sent_yaw(player: Node, yaw: float) -> float:
	if applies_to(player) and bool(settings.spinbot):
		return wrapf(_spin_angle, -PI, PI)
	return yaw


## Cuánto dicen los demás que miras arriba o abajo (anti-aim: salta de un extremo al otro).
func sent_pitch(player: Node, pitch: float) -> float:
	if applies_to(player) and bool(settings.anti_aim):
		return deg_to_rad(89.0) * (1.0 if (Time.get_ticks_msec() / 150) % 2 == 0 else -1.0)
	return pitch


## Segundos entre disparos: el del arma, o mucho menos con `rapid_fire`.
func fire_interval(player: Node, normal: float) -> float:
	return minf(normal, RAPID_FIRE_INTERVAL) if rapid_fire(player) else normal


# --- Cambios y órdenes ---------------------------------------------------------

## Cambia opciones. Ignora los nombres que no existen y ajusta los números a su
## rango. Devuelve las claves que cambiaron.
func apply_settings(changes: Dictionary) -> Array[String]:
	var changed: Array[String] = []
	for key: String in changes:
		if not DEFAULTS.has(key):
			continue
		var value: Variant = _coerce(key, changes[key])
		if value != null and value != settings[key]:
			settings[key] = value
			changed.append(key)
	if not changed.is_empty():
		if not bool(settings.wallhack):
			_clear_wallhack()
		if not bool(settings.god):
			_release_god()
		settings_changed.emit()
	return changed


func _coerce(key: String, value: Variant) -> Variant:
	if DEFAULTS[key] is bool:
		return bool(value) if value is bool or value is int or value is float else null
	if not (value is float or value is int):
		return null
	var range: Vector2 = LIMITS.get(key, Vector2(-1e9, 1e9))
	return clampf(float(value), range.x, range.y)


## Atiende una orden ya leída. Devuelve la respuesta para el programa externo.
func handle_command(message: Dictionary) -> Dictionary:
	var reply := {"ok": true}
	if message.has("set") and message.set is Dictionary:
		apply_settings(message.set)
	if message.get("reset", false):
		apply_settings(DEFAULTS)
	if message.has("subscribe"):
		_radar = str(message["subscribe"]) == "radar" or message["subscribe"] == true
	if message.has("do"):
		var args: Variant = message.get("args", {})
		reply.ok = run_action(str(message["do"]), args if args is Dictionary else {})
	reply["state"] = state()
	return reply


## Acciones de una sola vez. Devuelve falso si no se pudo (sin jugador, sin enemigos…).
func run_action(action: String, args := {}) -> bool:
	var player := local_player()
	if action == "lock":
		_lock_key = str(args.get("key", ""))
		return true
	if action == "say":
		return Network.send_chat(str(args.get("text", "")))
	if player == null:
		return false
	match action:
		"teleport_to":
			var target := node_for_key(str(args.get("key", "")))
			if target == null or target == player:
				return false
			var back := player.global_position - target.global_position
			back.y = 0.0
			back = back.normalized() if back.length() > 0.1 else Vector3.BACK
			player.global_position = target.global_position + back * 1.2 + Vector3.UP * 0.1
			player.velocity = Vector3.ZERO
		"refill":
			player.weapons.refill_all()
		"heal":
			if player.is_dead:
				return false
			player.health.health = player.health.max_health
		"noclip":
			player.set_noclip(not player.noclip)
		"teleport":
			var enemy := _nearest_enemy(player)
			if enemy == null:
				return false
			# Aparece pegado a la víctima, del lado desde donde venía.
			var away := player.global_position - enemy.global_position
			away.y = 0.0
			away = away.normalized() if away.length() > 0.1 else Vector3.BACK
			player.global_position = enemy.global_position + away * 1.2 + Vector3.UP * 0.1
			player.velocity = Vector3.ZERO
		_:
			return false
	return true


## Lo que ve el programa externo.
func state() -> Dictionary:
	var player := local_player()
	var weapon := ""
	if player != null and player.weapons != null and player.weapons.current != null:
		weapon = player.weapons.current.display_name
	return {
		"settings": settings,
		"proto": PROTOCOL,
		"in_game": player != null,
		"lock": _lock_key,
		"enemies": _enemies(player).size() if player != null else 0,
		"weapon": weapon,
		"cheating": cheating(),
	}


# --- Conexión ------------------------------------------------------------------

func _process(delta: float) -> void:
	if not enabled:
		return
	_poll_connection(delta)
	if bool(settings.wallhack):
		_scan_timer -= delta
		if _scan_timer <= 0.0:
			_scan_timer = SCAN_INTERVAL
			_update_wallhack()
	if bool(settings.aimbot):
		_aimbot(delta)
	if bool(settings.god):
		_hold_god()
	if bool(settings.spinbot):
		_spin_angle += deg_to_rad(float(settings.spin_speed)) * delta


func _physics_process(_delta: float) -> void:
	if enabled and bool(settings.triggerbot):
		_triggerbot()


func _poll_connection(delta: float) -> void:
	if _server != null and _server.is_connection_available():
		if _client != null:
			_client.disconnect_from_host()
		_client = _server.take_connection()
		_buffer = ""
		_greeted = false
	if _client == null:
		return
	_client.poll()
	if _client.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		if _client.get_status() == StreamPeerTCP.STATUS_ERROR or _client.get_status() == StreamPeerTCP.STATUS_NONE:
			_client = null
		return
	var available := _client.get_available_bytes()
	if available > 0:
		_buffer += _client.get_utf8_string(available)
		if _buffer.length() > MAX_LINE and not _buffer.contains("\n"):
			_drop_client()
			return
	while _client != null and _buffer.contains("\n"):
		var cut := _buffer.find("\n")
		var line := _buffer.substr(0, cut).strip_edges()
		_buffer = _buffer.substr(cut + 1)
		_on_line(line)
	_state_timer -= delta
	_radar_timer -= delta
	if _client != null and _greeted and _radar and _radar_timer <= 0.0:
		_radar_timer = RADAR_INTERVAL
		_send(radar())
	if _client != null and _greeted and _state_timer <= 0.0:
		_state_timer = STATE_INTERVAL
		_send({"event": "state", "state": state()})


func _on_line(line: String) -> void:
	if not _greeted:
		if line != HELLO:
			_drop_client()
			return
		_greeted = true
		_client.put_data((HELLO + "\n").to_utf8_buffer())
		_state_timer = 0.0
		return
	if line == "":
		return
	var json := JSON.new()
	if json.parse(line) == OK and json.data is Dictionary:
		_send(handle_command(json.data))


func _send(message: Dictionary) -> void:
	if _client != null and _client.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		_client.put_data((JSON.stringify(message) + "\n").to_utf8_buffer())


func _drop_client() -> void:
	if _client != null:
		_client.disconnect_from_host()
	_client = null
	_buffer = ""
	_greeted = false


# --- Jugadores y enemigos ------------------------------------------------------

## El jugador humano de este PC (sin cerebro de bot).
func local_player() -> Node3D:
	for node in get_tree().get_nodes_in_group(&"player"):
		if node is Node3D and node.get("brain") == null and node.get("weapons") != null:
			return node
	return null


## Enemigos vivos: otros jugadores, bots y jugadores en red, menos los del equipo.
func _enemies(player: Node) -> Array[Node3D]:
	var result: Array[Node3D] = []
	if player == null:
		return result
	var seen := {}
	for group in [&"player", &"bot", &"remote_player"]:
		for node in get_tree().get_nodes_in_group(group):
			if node == player or seen.has(node) or not node is Node3D:
				continue
			seen[node] = true
			if not node.is_inside_tree() or node.get("is_dead") == true:
				continue
			if _same_team(player, node):
				continue
			result.append(node)
	return result


func _same_team(player: Node, node: Node) -> bool:
	if not Network.is_online():
		return false
	return Network.same_team(Network.id_of(player), Network.id_of(node))


func _nearest_enemy(player: Node3D) -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for enemy in _enemies(player):
		var distance := player.global_position.distance_to(enemy.global_position)
		if distance < best_distance:
			best_distance = distance
			best = enemy
	return best


## El punto al que apunta el aimbot en un enemigo: cabeza o pecho.
func aim_point(node: Node3D, head: bool) -> Vector3:
	var crouching: bool = node.get("is_crouching") == true
	var heights: Array = HEAD_HEIGHT if head else CHEST_HEIGHT
	return node.global_position + Vector3(0.0, heights[1] if crouching else heights[0], 0.0)


func _can_see(player: Node3D, eye: Vector3, point: Vector3, node: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(eye, point)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == node


## Ángulos (yaw, pitch en radianes) para mirar desde `eye` a `point`.
static func look_angles(eye: Vector3, point: Vector3) -> Vector2:
	var dir := point - eye
	var flat := Vector2(dir.x, dir.z).length()
	return Vector2(atan2(-dir.x, -dir.z), atan2(dir.y, maxf(flat, 0.001)))



# --- Jugadores para el radar y las órdenes por jugador -------------------------

## Clave estable de un jugador: su id de red, o el del nodo si se juega sin red.
func key_of(node: Node) -> String:
	var id := _net_id(node)
	return str(id) if id != 0 else "n%d" % node.get_instance_id()


## Id de red de un jugador. Un bot sin red no tiene (Player.network_id() le
## daría el del PC).
func _net_id(node: Node) -> int:
	if node.get("brain") != null:
		return int(node.get("net_id"))
	return Network.id_of(node)


func node_for_key(key: String) -> Node3D:
	if key == "":
		return null
	for group in [&"player", &"bot", &"remote_player"]:
		for node in get_tree().get_nodes_in_group(group):
			if node is Node3D and key_of(node) == key:
				return node
	return null


func _display_name(node: Node) -> String:
	var id := _net_id(node)
	if id != 0 and Network.players.has(id):
		return Network.player_name(id)
	return str(node.get_meta(&"display_name", node.name))


## Todos los demás jugadores con lo que se sabe de ellos (la vida solo de los
## que juegan en este PC; de los de red solo si están vivos).
func players_snapshot() -> Array:
	var me := local_player()
	var result: Array = []
	var seen := {}
	for group in [&"player", &"bot", &"remote_player"]:
		for node in get_tree().get_nodes_in_group(group):
			if node == me or seen.has(node) or not node is Node3D:
				continue
			seen[node] = true
			var health: Node = node.get_node_or_null("Health")
			var id := _net_id(node)
			var pos: Vector3 = node.global_position
			var yaw := 0.0
			if node.has_method("get_yaw"):
				yaw = node.get_yaw()
			elif node.get_node_or_null("Body") != null:
				yaw = node.get_node("Body").rotation.y
			result.append({
				"key": key_of(node),
				"name": _display_name(node),
				"team": Network.team_of(id) if Network.is_online() else 0,
				"pos": [pos.x, pos.y, pos.z],
				"yaw": yaw,
				"dead": node.get("is_dead") == true,
				"bot": node.is_in_group(&"bot"),
				"hp": health.health if health != null and not node.is_in_group(&"remote_player") else -1.0,
				"enemy": me != null and not _same_team(me, node),
				"dist": me.global_position.distance_to(pos) if me != null else 0.0,
			})
	return result


## Lo que dibuja el radar del programa externo: yo y los demás.
func radar() -> Dictionary:
	var me := local_player()
	var mine := {}
	if me != null:
		var pos: Vector3 = me.global_position
		mine = {"pos": [pos.x, pos.y, pos.z], "yaw": me.get_yaw(), "dead": me.is_dead, "hp": me.health.health}
	return {"event": "radar", "me": mine, "players": players_snapshot(), "map": get_tree().current_scene.name if get_tree().current_scene != null else ""}

# --- Aimbot y triggerbot -------------------------------------------------------

func _aimbot(delta: float) -> void:
	var player := local_player()
	if player == null or player.is_dead or Settings.menu_open:
		return
	if not bool(settings.aim_always) and not Input.is_action_pressed(player.act(&"fire")):
		_aim_key = ""
		return
	var camera: Camera3D = player.get_camera()
	var eye: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_basis.z
	var half_fov := deg_to_rad(float(settings.aim_fov) * 0.5)
	var by_distance := int(settings.aim_target) == 1
	var best_point := Vector3.ZERO
	var best_score := INF
	var best_key := ""
	for enemy in _enemies(player):
		var point := aim_point(enemy, bool(settings.aim_head))
		var distance := eye.distance_to(point)
		if distance > AIM_RANGE:
			continue
		var angle: float = forward.angle_to((point - eye).normalized())
		var key := key_of(enemy)
		var locked := _lock_key != "" and key == _lock_key
		# El enemigo marcado se persigue aunque esté fuera del campo.
		if angle > half_fov and not locked:
			continue
		if not _can_see(player, eye, point, enemy):
			continue
		var score := -1.0 if locked else (distance if by_distance else angle)
		if score >= best_score:
			continue
		best_score = score
		best_point = point
		best_key = key
	if best_key == "":
		_aim_key = ""
		return
	var humanize := float(settings.aim_humanize)
	if best_key != _aim_key:
		_aim_key = best_key
		_aim_hold = 0.0
	_aim_hold += delta
	# Humanizado: tarda en reaccionar, gira con velocidad limitada y tiembla un poco.
	if _aim_hold < humanize * 0.3:
		return
	var wanted := look_angles(eye, best_point)
	# El retroceso del arma mueve la cámara: se compensa para que la bala vaya al punto.
	var punch: Vector2 = player.get("_punch")
	wanted.x -= deg_to_rad(punch.y)
	wanted.y -= deg_to_rad(punch.x)
	if humanize > 0.0:
		var shake := deg_to_rad(humanize * 1.2)
		wanted += Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	var smooth := float(settings.aim_smooth)
	var follow := 1.0 if smooth <= 0.0 else clampf((1.0 - smooth) * 60.0 * delta, 0.0, 1.0)
	var yaw: float = player.get_yaw()
	var pitch: float = player.get_pitch()
	var step_yaw := wrapf(wanted.x - yaw, -PI, PI) * follow
	var step_pitch := (wanted.y - pitch) * follow
	if humanize > 0.0:
		var limit := deg_to_rad(lerpf(3000.0, 180.0, humanize)) * delta
		step_yaw = clampf(step_yaw, -limit, limit)
		step_pitch = clampf(step_pitch, -limit, limit)
	player.set_look(yaw + step_yaw, pitch + step_pitch)


## Dispara solo cuando la mira ya está sobre un enemigo.
func _triggerbot() -> void:
	var player := local_player()
	if player == null or player.is_dead or Settings.menu_open or player.weapons == null:
		return
	var camera: Camera3D = player.get_camera()
	var origin: Vector3 = camera.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, origin - camera.global_basis.z * AIM_RANGE)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var collider := hit.collider as Node
	if collider != null and _enemies(player).has(collider):
		player.weapons.try_fire()


# --- Wallhack ------------------------------------------------------------------

func _update_wallhack() -> void:
	var player := local_player()
	var targets := {}
	for enemy in _enemies(player):
		targets[enemy.get_instance_id()] = enemy
	for id: int in _marked.keys():
		if not targets.has(id):
			_unmark(id)
	for id: int in targets:
		_mark(targets[id], player)


func _wall_material_for(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.render_priority = 100
	return material


func _team_color(node: Node) -> Color:
	if not Network.is_online():
		return WALL_COLOR_ENEMY
	match Network.team_of(Network.id_of(node)):
		GameModes.RED:
			return WALL_COLOR_RED
		GameModes.BLUE:
			return WALL_COLOR_BLUE
	return WALL_COLOR_ENEMY


func _mark(node: Node3D, _player: Node) -> void:
	var id := node.get_instance_id()
	if _marked.has(id):
		return
	var root: Node = node.get("avatar")
	if root == null:
		root = node.get_node_or_null("Body")
	if root == null:
		root = node
	var material := _wall_material_for(_team_color(node))
	var previous := {}
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		previous[mesh] = mesh.material_overlay
		mesh.material_overlay = material
	var tag: Label3D = node.get("_name_tag")
	var tag_was := false
	if tag != null:
		tag_was = tag.no_depth_test
		tag.no_depth_test = true
	_marked[id] = {"node": node, "meshes": previous, "tag": tag, "tag_was": tag_was}


func _unmark(id: int) -> void:
	var entry: Dictionary = _marked.get(id, {})
	_marked.erase(id)
	for mesh: MeshInstance3D in entry.get("meshes", {}):
		if is_instance_valid(mesh):
			mesh.material_overlay = entry.meshes[mesh]
	var tag: Label3D = entry.get("tag")
	if tag != null and is_instance_valid(tag):
		tag.no_depth_test = entry.tag_was


func _clear_wallhack() -> void:
	for id: int in _marked.keys():
		_unmark(id)


## Cuántos enemigos tienen el contorno puesto (para las pruebas).
func marked_count() -> int:
	return _marked.size()


# --- Modo dios -----------------------------------------------------------------

func _hold_god() -> void:
	var player := local_player()
	if player != null and not player.is_dead:
		player.health.invulnerable = true
		_god_forced = true


func _release_god() -> void:
	if not _god_forced:
		return
	_god_forced = false
	var player := local_player()
	if player != null and not player.is_spawn_protected():
		player.health.invulnerable = false
