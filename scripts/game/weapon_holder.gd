class_name WeaponHolder
extends Node3D
## Armas del jugador: arma en mano, disparo instantáneo (hitscan), cadencia,
## munición, recarga, retroceso, dispersión y efectos de impacto.
## Va como hijo de la cámara del jugador.

signal weapon_changed(weapon: WeaponData)
signal fired(weapon: WeaponData)
## Un disparo hizo daño a algo con vida.
signal hit(target: Health, amount: float, info: DamageInfo)
## Un disparo mató a algo con vida.
signal killed(target: Health, info: DamageInfo)
signal reloaded(weapon: WeaponData)

## El arma en primera persona se dibuja a esta escala y más cerca de la cámara,
## así no atraviesa las paredes (truco clásico de la época).
const VIEW_SCALE := 0.25
const MAX_DECALS := 64
## Agujero de bala (musdasch, CC0; ver docs/CREDITOS.md).
const BULLET_HOLE := "res://assets/textures/decals/bullet_hole.png"
const SWAP_TIME := 0.15
## Brazos animados para las armas cuerpo a cuerpo (Drillimpact, ver CREDITOS).
const ARMS_SCENE := "res://assets/models/arms/drillimpact_psx_arms/arms_rig.glb"
## Los brazos miran hacia +Z y su "cámara" está a 1,74 m: se giran y se bajan.
const ARMS_OFFSET := Vector3(0, -1.70, 0)
## Cómo se agarra el cuchillo en la mano derecha (espacio del hueso hand.R).
const MELEE_GRIP_POSITION := Vector3(0.07, 0.08, 0)
const MELEE_GRIP_ROTATION := Vector3(0, 0, -90)
## Rayos extra del golpe cuerpo a cuerpo (grados), para que no haga falta
## apuntar al píxel.
const MELEE_SWEEP := [Vector2(0, 0), Vector2(6, 0), Vector2(-6, 0), Vector2(0, 5), Vector2(0, -5)]

## Armas con las que se empieza. El Gun Game las cambia con `set_loadout`.
@export var loadout: Array[WeaponData] = []

var current: WeaponData
var current_index := -1
## Munición por arma: id -> {"mag": int, "reserve": int}.
var ammo := {}
var is_reloading := false
## Mientras sea verdadero no se puede disparar (cuenta atrás, fin de partida).
var locked := false

var _player: Player
var _camera: Camera3D
var _view_root: Node3D
var _view_model: Node3D
var _muzzle: Node3D
var _muzzle_flash: MeshInstance3D
var _muzzle_light: OmniLight3D
var _cooldown := 0.0
var _reload_timer := 0.0
var _draw_timer := 0.0
var _bloom := 0.0
var _trigger_released := true
var _last_index := -1
var _kick := 0.0
var _flash_timer := 0.0
var _sway := Vector2.ZERO
var _bob_time := 0.0
var _decals: Array[Decal] = []
var _impact_texture: Texture2D
static var _spark_meshes := {}
var _rng := RandomNumberGenerator.new()
var _arms_animation: AnimationPlayer
## Solo un sonido de impacto por disparo (las escopetas lanzan muchos perdigones).
var _impact_sound_done := false


func _ready() -> void:
	_camera = get_parent() as Camera3D
	_player = _find_player()
	_impact_texture = load(BULLET_HOLE) if ResourceLoader.exists(BULLET_HOLE) else _make_impact_texture()

	_view_root = Node3D.new()
	_view_root.name = "ViewRoot"
	_view_root.scale = Vector3.ONE * VIEW_SCALE
	add_child(_view_root)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.75, 0.4)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 4.0
	_muzzle_light.shadow_enabled = false
	add_child(_muzzle_light)

	if not loadout.is_empty():
		set_loadout(loadout)


func _find_player() -> Player:
	var node := get_parent()
	while node != null and not (node is Player):
		node = node.get_parent()
	return node as Player


# --- Armas en mano ------------------------------------------------------------

## Cambia todas las armas (y su munición) y saca la primera.
func set_loadout(weapons: Array[WeaponData], equip_index := 0) -> void:
	loadout = weapons
	ammo.clear()
	for weapon in loadout:
		_refill(weapon)
	current_index = -1
	current = null
	if not loadout.is_empty():
		equip(clampi(equip_index, 0, loadout.size() - 1))


func equip(index: int) -> void:
	if index < 0 or index >= loadout.size() or index == current_index:
		return
	_last_index = current_index
	current_index = index
	current = loadout[index]
	is_reloading = false
	_reload_timer = 0.0
	_draw_timer = current.draw_time
	_cooldown = maxf(_cooldown, SWAP_TIME)
	_bloom = 0.0
	_build_view_model()
	if is_inside_tree():
		Sfx.play(self, "draw", -6.0)
	if _player != null:
		_player.melee_equipped = current.is_melee()
		_player.weapon_speed_factor = current.move_speed_factor
	weapon_changed.emit(current)


func get_mag() -> int:
	return ammo[current.id].mag if current != null else 0


func get_reserve() -> int:
	return ammo[current.id].reserve if current != null else 0


func refill_all() -> void:
	for weapon in loadout:
		_refill(weapon)


func _refill(weapon: WeaponData) -> void:
	ammo[weapon.id] = {"mag": weapon.magazine, "reserve": weapon.reserve}


# --- Entrada y tiempo ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_draw_timer = maxf(_draw_timer - delta, 0.0)
	_bloom = move_toward(_bloom, 0.0, delta * 2.5)
	if current == null or _player == null:
		return

	if is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()

	if _player.is_dead or (Settings.menu_open and not _player.is_bot()):
		_trigger_released = true
		return

	for i in 10:
		if _player.input_just_pressed(StringName("weapon_%d" % (i + 1))):
			equip(i)
	if _player.input_just_pressed(&"weapon_next"):
		equip(wrapi(current_index + 1, 0, loadout.size()))
	elif _player.input_just_pressed(&"weapon_prev"):
		equip(wrapi(current_index - 1, 0, loadout.size()))
	elif _player.input_just_pressed(&"weapon_last") and _last_index >= 0:
		equip(_last_index)
	elif _player.input_just_pressed(&"weapon_melee"):
		for i in loadout.size():
			if loadout[i] != null and loadout[i].is_melee():
				equip(i)
				break

	if _player.input_just_pressed(&"reload"):
		start_reload()

	var trigger := _player.input_pressed(&"fire")
	# En Linux el panel táctil del DualSense también es un touchpad de ratón:
	# al apretarlo llega un clic, que no debe disparar (D-042).
	var touchpad := _player.uses_mouse and not _player.is_bot() and Inputs.touchpad_recent()
	if touchpad:
		trigger = false
	if trigger and (current.automatic or _trigger_released or CheatBridge.rapid_fire(_player)):
		try_fire()
	elif current.is_melee() and not touchpad and _player.input_pressed(&"alt_fire"):
		try_fire(true)
	_trigger_released = not trigger


## Intenta disparar (o atacar con `alt`, solo cuerpo a cuerpo). Devuelve
## verdadero si disparó.
func try_fire(alt := false) -> bool:
	if current == null or is_reloading or locked:
		return false
	if not current.is_melee() and ammo[current.id].mag <= 0:
		start_reload()
		if not is_reloading and _cooldown <= 0.0:
			# Sin balas ni reserva: solo suena el gatillo.
			_cooldown = 0.3
			Sfx.play(self, "dry_fire")
		return false
	if _cooldown > 0.0 or _draw_timer > 0.0:
		return false
	if current.is_melee():
		_melee_attack(alt)
		_player.vibrate(0.25, 0.0, 0.08)
	else:
		_fire()
		# Escopetas y rifles pesados vibran más que las pistolas y SMG.
		var kick := clampf(current.recoil_pitch / 4.0, 0.15, 1.0)
		_player.vibrate(kick, kick * 0.6, 0.07 + kick * 0.08)
	return true


func start_reload() -> void:
	if current == null or current.is_melee() or is_reloading:
		return
	var state: Dictionary = ammo[current.id]
	if state.mag >= current.magazine or state.reserve == 0:
		return
	is_reloading = true
	_reload_timer = current.reload_time
	Sfx.play(self, current.reload_sound, -3.0)


func _finish_reload() -> void:
	is_reloading = false
	var state: Dictionary = ammo[current.id]
	var needed: int = current.magazine - state.mag
	if state.reserve < 0:
		state.mag = current.magazine
	else:
		var taken := mini(needed, state.reserve)
		state.mag += taken
		state.reserve -= taken
	reloaded.emit(current)


# --- Disparo ------------------------------------------------------------------

func _fire() -> void:
	_cooldown = CheatBridge.fire_interval(_player, current.get_fire_interval())
	if not CheatBridge.infinite_ammo(_player):
		ammo[current.id].mag -= 1
	_player.end_spawn_protection()

	var origin := _camera.global_position
	var basis := _camera.global_basis
	var cone := get_current_spread()
	Sfx.play(self, current.fire_sound, current.fire_volume_db)
	_impact_sound_done = false
	var dirs := PackedVector3Array()
	for i in current.pellets:
		var dir := _spread_direction(basis, cone)
		dirs.append(dir)
		_trace(origin, dir)
	_send_shot(origin, dirs, false, false)

	_bloom += current.bloom_per_shot
	if not CheatBridge.no_recoil(_player):
		_player.add_view_punch(current.recoil_pitch, _rng.randf_range(-current.recoil_yaw, current.recoil_yaw))
	_kick = 1.0
	_flash_timer = 0.05
	fired.emit(current)


func _melee_attack(alt: bool) -> void:
	_cooldown = CheatBridge.fire_interval(_player, 60.0 / maxf(current.alt_fire_rate if alt else current.fire_rate, 1.0))
	_player.end_spawn_protection()
	if _arms_animation != null:
		_arms_animation.stop()
		_arms_animation.play(current.alt_attack_animation if alt else current.attack_animation)
		_arms_animation.queue(current.idle_animation)
	var origin := _camera.global_position
	var basis := _camera.global_basis
	var space := get_world_3d().direct_space_state
	Sfx.play(self, current.fire_sound, -2.0, 0.1)
	_impact_sound_done = false
	# El primer rayo que toque algo decide el golpe (primero el del centro).
	var sweep := PackedVector3Array()
	for offset: Vector2 in MELEE_SWEEP:
		sweep.append((basis * Basis.from_euler(Vector3(deg_to_rad(offset.y), deg_to_rad(offset.x), 0.0)) * Vector3.FORWARD).normalized())
	_send_shot(origin, sweep, alt, true)
	for offset: Vector2 in MELEE_SWEEP:
		var dir := (basis * Basis.from_euler(Vector3(deg_to_rad(offset.y), deg_to_rad(offset.x), 0.0)) * Vector3.FORWARD).normalized()
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * current.melee_range)
		query.exclude = [_player.get_rid()]
		var result := space.intersect_ray(query)
		if result.is_empty():
			continue
		_apply_hit(result, origin, dir, current.alt_damage if alt else current.damage, false)
		break
	_player.add_view_punch(current.recoil_pitch, _rng.randf_range(-current.recoil_yaw, current.recoil_yaw))
	fired.emit(current)


## Dispersión actual en grados según movimiento, aire y disparos seguidos.
func get_current_spread() -> float:
	if current == null or CheatBridge.no_recoil(_player):
		return 0.0
	var cone := current.spread + _bloom
	if _player != null:
		var move_ratio := clampf(_player.get_horizontal_speed() / maxf(_player.sprint_speed, 0.1), 0.0, 1.0)
		cone += current.move_spread * move_ratio
		if not _player.is_on_floor() and not _player.noclip:
			cone += current.air_spread
		if _player.is_crouching:
			cone *= 0.8
	return cone


func _spread_direction(basis: Basis, cone_degrees: float) -> Vector3:
	# Reparto uniforme dentro del círculo del cono.
	var angle := _rng.randf() * TAU
	var radius := sqrt(_rng.randf()) * tan(deg_to_rad(cone_degrees * 0.5))
	var local := Vector3(cos(angle) * radius, sin(angle) * radius, -1.0).normalized()
	return (basis * local).normalized()


func _trace(origin: Vector3, dir: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * current.max_range)
	query.exclude = [_player.get_rid()]
	query.collide_with_areas = false
	var result := space.intersect_ray(query)
	if result.is_empty():
		return
	_apply_hit(result, origin, dir, current.damage, true)


## En red, el disparo va al host, que decide a quién le dio (D-031).
func _send_shot(origin: Vector3, dirs: PackedVector3Array, alt: bool, melee: bool) -> void:
	if not Network.is_online():
		return
	var net := get_tree().get_first_node_in_group(&"net_players")
	if net != null:
		net.send_shot(current.id, origin, dirs, alt, melee, _player.network_id())


func _apply_hit(result: Dictionary, origin: Vector3, dir: Vector3, base_damage: float, use_falloff: bool) -> void:
	var collider := result.collider as Node
	var point: Vector3 = result.position
	var normal: Vector3 = result.normal
	# A otro jugador en red (o a un bot del host) solo se le ve la sangre: el
	# daño lo decide el host.
	if collider != null and (collider.is_in_group(&"remote_player") or (collider is Player and Network.is_online())):
		_spawn_impact(point, normal, Color(0.7, 0.05, 0.05), null)
		_impact_sound(point, current.reload_sound if current.is_melee() else Sfx.stream("impact_flesh"))
		return
	var target := Health.find_for(collider)
	if target != null:
		var zone := Health.zone_of(collider)
		var distance := origin.distance_to(point)
		var falloff := pow(current.falloff_per_10m, distance / 10.0) if use_falloff else 1.0
		var info := DamageInfo.make(base_damage * current.get_zone_multiplier(zone) * falloff, current.id, _player)
		info.cause_name = current.display_name
		info.zone = zone
		info.position = point
		info.direction = dir
		var was_dead := target.is_dead()
		var dealt := target.take_damage(info)
		if dealt > 0.0:
			hit.emit(target, dealt, info)
		if not was_dead and target.is_dead():
			killed.emit(target, info)
		_spawn_impact(point, normal, Color(0.7, 0.05, 0.05), null)
		_impact_sound(point, current.reload_sound if current.is_melee() else Sfx.stream("impact_flesh"))
	else:
		if collider is RigidBody3D:
			(collider as RigidBody3D).apply_impulse(dir * base_damage * 0.15, point - (collider as Node3D).global_position)
		_spawn_impact(point, normal, Color(0.55, 0.5, 0.45), collider as Node3D)
		_impact_sound(point, Sfx.stream(Sfx.pick("impact_concrete", 3)))


func _impact_sound(point: Vector3, sound: AudioStream) -> void:
	if _impact_sound_done:
		return
	_impact_sound_done = true
	Sfx.play_at(self, sound, point, -4.0)


# --- Efectos ------------------------------------------------------------------

func _spawn_impact(point: Vector3, normal: Vector3, color: Color, surface: Node3D) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.amount = 6
	particles.lifetime = 0.35
	particles.explosiveness = 1.0
	particles.direction = Vector3(0, 0, 1)
	particles.spread = 35.0
	particles.initial_velocity_min = 1.5
	particles.initial_velocity_max = 3.0
	particles.gravity = Vector3(0, -9.8, 0)
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.0
	particles.mesh = _spark_mesh(color)
	get_tree().current_scene.add_child(particles)
	particles.global_position = point + normal * 0.02
	_orient_to(particles, normal)
	particles.emitting = true
	particles.finished.connect(particles.queue_free)

	if surface == null:
		return
	var decal := Decal.new()
	decal.texture_albedo = _impact_texture
	decal.size = Vector3(0.09, 0.1, 0.09)
	decal.cull_mask = 1
	# Solo lo que se mueve (cajas, barriles) lleva el agujero como hijo. Colgarlo
	# de una forma CSG la obliga a rehacer su malla y su colisión en cada disparo
	# (en gg_azotea bajaba a 15-25 FPS disparando en ráfaga).
	_decal_parent(surface).add_child(decal)
	decal.global_position = point
	# El Decal proyecta a lo largo de su eje -Y: se alinea con la normal.
	_orient_to(decal, normal, true)
	decal.rotate_object_local(Vector3.UP, _rng.randf() * TAU)
	_decals.append(decal)
	if _decals.size() > MAX_DECALS:
		var old: Decal = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()


## Malla de las chispas de un color, compartida entre todos los impactos
## (antes se creaba una malla y un material nuevos en cada disparo).
static func _spark_mesh(color: Color) -> QuadMesh:
	if not _spark_meshes.has(color):
		var quad := QuadMesh.new()
		quad.size = Vector2(0.03, 0.03)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.albedo_color = color
		quad.material = mat
		_spark_meshes[color] = quad
	return _spark_meshes[color]


## Dónde se cuelga un agujero de bala: en el objeto si se mueve; si no, en un
## nodo aparte de la escena (D-041).
func _decal_parent(surface: Node3D) -> Node:
	if surface is RigidBody3D or surface is AnimatableBody3D or surface is CharacterBody3D:
		return surface
	var scene := get_tree().current_scene
	var holder := scene.get_node_or_null(^"BulletHoles")
	if holder == null:
		holder = Node3D.new()
		holder.name = "BulletHoles"
		scene.add_child(holder)
	return holder


## Apunta el eje +Z (o +Y con `use_y`) del nodo hacia `normal`.
func _orient_to(node: Node3D, normal: Vector3, use_y := false) -> void:
	var up := Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var z := normal.normalized()
	var x := up.cross(z).normalized()
	var y := z.cross(x)
	if use_y:
		node.global_basis = Basis(x, z, -y)
	else:
		node.global_basis = Basis(x, y, z)


func _make_impact_texture() -> Texture2D:
	var size := 16
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) * 0.5 - Vector2(0.5, 0.5)
	for y in size:
		for x in size:
			var d := Vector2(x, y).distance_to(center) / (size * 0.5)
			var alpha := 0.0
			if d < 0.35:
				alpha = 0.95
			elif d < 0.8:
				alpha = 0.55 * (1.0 - (d - 0.35) / 0.45)
			image.set_pixel(x, y, Color(0.04, 0.035, 0.03, alpha))
	return ImageTexture.create_from_image(image)


# --- Vista en primera persona -------------------------------------------------

func _build_view_model() -> void:
	if _view_model != null:
		_view_model.queue_free()
		_view_model = null
		_muzzle = null
		_arms_animation = null
	# Un bot no tiene vista en primera persona (D-043).
	if _player != null and _player.is_bot():
		return
	if current != null and current.is_melee():
		_build_melee_view()
		return
	if current == null or current.model == null:
		return
	var holder := Node3D.new()
	holder.name = "ViewModel"
	_view_root.add_child(holder)
	var model: Node3D = current.model.instantiate()
	holder.add_child(model)
	# Escala el modelo a su largo real y lo centra en el agarre.
	var box := _local_aabb(model, Transform3D.IDENTITY)
	var factor := current.length / maxf(box.size.z, 0.001) if box.size.z > 0.0 else 1.0
	model.scale = Vector3.ONE * factor
	model.position = -box.get_center() * factor
	model.rotation_degrees = current.view_rotation
	_disable_shadows(model)
	_muzzle = Node3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector3(0, box.size.y * factor * 0.25, -box.size.z * factor * 0.5)
	holder.add_child(_muzzle)
	_muzzle_flash = _make_muzzle_flash()
	_muzzle.add_child(_muzzle_flash)
	_view_model = holder


func _build_melee_view() -> void:
	var holder := Node3D.new()
	holder.name = "ViewModel"
	_view_root.add_child(holder)
	var arms: Node3D = load(ARMS_SCENE).instantiate()
	arms.position = ARMS_OFFSET
	arms.rotation.y = PI
	holder.add_child(arms)
	_disable_shadows(arms)
	var skeleton := arms.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	if current.melee_mesh != null and skeleton != null:
		var attachment := BoneAttachment3D.new()
		attachment.bone_name = "hand.R"
		skeleton.add_child(attachment)
		var blade := MeshInstance3D.new()
		blade.name = "MeleeWeapon"
		blade.mesh = current.melee_mesh
		blade.material_override = current.melee_material
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var longest := current.melee_mesh.get_aabb().get_longest_axis_size()
		blade.scale = Vector3.ONE * current.melee_length / maxf(longest, 0.001)
		blade.position = MELEE_GRIP_POSITION
		blade.rotation_degrees = MELEE_GRIP_ROTATION
		attachment.add_child(blade)
	_arms_animation = arms.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	if _arms_animation != null:
		var idle := _arms_animation.get_animation(current.idle_animation)
		if idle != null:
			idle.loop_mode = Animation.LOOP_LINEAR
		_arms_animation.play(current.draw_animation)
		_arms_animation.queue(current.idle_animation)
	_view_model = holder


func _make_muzzle_flash() -> MeshInstance3D:
	var flash := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.12, 0.12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _make_flash_texture()
	mat.albedo_color = Color(1.0, 0.8, 0.45)
	quad.material = mat
	flash.mesh = quad
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.visible = false
	return flash


func _make_flash_texture() -> Texture2D:
	var size := 16
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) * 0.5 - Vector2(0.5, 0.5)
	for y in size:
		for x in size:
			var v := Vector2(x, y) - center
			var d := v.length() / (size * 0.5)
			# Estrella de cuatro puntas al estilo de la época.
			var star := maxf(1.0 - absf(v.x) / 1.5, 0.0) + maxf(1.0 - absf(v.y) / 1.5, 0.0)
			var alpha := clampf((1.0 - d) * 1.6 + star * (1.0 - d), 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, alpha))
	return ImageTexture.create_from_image(image)


## Sin sombras y con caras dobles: algunos modelos del pack tienen caras a
## las que solo se les ve un lado, y de cerca se notan huecos.
func _disable_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh_instance := node as MeshInstance3D
		for i in mesh_instance.mesh.get_surface_count():
			var mat := mesh_instance.get_active_material(i) as BaseMaterial3D
			if mat != null:
				var copy := mat.duplicate() as BaseMaterial3D
				copy.cull_mode = BaseMaterial3D.CULL_DISABLED
				mesh_instance.set_surface_override_material(i, copy)
	for child in node.get_children():
		_disable_shadows(child)


func _process(delta: float) -> void:
	if _view_model == null or current == null:
		return
	_flash_timer = maxf(_flash_timer - delta, 0.0)
	if _muzzle != null:
		_muzzle_flash.visible = _flash_timer > 0.0
		if _muzzle_flash.visible:
			_muzzle_flash.rotation.z = _rng.randf() * TAU
		_muzzle_light.light_energy = 2.5 if _muzzle_flash.visible else 0.0
		# La luz va donde estaría el cañón a tamaño real, no en el modelo reducido.
		_muzzle_light.global_position = _camera.global_position + (_muzzle.global_position - _camera.global_position) / VIEW_SCALE
	else:
		_muzzle_light.light_energy = 0.0

	_kick = move_toward(_kick, 0.0, delta * 10.0)
	var speed := _player.get_horizontal_speed() if _player != null else 0.0
	var grounded := _player != null and _player.is_on_floor()
	if grounded and speed > 0.5:
		_bob_time += delta * (6.0 + speed)
	var bob_amount := clampf(speed / 6.0, 0.0, 1.0) * (1.0 if grounded else 0.3)
	var bob := Vector3(sin(_bob_time) * 0.006, -absf(cos(_bob_time)) * 0.006, 0.0) * bob_amount
	_sway = _sway.lerp(Vector2.ZERO, minf(delta * 8.0, 1.0))

	var pos := current.view_position + bob + Vector3(_sway.x, _sway.y, 0.0)
	pos.z += current.view_kick * _kick
	var rot := Vector3(deg_to_rad(4.0) * _kick, 0.0, 0.0)
	# Al sacar el arma sube desde abajo; al recargar baja y vuelve a subir.
	if _draw_timer > 0.0 and not current.is_melee():
		var t := _draw_timer / maxf(current.draw_time, 0.01)
		pos.y -= 0.18 * t
		rot.x -= deg_to_rad(40.0) * t
	elif is_reloading:
		var r := 1.0 - _reload_timer / maxf(current.reload_time, 0.01)
		var dip := sin(clampf(r, 0.0, 1.0) * PI)
		pos.y -= 0.1 * dip
		rot.x -= deg_to_rad(35.0) * dip
		rot.z += deg_to_rad(20.0) * dip
	_view_model.position = pos
	_view_model.rotation = rot


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := (event as InputEventMouseMotion).relative
		_sway += Vector2(-motion.x, motion.y) * 0.00004
		_sway = _sway.limit_length(0.02)


func _local_aabb(node: Node, xform: Transform3D) -> AABB:
	var result := AABB()
	var has := false
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		result = xform * (node as MeshInstance3D).mesh.get_aabb()
		has = true
	for child in node.get_children():
		if child is Node3D:
			var child_box := _local_aabb(child, xform * (child as Node3D).transform)
			if child_box.size != Vector3.ZERO:
				result = child_box if not has else result.merge(child_box)
				has = true
	return result
