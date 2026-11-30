extends CharacterBody3D
## Otro jugador conectado, visto desde este PC. Cada jugador manda su propio
## estado (posición, mirada, velocidad, si está agachado, en el suelo o muerto)
## unas 20 veces por segundo, y aquí se dibuja un poco atrasado en el tiempo
## para poder interpolar entre dos estados y que se mueva suave (D-029).

## Cuánto se atrasa el dibujo respecto a lo recibido, en segundos.
const INTERPOLATION_DELAY := 0.1
## Más de esta distancia entre dos estados es un salto (reaparecer): no se interpola.
const TELEPORT_DISTANCE := 4.0
const MAX_SNAPSHOTS := 30
const STAND_HEIGHT := 1.37
const CROUCH_HEIGHT := 0.69

const FLAG_CROUCH := 1
const FLAG_ON_FLOOR := 2
const FLAG_DEAD := 4

var peer_id := 0
var player_name := ""
var is_dead := false
var is_crouching := false
## Mirada vertical (radianes); servirá para apuntar el arma en tercera persona.
var pitch := 0.0

## Estados recibidos: [hora local, posición, yaw, pitch, velocidad, banderas].
var _snapshots: Array = []
## Metros andados desde el último paso que sonó (los pasos se calculan aquí,
## con la velocidad que llega, como en Player).
var _step_distance := 0.0
var _on_floor := true
var _fall_speed := 0.0

@onready var body: Node3D = $Body
@onready var _collider: CollisionShape3D = $Collider
@onready var _name_tag: Label3D = $NameTag
## Vida "espejo": no recibe daño aquí (lo decide el host), solo refleja si está
## vivo o muerto para el marcador, el Gun Game y los logros.
@onready var health: Health = $Health


func setup(id: int, display_name: String) -> void:
	peer_id = id
	player_name = display_name
	name = "Remote%d" % id
	set_meta(&"display_name", display_name)
	if is_node_ready():
		_name_tag.text = display_name


## Polera y color del nombre según el equipo (GameModes.NO_TEAM, RED o BLUE).
func set_team(team: int) -> void:
	if not is_node_ready():
		await ready
	body.set_team(team)
	_name_tag.modulate = GameModes.team_color(team) if team != GameModes.NO_TEAM else Color.WHITE


func _ready() -> void:
	_name_tag.text = player_name
	(_collider.shape as CylinderShape3D).height = STAND_HEIGHT


## Llega un estado nuevo de este jugador.
func push_state(pos: Vector3, yaw: float, look_pitch: float, vel: Vector3, flags: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _snapshots.is_empty():
		global_position = pos
		body.rotation.y = yaw
	_snapshots.append([now, pos, yaw, look_pitch, vel, flags])
	while _snapshots.size() > MAX_SNAPSHOTS:
		_snapshots.pop_front()


func _process(delta: float) -> void:
	if _snapshots.is_empty():
		return
	var render_time := Time.get_ticks_msec() / 1000.0 - INTERPOLATION_DELAY
	var older: Array = _snapshots[0]
	var newer: Array = _snapshots[-1]
	for i in range(_snapshots.size() - 1, -1, -1):
		if _snapshots[i][0] <= render_time:
			older = _snapshots[i]
			newer = _snapshots[mini(i + 1, _snapshots.size() - 1)]
			break
	var span: float = newer[0] - older[0]
	var t := clampf((render_time - older[0]) / span, 0.0, 1.0) if span > 0.0 else 1.0
	var from: Vector3 = older[1]
	var to: Vector3 = newer[1]
	if from.distance_to(to) > TELEPORT_DISTANCE:
		t = 1.0
	global_position = from.lerp(to, t)
	body.rotation.y = lerp_angle(older[2], newer[2], t)
	pitch = lerpf(older[3], newer[3], t)
	var vel := (older[4] as Vector3).lerp(newer[4], t)
	_apply_flags(newer[5], vel)
	_update_footsteps(vel, delta)


## Pasos de otro jugador (D-046): suenan donde está, cada Player.STEP_LENGTH
## metros en el suelo. Agachado no suenan, igual que los propios.
func _update_footsteps(vel: Vector3, delta: float) -> void:
	var speed := Vector2(vel.x, vel.z).length()
	if is_dead or not _on_floor or is_crouching or speed < Player.STEP_MIN_SPEED:
		_step_distance = minf(_step_distance, Player.STEP_LENGTH * 0.5)
		return
	_step_distance += speed * delta
	if _step_distance >= Player.STEP_LENGTH:
		_step_distance -= Player.STEP_LENGTH
		Sfx.play_at(self, Sfx.pick("step", 4), global_position, -8.0 if speed <= 4.1 else -4.0, 0.08)


func _apply_flags(flags: int, vel: Vector3) -> void:
	var dead := flags & FLAG_DEAD != 0
	var crouching := flags & FLAG_CROUCH != 0
	if crouching != is_crouching:
		is_crouching = crouching
		var height := CROUCH_HEIGHT if crouching else STAND_HEIGHT
		(_collider.shape as CylinderShape3D).height = height
		_collider.position.y = height * 0.5
	var on_floor := flags & FLAG_ON_FLOOR != 0
	# Al aterrizar de un salto suena como el propio.
	if not on_floor:
		_fall_speed = maxf(_fall_speed, -vel.y)
	elif not _on_floor:
		if not dead and _fall_speed > Player.LAND_SOUND_SPEED:
			Sfx.play_at(self, "land", global_position, -6.0)
			_step_distance = 0.0
		_fall_speed = 0.0
	_on_floor = on_floor
	if dead and not is_dead:
		Sfx.play_at(self, Sfx.pick("death", 2), global_position)
		is_dead = true
		body.play_death()
		health.health = 0.0
		_collider.disabled = true
		_name_tag.visible = false
	elif not dead and is_dead:
		is_dead = false
		body.reset()
		health.health = health.max_health
		_collider.disabled = false
		_name_tag.visible = true
	body.update_motion(vel, flags & FLAG_ON_FLOOR != 0, crouching)


## Banderas del estado de un jugador local, para mandarlas por la red.
static func flags_for(crouching: bool, on_floor: bool, dead: bool) -> int:
	return (FLAG_CROUCH if crouching else 0) | (FLAG_ON_FLOOR if on_floor else 0) | (FLAG_DEAD if dead else 0)
