class_name BotBrain
extends RefCounted
## Cerebro de un bot (D-043). Maneja a un Player normal como si fuera una
## persona: decide qué teclas aprieta y hacia dónde mira, y el Player se mueve,
## salta y dispara con las mismas reglas que todos.
##
## - Cada THINK_INTERVAL busca al enemigo visible más cercano (rayo a la vista,
##   sin compañeros de equipo). Se da cuenta de los que tiene delante, de los
##   muy cercanos y de quien le acaba de disparar.
## - Con un enemigo a la vista gira hacia él a velocidad limitada, con un error
##   de puntería que se achica mientras más tiempo lo sigue, y dispara cuando
##   pasó su tiempo de reacción y lo tiene en la mira. Mientras, se mueve de
##   lado. Con el cuchillo corre hacia él.
## - Sin enemigo va por la malla de navegación (BotNav) al último lugar donde
##   vio a alguien o a un punto del mapa al azar. Si se traba, salta y busca otro
##   camino.

## Niveles de los bots (D-046). RANDOM no es un nivel: en las opciones quiere
## decir que cada bot sale con uno al azar.
enum Difficulty { NOOB, NORMAL, PRO, RANDOM }

## Por nivel: segundos de reacción, giro (grados/s), error de puntería (grados),
## cuánto mejora la puntería mientras sigue a alguien ("focus"), cuánto se
## frena a ratos al disparar ("pause") y el margen con el que se anima a
## disparar ("cone", grados).
const PROFILES := {
	Difficulty.NOOB: {"reaction": 0.9, "turn": 130.0, "error": 10.0, "focus": 0.3, "pause": 0.6, "cone": 9.0},
	Difficulty.NORMAL: {"reaction": 0.55, "turn": 230.0, "error": 6.0, "focus": 0.6, "pause": 0.35, "cone": 6.0},
	Difficulty.PRO: {"reaction": 0.32, "turn": 380.0, "error": 3.0, "focus": 1.2, "pause": 0.12, "cone": 4.0},
}
const DIFFICULTY_NAMES := ["Noob", "Normal", "Pro", "Al azar"]
## Lo que se le agrega al nombre del bot para saber su nivel.
const DIFFICULTY_TAGS := ["NOOB", "NORMAL", "PRO"]
const THINK_INTERVAL := 0.25
## Se da cuenta de un enemigo que tiene delante (cono de la vista, en grados) o
## a menos de NOTICE_DISTANCE metros aunque esté detrás.
const VIEW_CONE := 75.0
const NOTICE_DISTANCE := 6.0
const SIGHT_RANGE := 80.0
## Segundos que recuerda dónde vio a alguien por última vez.
const MEMORY_TIME := 5.0
## Cuánto se acerca a cada punto del camino antes de ir al siguiente (m).
const WAYPOINT_REACHED := 0.7
const STUCK_SPEED := 0.6

var player: Player
var difficulty: int = Difficulty.NORMAL
## Enemigo actual (Player o RemotePlayer), o null.
var target: Node3D

var _held := {}
var _taps := {}
var _move := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _think_timer := 0.0
var _seen_time := 0.0
var _target_visible := false
var _last_seen := Vector3.ZERO
var _last_seen_age := INF
var _path := PackedVector3Array()
var _path_index := 0
var _goal := Vector3.ZERO
var _has_goal := false
var _stuck_time := 0.0
var _strafe := 1.0
var _strafe_timer := 0.0
var _aim_error := Vector2.ZERO
var _aim_timer := 0.0
var _fire_toggle := false
var _pause_timer := 0.0
## Quien le disparó hace poco: se da vuelta a buscarlo.
var _attacker: Node3D


func _init(level: int = Difficulty.NORMAL) -> void:
	_rng.randomize()
	difficulty = pick_level(level, _rng)


## Lo llama el Player al entrar al árbol.
func attach(owner: Player) -> void:
	player = owner
	player.health.damaged.connect(_on_damaged)
	player.health.died.connect(_on_died)


## El nivel de un bot: el pedido, o uno al azar con RANDOM (más normales que
## noobs y pros).
static func pick_level(level: int, rng: RandomNumberGenerator) -> int:
	if level >= 0 and level < Difficulty.RANDOM:
		return level
	var roll := rng.randf()
	if roll < 0.3:
		return Difficulty.NOOB
	return Difficulty.NORMAL if roll < 0.75 else Difficulty.PRO


func profile() -> Dictionary:
	return PROFILES[difficulty]


# --- Lo que lee el Player -----------------------------------------------------

func is_held(action: StringName) -> bool:
	return _held.has(action)


func is_tapped(action: StringName) -> bool:
	return _taps.has(action)


func move_vector() -> Vector2:
	return _move


# --- Pensar (un cuadro de física) ---------------------------------------------

func think(delta: float) -> void:
	_held.clear()
	_taps.clear()
	_move = Vector2.ZERO
	if player == null or player.is_dead:
		return
	_last_seen_age += delta
	_think_timer -= delta
	if _think_timer <= 0.0:
		_think_timer = THINK_INTERVAL * _rng.randf_range(0.8, 1.2)
		_pick_target()
	if target != null and not _is_alive(target):
		target = null
		_target_visible = false
	if target != null and _target_visible:
		_last_seen = target.global_position
		_last_seen_age = 0.0
		_seen_time += delta
		_fight(delta)
	else:
		_seen_time = 0.0
		_roam(delta)
	_check_ammo()


func _fight(delta: float) -> void:
	var aim_point := _aim_point(target)
	# El error de puntería cambia de a ratos y se achica al seguirlo más tiempo.
	_aim_timer -= delta
	if _aim_timer <= 0.0:
		_aim_timer = _rng.randf_range(0.3, 0.7)
		var error: float = profile().error / (1.0 + _seen_time * profile().focus)
		_aim_error = Vector2(_rng.randf_range(-error, error), _rng.randf_range(-error, error) * 0.6)
	var wanted := _look_angles(aim_point)
	wanted += Vector2(deg_to_rad(_aim_error.x), deg_to_rad(_aim_error.y))
	var off := _turn_towards(wanted, delta)

	var weapon := player.weapons.current if player.weapons != null else null
	var melee := weapon != null and weapon.is_melee()
	var distance := player.global_position.distance_to(target.global_position)
	# Disparar: pasado el tiempo de reacción y con el enemigo en la mira.
	var cone: float = profile().cone + (player.weapons.get_current_spread() * 0.5 if weapon != null else 0.0)
	var in_range := distance <= (weapon.melee_range + 0.3 if melee else weapon.max_range * 0.9) if weapon != null else false
	_pause_timer -= delta
	if _seen_time >= profile().reaction and off <= deg_to_rad(cone) and in_range and _pause_timer <= 0.0:
		if weapon.automatic:
			_held[&"fire"] = true
		else:
			_fire_toggle = not _fire_toggle
			if _fire_toggle:
				_held[&"fire"] = true
		if profile().pause > 0.0 and _rng.randf() < profile().pause * delta * 4.0:
			_pause_timer = _rng.randf_range(0.2, 0.5)

	# Moverse: de lado mientras pelea, acercándose si está lejos o con el cuchillo.
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_timer = _rng.randf_range(0.5, 1.4)
		_strafe = -_strafe if _rng.randf() < 0.7 else _strafe
	var to_target := target.global_position - player.global_position
	to_target.y = 0.0
	var forward := to_target.normalized() if to_target.length() > 0.01 else Vector3.ZERO
	var side := Vector3(-forward.z, 0.0, forward.x) * _strafe
	var wish := side
	if melee:
		wish = forward + side * 0.3
		_held[&"sprint"] = true
	elif distance > 18.0:
		wish = forward * 0.8 + side * 0.6
	elif distance < 4.0:
		wish = -forward * 0.6 + side
	_set_move_world(wish)
	_avoid_getting_stuck(delta, wish)


func _roam(delta: float) -> void:
	# Mira al frente del camino y lo sigue.
	if not _has_goal or _path_index >= _path.size():
		_choose_goal()
	var next := _next_waypoint()
	var to_next := next - player.global_position
	to_next.y = 0.0
	if _has_goal and to_next.length() > 0.05:
		var wanted := _look_angles(next + Vector3(0.0, player.stand_height - player.eye_offset, 0.0))
		# Quien le disparó: gira hacia él aunque no lo vea.
		if _attacker != null and is_instance_valid(_attacker):
			wanted = _look_angles(_aim_point(_attacker))
		else:
			wanted.y = 0.0
		_turn_towards(wanted, delta)
		_set_move_world(to_next.normalized())
		_held[&"sprint"] = true
		_avoid_getting_stuck(delta, to_next)
	else:
		_has_goal = false


## Va al último lugar donde vio a alguien; si no, a un punto al azar del mapa.
func _choose_goal() -> void:
	var nav := BotNav.find(player.get_tree())
	if _last_seen_age < MEMORY_TIME and player.global_position.distance_to(_last_seen) > 2.0:
		_goal = _last_seen
		_last_seen_age = INF
	elif nav != null:
		_goal = nav.random_point(_rng)
	else:
		_goal = player.global_position + Vector3(_rng.randf_range(-10, 10), 0, _rng.randf_range(-10, 10))
	_path = nav.path(player.global_position, _goal) if nav != null else PackedVector3Array([_goal])
	_path_index = 0
	_has_goal = not _path.is_empty()


func _next_waypoint() -> Vector3:
	while _path_index < _path.size():
		var point := _path[_path_index]
		var flat := Vector2(point.x - player.global_position.x, point.z - player.global_position.z)
		if flat.length() > WAYPOINT_REACHED:
			return point
		_path_index += 1
	return player.global_position


## Si quiere moverse y casi no avanza, salta; si sigue trabado, otro camino.
func _avoid_getting_stuck(delta: float, wish: Vector3) -> void:
	if wish.length() < 0.1 or player.get_horizontal_speed() > STUCK_SPEED:
		_stuck_time = maxf(_stuck_time - delta * 2.0, 0.0)
		return
	_stuck_time += delta
	if _stuck_time > 0.5 and player.is_on_floor():
		_taps[&"jump"] = true
	if _stuck_time > 1.5:
		_stuck_time = 0.0
		_has_goal = false
		_strafe = -_strafe


func _check_ammo() -> void:
	var weapons := player.weapons
	if weapons == null or weapons.current == null or weapons.current.is_melee():
		return
	var mag := weapons.get_mag()
	var reserve := weapons.get_reserve()
	if mag <= 0 and reserve == 0:
		_taps[&"weapon_melee"] = true
	elif mag <= 0 or (not _target_visible and mag < weapons.current.magazine / 2 and reserve != 0):
		_taps[&"reload"] = true


# --- Buscar enemigos ----------------------------------------------------------

func _pick_target() -> void:
	var best: Node3D = null
	var best_distance := INF
	var eye := _eye()
	var facing := Basis(Vector3.UP, player.get_yaw()) * Vector3.FORWARD
	for node in enemies():
		var point := _aim_point(node)
		var distance := eye.distance_to(point)
		if distance > SIGHT_RANGE:
			continue
		var dir := (point - eye).normalized()
		var noticed := node == target or node == _attacker or distance < NOTICE_DISTANCE \
				or Vector2(dir.x, dir.z).normalized().dot(Vector2(facing.x, facing.z)) > cos(deg_to_rad(VIEW_CONE))
		if not noticed or not _can_see(node, eye, point):
			continue
		# Prefiere seguir al que ya tiene en la mira.
		if node == target:
			distance *= 0.7
		if distance < best_distance:
			best_distance = distance
			best = node
	if best != target:
		_seen_time = 0.0
	target = best
	_target_visible = best != null
	if best != null and best == _attacker:
		_attacker = null


## Todos los enemigos vivos: jugadores de este PC, otros bots y jugadores en red,
## menos él mismo y los de su equipo.
func enemies() -> Array[Node3D]:
	var result: Array[Node3D] = []
	var tree := player.get_tree()
	for group in [&"player", &"bot", &"remote_player"]:
		for node in tree.get_nodes_in_group(group):
			if node == player or not node is Node3D or not _is_alive(node):
				continue
			if _same_team(node):
				continue
			result.append(node)
	return result


func _same_team(node: Node) -> bool:
	if not Network.is_online():
		return false
	var other_id := 0
	if node is Player:
		other_id = (node as Player).network_id()
	elif node.get("peer_id") != null:
		other_id = int(node.peer_id)
	return Network.same_team(player.network_id(), other_id)


func _can_see(node: Node3D, eye: Vector3, point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(eye, point)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == node


func _is_alive(node: Node) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and not node.get("is_dead")


## A dónde apunta: al pecho (y más a la cabeza el pro).
func _aim_point(node: Node3D) -> Vector3:
	var crouching: bool = node.get("is_crouching") == true
	var height := 0.5 if crouching else 1.0
	if difficulty == Difficulty.PRO:
		height += 0.12
	return node.global_position + Vector3(0.0, height, 0.0)


func _eye() -> Vector3:
	var camera := player.get_camera()
	return camera.global_position if camera != null else player.global_position + Vector3.UP * 1.2


# --- Mirar y moverse ----------------------------------------------------------

## Giro y mirada vertical (radianes) para mirar a un punto.
func _look_angles(point: Vector3) -> Vector2:
	var dir := point - _eye()
	var flat := Vector2(dir.x, dir.z).length()
	return Vector2(atan2(-dir.x, -dir.z), atan2(dir.y, maxf(flat, 0.001)))


## Gira hacia esos ángulos sin pasar de su velocidad de giro. Devuelve cuánto
## le falta (radianes).
func _turn_towards(wanted: Vector2, delta: float) -> float:
	var step := deg_to_rad(profile().turn) * delta
	var yaw := player.get_yaw()
	var pitch := player.get_pitch()
	var dyaw := wrapf(wanted.x - yaw, -PI, PI)
	var dpitch := wanted.y - pitch
	yaw += clampf(dyaw, -step, step)
	pitch += clampf(dpitch, -step, step)
	player.set_look(yaw, pitch)
	return Vector2(wrapf(wanted.x - yaw, -PI, PI), wanted.y - pitch).length()


## Moverse en una dirección del mundo, sin importar hacia dónde mira.
func _set_move_world(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		_move = Vector2.ZERO
		return
	var local := Basis(Vector3.UP, player.get_yaw()).inverse() * dir.normalized()
	_move = Vector2(local.x, local.z)


func _on_damaged(_amount: float, info: DamageInfo) -> void:
	if info != null and info.attacker is Node3D and info.attacker != player and _is_alive(info.attacker):
		_attacker = info.attacker as Node3D
		_think_timer = minf(_think_timer, 0.05)


func _on_died(_info: DamageInfo) -> void:
	target = null
	_attacker = null
	_target_visible = false
	_has_goal = false
	_seen_time = 0.0
