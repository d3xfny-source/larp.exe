class_name Player
extends CharacterBody3D
## Jugador en primera persona con movimiento al estilo de los shooters de los 2000.
##
## Unidades en metros. Referencia: 1 unidad de mapa clásica ≈ 0.01905 m,
## así que 320 u/s ≈ 6.1 m/s. Todos los valores se pueden ajustar desde el
## Inspector de Godot sin tocar código.

const UNITS_PER_METER := 1.0 / 0.01905
## Metros entre pasos que suenan.
const STEP_LENGTH := 1.7
## Por debajo de esta velocidad (m/s) los pasos no suenan.
const STEP_MIN_SPEED := 1.5
## Velocidad de caída (m/s) a partir de la que suena el aterrizaje.
const LAND_SOUND_SPEED := 4.0
## Dónde va la cámara en tercera persona, respecto a los ojos (atrás y a la derecha).
const THIRD_PERSON_OFFSET := Vector3(0.45, 0.2, 2.4)

@export_group("Velocidades")
## Velocidad al caminar normal (m/s).
@export var walk_speed := 3.6
## Velocidad al correr con Shift (m/s).
@export var sprint_speed := 6.1
## Multiplicador de velocidad agachado.
@export_range(0.1, 1.0) var crouch_speed_factor := 0.333
## Velocidad en modo noclip (m/s).
@export var noclip_speed := 10.0
## Velocidad al subir o bajar escaleras de mano (m/s).
@export var ladder_speed := 3.0
## Tope absoluto de velocidad (m/s).
@export var max_velocity := 66.0

@export_group("Aceleración")
@export var ground_accel := 10.0
@export var air_accel := 10.0
## Cuánto puedes ganar de velocidad en el aire por dirección. Bajo = control
## de aire clásico que permite "strafear" en curvas.
@export var air_speed_cap := 0.57
@export var friction := 4.0
## Por debajo de esta velocidad la fricción frena como si fueras a esta velocidad.
@export var stop_speed := 1.9

@export_group("Salto y gravedad")
@export var gravity := 15.24
## Velocidad inicial del salto. 5.45 m/s ≈ 0.97 m de altura.
@export var jump_velocity := 5.45
## Si está activo, saltar justo al tocar el suelo conserva la velocidad (bunny hop).
## Si no, al saltar la velocidad horizontal se limita a la de correr.
@export var allow_bunnyhop := true
## El bunny hop solo funciona con un arma cuerpo a cuerpo en la mano.
@export var bunnyhop_requires_melee := true
## Lo activa el sistema de armas cuando el arma en mano es cuerpo a cuerpo.
## Se puede marcar a mano en el Inspector para probar el bunny hop.
@export var melee_equipped := false
## Margen para aceptar un salto pulsado un poco antes de tocar el suelo (s).
@export var jump_buffer_time := 0.1

@export_group("Cuerpo")
@export var stand_height := 1.37
@export var crouch_height := 0.69
## Distancia de los ojos a la parte de arriba de la cabeza.
@export var eye_offset := 0.15
## Altura máxima de escalón que se sube caminando.
@export var step_height := 0.34
## Duración de la transición de cámara al agacharse (s).
@export var crouch_transition_time := 0.15
## Impulso máximo por tick al empujar objetos con física.
@export var push_force := 8.0

@export_group("Vida")
## Segundos entre morir y reaparecer.
@export var respawn_delay := 2.5
## Segundos sin recibir daño al reaparecer. Se acaba antes si el jugador dispara.
@export var spawn_protection_time := 2.0
## Daño por caída, como en los shooters de la época.
@export var fall_damage := true
## Velocidad de caída (m/s) a partir de la que hay daño (580 u/s ≈ 11 m/s, unos 4 m).
@export var fall_safe_speed := 11.05
## Velocidad de caída (m/s) que mata de golpe (1024 u/s ≈ 19,5 m/s, unos 12,5 m).
@export var fall_fatal_speed := 19.5

@export_group("Cámara")
## Altura bajo la que el jugador reaparece.
@export var kill_height := -50.0

var is_crouching := false
var noclip := false
var is_dead := false
## Cámara detrás del jugador (F5), para ver el cuerpo y sus animaciones.
var third_person := false
## Multiplicador de velocidad del arma en mano (lo pone WeaponHolder).
var weapon_speed_factor := 1.0
## Última causa de muerte, para el HUD.
var last_death: DamageInfo

var _shape: CylinderShape3D
var _yaw := 0.0
var _pitch := 0.0
var _jump_buffer := 0.0
var _eye_height := 0.0
var _camera_y := 0.0
var _camera_y_ready := false
var _spawn_transform: Transform3D
var _respawn_timer := 0.0
var _protection_timer := 0.0
## Tras soltarse de una escalera con salto, no se vuelve a enganchar enseguida.
var _ladder_cooldown := 0.0
## Golpe de cámara por retroceso (grados: arriba, lado). Vuelve solo a cero.
var _punch := Vector2.ZERO
## Metros andados desde el último paso que sonó.
var _step_distance := 0.0

## Pantalla dividida (D-033): prefijo de sus acciones ("" = las normales,
## "p1_" teclado y ratón, "p2_" mando) y si mira con el ratón.
var input_prefix := ""
var uses_mouse := true
## Mando que vibra con este jugador (-1 = todos los conectados, 0 o más = ese
## mando, -2 = ninguno).
var joy_device := -1
## En pantalla dividida el cuerpo siempre se dibuja (cada cámara esconde el suyo).
var body_always_visible := false
## Bots (D-043): si tiene cerebro, el bot decide sus teclas y su mirada en lugar
## del teclado, el ratón o el mando. Se pone antes de agregarlo al árbol.
var brain: BotBrain
## Id de red del bot (0 = el jugador que controla este PC).
var net_id := 0

@onready var _collider: CollisionShape3D = $Collider
@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera
@onready var health: Health = $Health
@onready var weapons: WeaponHolder = $Head/Camera/Weapons
@onready var avatar: PlayerBody = $Body


func _ready() -> void:
	# Cada jugador necesita su propia forma de colisión para poder agacharse.
	# Es un cilindro (base plana) para pararse bien en bordes y subir escalones.
	_shape = _collider.shape.duplicate()
	_collider.shape = _shape
	_set_body_height(stand_height)
	floor_snap_length = step_height
	floor_max_angle = deg_to_rad(45.6)
	_eye_height = stand_height - eye_offset
	_yaw = rotation.y
	rotation = Vector3.ZERO
	_spawn_transform = global_transform
	_spawn_transform.basis = Basis(Vector3.UP, _yaw)
	global_transform.basis = Basis.IDENTITY
	if brain == null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		brain.attach(self)
	health.died.connect(_on_died)
	health.damaged.connect(_on_damaged)
	Settings.changed.connect(_apply_settings)
	_apply_settings()
	avatar.set_shadow_only(not body_always_visible)
	_update_head(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if Settings.menu_open or brain != null:
		return
	if is_dead:
		return
	if event is InputEventMouseMotion and uses_mouse and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		var sensitivity := Settings.mouse_radians_per_pixel()
		_yaw -= motion.relative.x * sensitivity
		_pitch = clampf(_pitch - motion.relative.y * sensitivity, deg_to_rad(-89.0), deg_to_rad(89.0))
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(act(&"third_person")):
		set_third_person(not third_person)
	elif event.is_action_pressed(act(&"noclip")):
		set_noclip(not noclip)
	elif event.is_action_pressed(act(&"respawn")):
		respawn()


func _physics_process(delta: float) -> void:
	if brain != null:
		brain.think(delta)
	if is_dead:
		_dead_physics(delta)
		return
	if _protection_timer > 0.0:
		_protection_timer -= delta
		if _protection_timer <= 0.0:
			end_spawn_protection()

	_joypad_look(delta)
	var input := input_vector()

	if noclip:
		_noclip_move(input, delta)
		return

	_ladder_cooldown = maxf(_ladder_cooldown - delta, 0.0)
	if _ladder_cooldown <= 0.0:
		var ladder := Ladder.find_at(get_tree(), global_position, stand_height)
		if ladder != null and _ladder_move(ladder, input):
			return

	_update_crouch()

	if _just_pressed("jump") or (CheatBridge.auto_jump(self) and _pressed("jump")):
		_jump_buffer = jump_buffer_time
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)

	var wish_dir := Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)
	var wish_speed := minf(wish_dir.length(), 1.0) * _max_speed()
	wish_dir = wish_dir.normalized()

	if is_on_floor():
		if _jump_buffer > 0.0:
			_jump_buffer = 0.0
			if not can_bunnyhop():
				_clamp_horizontal(_max_speed())
			velocity.y = jump_velocity * CheatBridge.jump_factor(self)
			_air_accelerate(wish_dir, wish_speed, delta)
		else:
			velocity.y = 0.0
			_apply_friction(delta)
			_accelerate(wish_dir, wish_speed, ground_accel, delta)
	else:
		if CheatBridge.air_jump(self) and _just_pressed("jump"):
			velocity.y = jump_velocity * CheatBridge.jump_factor(self)
		_air_accelerate(wish_dir, wish_speed, delta)
		velocity.y -= gravity * CheatBridge.gravity_factor(self) * delta

	velocity = velocity.limit_length(max_velocity)
	var was_on_floor := is_on_floor()
	var fall_speed := -velocity.y
	_move_with_steps(delta)
	_push_rigid_bodies(wish_dir * wish_speed)
	if not was_on_floor and is_on_floor():
		if fall_speed > LAND_SOUND_SPEED:
			Sfx.play(self, "land", linear_to_db(clampf(fall_speed / fall_safe_speed, 0.35, 1.0)))
			_step_distance = 0.0
		_apply_fall_damage(fall_speed)
	_update_footsteps(delta)

	if global_position.y < kill_height:
		health.kill(DamageInfo.make(health.max_health, DamageInfo.CAUSE_VOID))


func _process(delta: float) -> void:
	_update_head(delta)
	_update_body()


## Cambia entre primera y tercera persona. En tercera se ve el cuerpo y se
## esconden las armas en primera persona.
func set_third_person(enabled: bool) -> void:
	third_person = enabled
	avatar.set_shadow_only(not enabled and not body_always_visible)
	weapons.visible = not enabled
	if not enabled:
		_camera.position = Vector3.ZERO


func _update_body() -> void:
	avatar.rotation.y = _yaw
	avatar.update_motion(velocity, is_on_floor() and not noclip, is_crouching)


## Velocidad horizontal actual en m/s.
func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Si ahora mismo saltar conserva la velocidad (bunny hop).
func can_bunnyhop() -> bool:
	return CheatBridge.allows_bunnyhop(self) or (allow_bunnyhop and (melee_equipped or not bunnyhop_requires_melee))


func set_noclip(enabled: bool) -> void:
	noclip = enabled
	_collider.disabled = enabled
	velocity = Vector3.ZERO


## Reaparece en un punto de aparición del mapa (el más alejado de los demás
## jugadores) o, si el mapa no tiene, en el punto de inicio.
func respawn() -> void:
	is_dead = false
	avatar.reset()
	_respawn_timer = 0.0
	health.revive()
	set_noclip(false)
	var spawn := _spawn_transform
	var point := SpawnPoint.pick(get_tree(), _other_player_positions(), spawn_team())
	if point != null:
		spawn = Transform3D(Basis(Vector3.UP, point.get_spawn_yaw()), point.global_position)
	if is_crouching and _stand_space_free(spawn.origin):
		is_crouching = false
		_set_body_height(stand_height)
	global_position = spawn.origin
	_yaw = spawn.basis.get_euler().y
	_pitch = 0.0
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_camera_y_ready = false
	if weapons != null:
		weapons.refill_all()
	start_spawn_protection()


func start_spawn_protection() -> void:
	_protection_timer = spawn_protection_time
	health.invulnerable = _protection_timer > 0.0


## Lo llaman las armas al disparar: atacar quita la protección.
func end_spawn_protection() -> void:
	_protection_timer = 0.0
	health.invulnerable = false


func is_spawn_protected() -> bool:
	return _protection_timer > 0.0


## Etiqueta de los puntos de aparición de su equipo ("" sin equipos).
func spawn_team() -> StringName:
	if net_id == 0:
		return Network.spawn_team()
	return GameModes.spawn_tag(Network.team_of(net_id)) if Network.is_online() else &""


## Id de red de este jugador (el del PC o el del bot).
func network_id() -> int:
	return net_id if net_id != 0 else Network.my_id()


func is_bot() -> bool:
	return brain != null


func _other_player_positions() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for group in [&"player", &"bot"]:
		for node in get_tree().get_nodes_in_group(group):
			if node != self and node is Player and not (node as Player).is_dead:
				result.append((node as Node3D).global_position)
	for node in get_tree().get_nodes_in_group("remote_player"):
		if not node.get("is_dead"):
			result.append((node as Node3D).global_position)
	return result


# --- Vida y muerte -----------------------------------------------------------

## Daño de caída según la velocidad al tocar el suelo (fórmula clásica).
func fall_damage_for(speed: float) -> float:
	if not fall_damage or speed <= fall_safe_speed:
		return 0.0
	return (speed - fall_safe_speed) * health.max_health / (fall_fatal_speed - fall_safe_speed)


func _apply_fall_damage(speed: float) -> void:
	if CheatBridge.no_fall_damage(self):
		return
	var amount := fall_damage_for(speed)
	if amount > 0.0:
		var info := DamageInfo.make(amount, DamageInfo.CAUSE_FALL)
		info.position = global_position
		health.take_damage(info)


## Pasos: suenan cada STEP_LENGTH metros en el suelo. Agachado no suenan
## (como andar en silencio en los clásicos).
func _update_footsteps(delta: float) -> void:
	var speed := get_horizontal_speed()
	if not is_on_floor() or is_crouching or speed < STEP_MIN_SPEED:
		_step_distance = minf(_step_distance, STEP_LENGTH * 0.5)
		return
	_step_distance += speed * delta
	if _step_distance >= STEP_LENGTH:
		_step_distance -= STEP_LENGTH
		Sfx.play(self, Sfx.pick("step", 4), -8.0 if speed <= walk_speed + 0.5 else -4.0, 0.08)


## Mirar con el stick derecho. La curva cuadrática da precisión cerca del
## centro y giro rápido a fondo.
func _joypad_look(delta: float) -> void:
	if Settings.menu_open or brain != null:
		return
	var stick := Input.get_vector(act(&"look_left"), act(&"look_right"), act(&"look_up"), act(&"look_down"))
	if stick == Vector2.ZERO:
		return
	stick *= stick.length()
	var speed := deg_to_rad(Settings.JOY_TURN_SPEED) * Settings.joy_sensitivity * delta
	var vertical := -1.0 if Settings.joy_invert_y else 1.0
	_yaw -= stick.x * speed
	_pitch = clampf(_pitch - stick.y * speed * Settings.JOY_PITCH_FACTOR * vertical, deg_to_rad(-89.0), deg_to_rad(89.0))


func _on_damaged(amount: float, _info: DamageInfo) -> void:
	if not health.is_dead() and amount >= 1.0:
		Sfx.play(self, Sfx.pick("hurt", 6), -2.0, 0.08)
		vibrate(0.3, clampf(amount / 60.0, 0.25, 1.0), 0.2)


func _on_died(info: DamageInfo) -> void:
	Sfx.play(self, Sfx.pick("death", 2))
	vibrate(0.6, 1.0, 0.45)
	is_dead = true
	last_death = info
	avatar.play_death()
	_respawn_timer = respawn_delay
	_jump_buffer = 0.0
	if noclip:
		set_noclip(false)


func _dead_physics(delta: float) -> void:
	# El cuerpo cae y se frena en el suelo; el jugador no lo controla.
	if is_on_floor():
		velocity.y = 0.0
		_apply_friction(delta)
	else:
		velocity.y -= gravity * CheatBridge.gravity_factor(self) * delta
	velocity = velocity.limit_length(max_velocity)
	move_and_slide()
	_respawn_timer -= delta
	# En el vacío no hace falta seguir cayendo para siempre.
	if global_position.y < kill_height:
		velocity = Vector3.ZERO
	if _respawn_timer <= 0.0:
		respawn()


## Retroceso: mueve la cámara hacia arriba (y a un lado) y vuelve sola.
func add_view_punch(pitch_degrees: float, yaw_degrees: float) -> void:
	_punch += Vector2(pitch_degrees, yaw_degrees)
	_punch.x = minf(_punch.x, 12.0)
	_update_head(0.0)


## Hacia dónde mira el jugador (radianes), para mandarlo por la red.
func get_yaw() -> float:
	return _yaw


func get_pitch() -> float:
	return _pitch


## Lo usa el cerebro del bot para mirar (radianes).
func set_look(yaw: float, pitch: float) -> void:
	_yaw = yaw
	_pitch = clampf(pitch, deg_to_rad(-89.0), deg_to_rad(89.0))


func get_camera() -> Camera3D:
	return _camera


## Segundos que faltan para reaparecer.
func get_respawn_time_left() -> float:
	return maxf(_respawn_timer, 0.0) if is_dead else 0.0


# --- Movimiento ---------------------------------------------------------------

func _max_speed() -> float:
	var cheat := CheatBridge.speed_factor(self)
	if is_crouching:
		return walk_speed * crouch_speed_factor * weapon_speed_factor * cheat
	if _pressed("sprint"):
		return sprint_speed * weapon_speed_factor * cheat
	return walk_speed * weapon_speed_factor * cheat


func _accelerate(dir: Vector3, wish_speed: float, accel: float, delta: float) -> void:
	var current := velocity.dot(dir)
	var add := wish_speed - current
	if add <= 0.0:
		return
	velocity += dir * minf(accel * wish_speed * delta, add)


func _air_accelerate(dir: Vector3, wish_speed: float, delta: float) -> void:
	var capped := minf(wish_speed, air_speed_cap)
	var current := velocity.dot(dir)
	var add := capped - current
	if add <= 0.0:
		return
	velocity += dir * minf(air_accel * wish_speed * delta, add)


func _apply_friction(delta: float) -> void:
	var speed := get_horizontal_speed()
	if speed < 0.01:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var control := maxf(speed, stop_speed)
	var factor := maxf(speed - control * friction * delta, 0.0) / speed
	velocity.x *= factor
	velocity.z *= factor


func _clamp_horizontal(limit: float) -> void:
	var speed := get_horizontal_speed()
	if speed > limit:
		velocity.x *= limit / speed
		velocity.z *= limit / speed


func _move_with_steps(delta: float) -> void:
	if is_on_floor() and get_horizontal_speed() > 0.01 and _try_step_up(delta):
		return
	move_and_slide()


## Sube escalones pequeños: si algo bloquea el paso, prueba a moverse
## por encima y luego baja hasta el suelo.
func _try_step_up(delta: float) -> bool:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z) * delta
	var start := global_transform
	if not test_move(start, horizontal):
		return false

	var lifted := start
	lifted.origin.y += step_height
	if test_move(start, Vector3(0.0, step_height, 0.0)):
		return false
	if test_move(lifted, horizontal):
		return false
	lifted.origin += horizontal

	var hit := KinematicCollision3D.new()
	if not test_move(lifted, Vector3(0.0, -step_height, 0.0), hit):
		return false
	# No se mira la normal del choque: en el borde de un escalón sale inclinada
	# aunque el escalón sea plano. Basta con que haya suelo debajo.
	lifted.origin += hit.get_travel()

	var rise := lifted.origin.y - start.origin.y
	if rise <= 0.01:
		return false
	global_transform = lifted
	return true


func _push_rigid_bodies(wish_velocity: Vector3) -> void:
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var body := collision.get_collider() as RigidBody3D
		if body == null:
			continue
		var push_dir := -collision.get_normal()
		push_dir.y = 0.0
		if push_dir.is_zero_approx():
			continue
		push_dir = push_dir.normalized()
		# Empuja hasta que el objeto vaya a la velocidad del jugador, sin lanzarlo.
		var missing := wish_velocity.dot(push_dir) - body.linear_velocity.dot(push_dir)
		if missing <= 0.0:
			continue
		var impulse := minf(missing * body.mass, push_force)
		body.apply_impulse(push_dir * impulse, collision.get_position() - body.global_position)


## Movimiento en una escalera de mano. Devuelve false si el jugador está al
## pie y se aleja: entonces camina normal.
func _ladder_move(ladder: Ladder, input: Vector2) -> bool:
	var out := ladder.get_out_normal()
	if _just_pressed("jump"):
		velocity = out * 4.0 + Vector3.UP * 2.0
		_ladder_cooldown = 0.4
		move_and_slide()
		return true
	# Adelante sube; mirando hacia abajo (más de 35 grados), adelante baja.
	var climb := -input.y
	if _pitch < deg_to_rad(-35.0):
		climb = -climb
	if is_on_floor() and climb <= 0.0:
		return false
	var right := Basis(Vector3.UP, _yaw) * Vector3.RIGHT
	var along := (right - out * right.dot(out)).normalized()
	velocity = Vector3.UP * climb * ladder_speed + along * input.x * ladder_speed * 0.5
	# Al subir se empuja un poco contra la pared, para pasar por encima del borde.
	if climb > 0.0:
		velocity -= out * 1.5
	move_and_slide()
	return true


func _noclip_move(input: Vector2, delta: float) -> void:
	var look := _head.global_basis
	var dir := look * Vector3(input.x, 0.0, input.y)
	if _pressed("jump"):
		dir += Vector3.UP
	if _pressed("crouch"):
		dir += Vector3.DOWN
	var speed := noclip_speed * CheatBridge.noclip_factor(self) * (2.0 if _pressed("sprint") else 1.0)
	velocity = dir.normalized() * speed if dir.length() > 0.0 else Vector3.ZERO
	global_position += velocity * delta


# --- Agacharse ----------------------------------------------------------------

func _update_crouch() -> void:
	var wants := _pressed("crouch")
	if wants and not is_crouching:
		_crouch()
	elif not wants and is_crouching:
		_try_stand()


func _crouch() -> void:
	is_crouching = true
	_set_body_height(crouch_height)
	if not is_on_floor():
		# En el aire se recogen las piernas: la cabeza se queda donde está.
		var diff := stand_height - crouch_height
		global_position.y += diff
		_eye_height = crouch_height - eye_offset
		reset_physics_interpolation()


func _try_stand() -> void:
	var diff := stand_height - crouch_height
	var origin := global_position
	if not is_on_floor():
		# En el aire se estiran las piernas hacia abajo si hay sitio.
		var lowered := origin - Vector3(0.0, diff, 0.0)
		if _stand_space_free(lowered):
			is_crouching = false
			_set_body_height(stand_height)
			global_position = lowered
			_eye_height = stand_height - eye_offset
			reset_physics_interpolation()
			return
	if _stand_space_free(origin):
		is_crouching = false
		_set_body_height(stand_height)


func _stand_space_free(feet: Vector3) -> bool:
	var shape := CylinderShape3D.new()
	shape.radius = _shape.radius
	shape.height = stand_height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0.0, stand_height * 0.5 + 0.01, 0.0))
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _set_body_height(height: float) -> void:
	_shape.height = height
	_collider.position.y = height * 0.5


# --- Cámara -------------------------------------------------------------------

func _update_head(delta: float) -> void:
	var target_eye := (crouch_height if is_crouching else stand_height) - eye_offset
	if is_dead:
		target_eye = 0.25
	var crouch_rate := (stand_height - crouch_height) / maxf(crouch_transition_time, 0.001)
	_eye_height = move_toward(_eye_height, target_eye, crouch_rate * delta)

	var origin := get_global_transform_interpolated().origin
	var target_y := origin.y + _eye_height
	# Al subir o bajar escalones la cámara se mueve suave en lugar de dar un salto.
	# En el aire, en noclip o tras un salto grande (reaparecer) va directa.
	var rise := target_y - _camera_y
	if _camera_y_ready and not noclip and is_on_floor() and absf(rise) > 0.0 and absf(rise) < step_height + 0.05:
		_camera_y = move_toward(_camera_y, target_y, maxf(2.5, absf(rise) * 12.0) * delta)
	else:
		_camera_y = target_y
	_camera_y_ready = true
	_head.global_position = Vector3(origin.x, _camera_y, origin.z)
	_punch = _punch.lerp(Vector2.ZERO, minf(delta * 7.0, 1.0))
	_head.global_rotation = Vector3(0.0, _yaw + deg_to_rad(_punch.y), 0.0)
	var roll := deg_to_rad(35.0) if is_dead else 0.0
	var pitch := clampf(_pitch + deg_to_rad(_punch.x), deg_to_rad(-89.0), deg_to_rad(89.0))
	_camera.rotation = Vector3(pitch, 0.0, lerp_angle(_camera.rotation.z, roll, minf(delta * 8.0, 1.0)))
	if third_person:
		_place_third_person_camera(pitch)


## Pone la cámara detrás del jugador, girando con la mirada, y la acerca si
## choca con una pared.
func _place_third_person_camera(pitch: float) -> void:
	var offset := Basis(Vector3.RIGHT, pitch) * THIRD_PERSON_OFFSET
	var from := _head.global_position
	var to := _head.global_transform * offset
	var query := PhysicsRayQueryParameters3D.create(from, to, collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var distance := maxf(from.distance_to(hit.position) - 0.2, 0.3)
		offset = offset.normalized() * distance
	_camera.position = offset


func _apply_settings() -> void:
	_camera.fov = Settings.fov


## Teclas del jugador; con un menú abierto cuentan como sueltas.
## El nombre de la acción para este jugador (con su prefijo en pantalla dividida).
func act(action: StringName) -> StringName:
	return action if input_prefix == "" else StringName(input_prefix + action)


## Vibra el mando de este jugador (si tiene).
func vibrate(weak: float, strong: float, duration: float) -> void:
	if joy_device != -2:
		Settings.vibrate(weak, strong, duration, joy_device)


func _pressed(action: StringName) -> bool:
	return not is_dead and input_pressed(action)


func _just_pressed(action: StringName) -> bool:
	return not is_dead and input_just_pressed(action)


## Si la acción está apretada: la tecla del jugador o lo que decide el bot.
## Con un menú abierto las teclas del jugador cuentan como sueltas (el bot sigue).
func input_pressed(action: StringName) -> bool:
	if brain != null:
		return brain.is_held(action)
	return not Settings.menu_open and Input.is_action_pressed(act(action))


func input_just_pressed(action: StringName) -> bool:
	if brain != null:
		return brain.is_tapped(action)
	return not Settings.menu_open and Input.is_action_just_pressed(act(action))


## Hacia dónde quiere moverse (x = lado, y = atrás), como Input.get_vector.
func input_vector() -> Vector2:
	if brain != null:
		return brain.move_vector()
	if Settings.menu_open:
		return Vector2.ZERO
	return Input.get_vector(act(&"move_left"), act(&"move_right"), act(&"move_forward"), act(&"move_back"))
