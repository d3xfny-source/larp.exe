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
}
## Mínimo y máximo de los valores con número.
const LIMITS := {
	"aim_fov": Vector2(5.0, 360.0),
	"aim_smooth": Vector2(0.0, 0.98),
	"speed": Vector2(0.25, 6.0),
	"jump": Vector2(0.25, 6.0),
	"gravity": Vector2(0.05, 3.0),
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
	return key in ["aim_head", "aim_fov", "aim_smooth", "aim_always"]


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
	if message.has("do"):
		reply.ok = run_action(str(message["do"]))
	reply["state"] = state()
	return reply


## Acciones de una sola vez. Devuelve falso si no se pudo (sin jugador, sin enemigos…).
func run_action(action: String) -> bool:
	var player := local_player()
	if player == null:
		return false
	match action:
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
		"in_game": player != null,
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


# --- Aimbot y triggerbot -------------------------------------------------------

func _aimbot(delta: float) -> void:
	var player := local_player()
	if player == null or player.is_dead or Settings.menu_open:
		return
	if not bool(settings.aim_always) and not Input.is_action_pressed(player.act(&"fire")):
		return
	var camera: Camera3D = player.get_camera()
	var eye: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_basis.z
	var half_fov := deg_to_rad(float(settings.aim_fov) * 0.5)
	var best_point := Vector3.ZERO
	var best_angle := INF
	for enemy in _enemies(player):
		var point := aim_point(enemy, bool(settings.aim_head))
		if eye.distance_to(point) > AIM_RANGE:
			continue
		var angle: float = forward.angle_to((point - eye).normalized())
		if angle > half_fov or angle >= best_angle:
			continue
		if not _can_see(player, eye, point, enemy):
			continue
		best_angle = angle
		best_point = point
	if best_angle == INF:
		return
	var wanted := look_angles(eye, best_point)
	# El retroceso del arma mueve la cámara: se compensa para que la bala vaya al punto.
	var punch: Vector2 = player.get("_punch")
	wanted.x -= deg_to_rad(punch.y)
	wanted.y -= deg_to_rad(punch.x)
	var smooth := float(settings.aim_smooth)
	var follow := 1.0 if smooth <= 0.0 else clampf((1.0 - smooth) * 60.0 * delta, 0.0, 1.0)
	var yaw: float = player.get_yaw()
	var pitch: float = player.get_pitch()
	yaw += wrapf(wanted.x - yaw, -PI, PI) * follow
	pitch += (wanted.y - pitch) * follow
	player.set_look(yaw, pitch)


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
