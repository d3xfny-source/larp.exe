extends SceneTree
## Genera el mapa de prueba scenes/maps/test_map.tscn.
##
## Uso (desde la carpeta del proyecto):
##   godot --headless --script tools/build_test_map.gd
##
## El mapa también se puede editar a mano en Godot después de generarlo.
## Si se vuelve a ejecutar este script, los cambios manuales se pierden.

const OUTPUT := "res://scenes/maps/test_map.tscn"
const PROTO_SHADER := "res://assets/shaders/proto_texture.gdshader"
const PROTO_TEXTURES := "res://assets/textures/prototype/"

var _root: Node3D
var _materials := {}


func _initialize() -> void:
	_root = Node3D.new()
	_root.name = "TestMap"

	_add_environment()
	_add_lights()
	_add_geometry()
	_add_props()
	_add_weapon_display()
	_add_combat_area()
	_add_spawn_points()
	_add_game_mode()
	_add_missing_model()
	_add_player_and_hud()
	_add_net_players()

	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err != OK:
		push_error("No se pudo empaquetar la escena: %s" % error_string(err))
		quit(1)
		return
	err = ResourceSaver.save(packed, OUTPUT)
	if err != OK:
		push_error("No se pudo guardar %s: %s" % [OUTPUT, error_string(err)])
		quit(1)
		return
	print("Mapa guardado en ", OUTPUT)
	_root.free()
	quit(0)


# --- Ambiente -----------------------------------------------------------------

func _add_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.32, 0.38, 0.46)
	sky_material.sky_horizon_color = Color(0.72, 0.62, 0.52)
	sky_material.ground_horizon_color = Color(0.5, 0.45, 0.4)
	sky_material.ground_bottom_color = Color(0.18, 0.17, 0.16)
	sky_material.sun_angle_max = 20.0

	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.58, 0.54)
	env.fog_density = 0.006
	env.fog_aerial_perspective = 0.4
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.15
	env.adjustment_saturation = 0.85

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	_add(world_env)


func _add_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	_add(sun)

	# Luces cálidas dentro del edificio.
	for pos: Vector3 in [Vector3(-16, 3.0, -16), Vector3(-10, 3.0, -16)]:
		var lamp := OmniLight3D.new()
		lamp.name = "Lamp"
		lamp.position = pos
		lamp.light_color = Color(1.0, 0.7, 0.4)
		lamp.light_energy = 2.0
		lamp.omni_range = 7.0
		lamp.shadow_enabled = true
		_add(lamp)


# --- Geometría ----------------------------------------------------------------

func _add_geometry() -> void:
	var world := CSGCombiner3D.new()
	world.name = "World"
	world.use_collision = true
	_add(world)

	# Texturas de prototipo de Emerald Eel (CC0), ver docs/CREDITOS.md.
	var floor_mat := _tex("grey_dark")
	var wall_mat := _tex("grey")
	var orange_mat := _tex("orange_ochre")
	var blue_mat := _tex("blue_persian")
	var dark_mat := _tex("red_carmine")
	var pillar_mat := _tex("black")
	var building_mat := _tex("white", Color(0.85, 0.8, 0.72))
	var tunnel_mat := _tex("checkers_03")
	var parkour_mat := _tex("orange", Color(0.9, 0.9, 0.9))

	# Suelo de 64 x 64 m con la cara de arriba en y = 0.
	_box(world, "Floor", Vector3(0, -0.5, 0), Vector3(64, 1, 64), floor_mat)

	# Muros perimetrales.
	_box(world, "WallNorth", Vector3(0, 4, -32.5), Vector3(66, 8, 1), wall_mat)
	_box(world, "WallSouth", Vector3(0, 4, 32.5), Vector3(66, 8, 1), wall_mat)
	_box(world, "WallWest", Vector3(-32.5, 4, 0), Vector3(1, 8, 64), wall_mat)
	_box(world, "WallEast", Vector3(32.5, 4, 0), Vector3(1, 8, 64), wall_mat)

	# Escalera de 10 peldaños (25 cm de alto) hacia una plataforma a 2.5 m.
	for i in 10:
		var h := 0.25 * (i + 1)
		_box(world, "Step%d" % i, Vector3(-4, h * 0.5, 4 - i * 0.5), Vector3(3, h, 0.5), orange_mat)
	_box(world, "StairPlatform", Vector3(-4, 1.25, -2.75), Vector3(3, 2.5, 4), orange_mat)

	# Rampa suave (unos 20 grados) hacia una plataforma a 3 m.
	var ramp_len := 3.0 / sin(deg_to_rad(20.0))
	var ramp := _box(world, "Ramp", Vector3.ZERO, Vector3(4, 0.4, ramp_len), blue_mat)
	ramp.rotation_degrees = Vector3(20.0, 0, 0)
	ramp.position = Vector3(10, 1.5 - 0.2 * cos(deg_to_rad(20.0)), 2.0)
	var ramp_top_z := 2.0 - ramp_len * 0.5 * cos(deg_to_rad(20.0))
	_box(world, "RampPlatform", Vector3(10, 1.5, ramp_top_z - 2.5), Vector3(4, 3, 5), blue_mat)

	# Rampa empinada (60 grados): demasiado inclinada para subir caminando.
	var steep := _box(world, "SteepRamp", Vector3(22, 1.5, -6), Vector3(6, 0.4, 7), dark_mat)
	steep.rotation_degrees = Vector3(0, 0, 60.0)

	# Túnel bajo (1 m de alto) que obliga a agacharse.
	_box(world, "TunnelLeft", Vector3(2.5, 1.5, -14), Vector3(1, 3, 8), tunnel_mat)
	_box(world, "TunnelRight", Vector3(5.5, 1.5, -14), Vector3(1, 3, 8), tunnel_mat)
	_box(world, "TunnelRoof", Vector3(4, 2.0, -14), Vector3(2, 2, 8), tunnel_mat)

	# Bloques de parkour a distintas alturas.
	var parkour := [
		[Vector3(16, 0.5, 14), Vector3(2, 1, 2)],
		[Vector3(19.5, 0.9, 14), Vector3(2, 1.8, 2)],
		[Vector3(23, 1.4, 14), Vector3(2, 2.8, 2)],
		[Vector3(26.5, 1.9, 17), Vector3(2, 3.8, 2)],
		[Vector3(26.5, 2.4, 21), Vector3(2, 4.8, 2)],
	]
	for i in parkour.size():
		_box(world, "Parkour%d" % i, parkour[i][0], parkour[i][1], parkour_mat)

	# Columnas.
	for x: float in [-20.0, -8.0, 8.0, 20.0]:
		_box(world, "Pillar", Vector3(x, 4, 24), Vector3(1.2, 8, 1.2), pillar_mat)

	# Edificio con puerta y ventana.
	var building := CSGCombiner3D.new()
	building.name = "Building"
	world.add_child(building)
	building.owner = _root
	_box(building, "Shell", Vector3(-13, 2, -16), Vector3(14, 4, 10), building_mat)
	_box(building, "Inside", Vector3(-13, 1.85, -16), Vector3(13.4, 3.7, 9.4), building_mat, CSGShape3D.OPERATION_SUBTRACTION)
	_box(building, "Door", Vector3(-9, 1.1, -10.9), Vector3(1.6, 2.2, 1.0), building_mat, CSGShape3D.OPERATION_SUBTRACTION)
	_box(building, "Window", Vector3(-15, 1.9, -10.9), Vector3(3, 1.2, 1.0), building_mat, CSGShape3D.OPERATION_SUBTRACTION)
	_box(world, "BuildingFloor", Vector3(-13, 0.01, -16), Vector3(13.4, 0.02, 9.4), _tex("checkers_01"))

	# Pozo de 3 x 3 m que lleva al vacío (zona de muerte al fondo).
	_box(world, "PitHole", PIT_CENTER + Vector3(0, -0.5, 0), Vector3(3, 1.2, 3), floor_mat, CSGShape3D.OPERATION_SUBTRACTION)
	var shaft_mat := _tex("black")
	for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var offset: Vector3 = side * 1.75
		var size := Vector3(0.5, 8, 4) if side.x != 0.0 else Vector3(4, 8, 0.5)
		_box(world, "PitWall", PIT_CENTER + offset + Vector3(0, -4.5, 0), size, shaft_mat)


func _box(parent: Node, box_name: String, pos: Vector3, size: Vector3, material: Material,
		operation := CSGShape3D.OPERATION_UNION) -> CSGBox3D:
	var box := CSGBox3D.new()
	box.name = box_name
	box.position = pos
	box.size = size
	box.material = material
	box.operation = operation
	parent.add_child(box, true)
	box.owner = _root
	return box


func _tex(texture_name: String, tint := Color.WHITE, object_space := false, meters_per_tile := 2.0) -> ShaderMaterial:
	var key := "%s_%s_%s_%s" % [texture_name, tint.to_html(), object_space, meters_per_tile]
	if _materials.has(key):
		return _materials[key]
	var mat := ShaderMaterial.new()
	mat.resource_name = texture_name
	mat.shader = load(PROTO_SHADER)
	mat.set_shader_parameter("albedo_texture", load(PROTO_TEXTURES + texture_name + ".png"))
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("object_space", object_space)
	mat.set_shader_parameter("meters_per_tile", meters_per_tile)
	_materials[key] = mat
	return mat


# --- Objetos con física -------------------------------------------------------

func _add_props() -> void:
	var props := Node3D.new()
	props.name = "Props"
	_add(props)

	var crate_mat := _tex("yellow_gold", Color(0.9, 0.9, 0.9), true, 0.8)
	var positions := [
		Vector3(-1.0, 0.4, 14), Vector3(0.0, 0.4, 14), Vector3(1.0, 0.4, 14),
		Vector3(-0.5, 1.2, 14), Vector3(0.5, 1.2, 14),
		Vector3(0.0, 2.0, 14),
	]
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.8, 0.8, 0.8)
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	for i in positions.size():
		var body := RigidBody3D.new()
		body.name = "Crate%d" % i
		body.mass = 8.0
		body.position = positions[i]
		props.add_child(body)
		body.owner = _root

		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "Mesh"
		mesh_instance.mesh = mesh
		mesh_instance.material_override = crate_mat
		body.add_child(mesh_instance)
		mesh_instance.owner = _root

		var collision := CollisionShape3D.new()
		collision.name = "Collision"
		collision.shape = shape
		body.add_child(collision)
		collision.owner = _root


# --- Exhibición de armas -----------------------------------------------------

const GUNS_DIR := "res://assets/models/weapons/radint_psx_guns/guns/"
const KNIVES_DIR := "res://assets/models/weapons/archive94_knives/"
## Largo real aproximado de cada arma en metros. Los modelos del pack vienen
## todos del mismo tamaño, así que la escala se calcula a partir de esto.
const DISPLAY_GUNS := {
	"usp": 0.2, "usp_v2": 0.2, "mac10": 0.3, "m1897": 1.0, "akm": 0.88,
	"m4a1": 0.84, "aug": 0.79, "xm8": 0.76, "scar": 0.9,
}
const DISPLAY_KNIVES := ["generic_01", "misc_01", "misc_02", "cleaver_01"]


## Mesa con todas las armas importadas, para revisar escala y aspecto.
## Es solo decoración: todavía no se pueden recoger.
func _add_weapon_display() -> void:
	var display := Node3D.new()
	display.name = "WeaponDisplay"
	display.position = Vector3(7, 0, 17)
	_add(display)

	var table := CSGBox3D.new()
	table.name = "Table"
	table.size = Vector3(1.2, 0.9, 6.0)
	table.position = Vector3(0, 0.45, 0)
	table.use_collision = true
	table.material = _tex("grey_dark", Color(0.8, 0.8, 0.8))
	display.add_child(table)
	table.owner = _root

	var z := -2.6
	for gun: String in DISPLAY_GUNS:
		var scene: PackedScene = load(GUNS_DIR + gun + ".glb")
		var item: Node3D = scene.instantiate()
		item.name = gun.to_pascal_case()
		display.add_child(item)
		item.owner = _root
		_fit_on_table(item, DISPLAY_GUNS[gun], Vector3(0, 0.9, z))
		z += 0.6

	var knife_material: Material = load(KNIVES_DIR + "knives_material.tres")
	var x := -0.4
	for knife: String in DISPLAY_KNIVES:
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "Knife" + knife.to_pascal_case()
		mesh_instance.mesh = load(KNIVES_DIR + knife + ".obj")
		mesh_instance.material_override = knife_material
		display.add_child(mesh_instance)
		mesh_instance.owner = _root
		_fit_on_table(mesh_instance, 0.3, Vector3(x, 0.9, 2.75))
		x += 0.27


## Escala el modelo para que su lado más largo mida `length` y lo apoya sobre la mesa.
func _fit_on_table(item: Node3D, length: float, top_center: Vector3) -> void:
	var box := _local_aabb(item, Transform3D.IDENTITY)
	if box.size == Vector3.ZERO:
		item.position = top_center
		return
	var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	var factor := length / longest
	# Gira el modelo para que su lado más largo quede a lo ancho de la mesa (eje X).
	var yaw := PI * 0.5 if box.size.z > box.size.x else 0.0
	item.scale = Vector3.ONE * factor
	item.rotation.y = yaw
	var center := box.get_center() * factor
	center = Basis(Vector3.UP, yaw) * center
	item.position = top_center - Vector3(center.x, box.position.y * factor, center.z)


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


# --- Zona de combate (vida y daño) --------------------------------------------

const PIT_CENTER := Vector3(-24, 0, -27)
const HAZARD_CENTER := Vector3(-14, 0, -27)
const RANGE_TARGETS := [
	Vector3(16, 0, -22), Vector3(19, 0, -25), Vector3(22, 0, -28),
	Vector3(25, 0, -25), Vector3(28, 0, -22),
]


## Galería de tiro con blancos de práctica, una zona de daño y un pozo mortal.
func _add_combat_area() -> void:
	var area := Node3D.new()
	area.name = "CombatArea"
	_add(area)

	# Blancos de práctica mirando hacia la línea de tiro (z = -16).
	var target_script: Script = load("res://scenes/game/practice_target.gd")
	for i in RANGE_TARGETS.size():
		var target := Node3D.new()
		target.name = "PracticeTarget%d" % i
		target.set_script(target_script)
		target.position = RANGE_TARGETS[i]
		area.add_child(target)
		target.owner = _root
	_floor_mark(area, "FiringLine", Vector3(22, 0, -16), Vector3(14, 0.02, 0.3), _tex("yellow"))

	# Zona de daño: 25 de vida por segundo.
	var hazard := _zone(area, "HazardZone", HAZARD_CENTER + Vector3(0, 1, 0), Vector3(4, 2, 4))
	hazard.damage_per_second = 25.0
	_floor_mark(area, "HazardFloor", HAZARD_CENTER, Vector3(4, 0.02, 4), _tex("symbol_skull", Color(1, 0.5, 0.5), false, 1.0))

	# Fondo del pozo: muerte instantánea.
	var pit := _zone(area, "PitKillZone", PIT_CENTER + Vector3(0, -6, 0), Vector3(3, 2, 3))
	pit.instant_kill = true
	pit.cause = &"vacío"
	_floor_mark(area, "PitEdge", PIT_CENTER, Vector3(4.2, 0.02, 4.2), _tex("symbol_no", Color.WHITE, false, 1.0), true)


func _zone(parent: Node, zone_name: String, center: Vector3, size: Vector3) -> DamageZone:
	var zone := DamageZone.new()
	zone.name = zone_name
	zone.position = center
	parent.add_child(zone)
	zone.owner = _root
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	zone.add_child(shape)
	shape.owner = _root
	return zone


## Marca pintada en el suelo (sin colisión). Con `ring`, se deja hueco el centro.
func _floor_mark(parent: Node, mark_name: String, center: Vector3, size: Vector3, material: Material, ring := false) -> void:
	var mark := CSGBox3D.new()
	mark.name = mark_name
	mark.position = center + Vector3(0, size.y * 0.5 + 0.002, 0)
	mark.size = size
	mark.material = material
	parent.add_child(mark)
	mark.owner = _root
	if ring:
		var hole := CSGBox3D.new()
		hole.name = "Hole"
		hole.size = Vector3(size.x - 1.2, size.y + 0.1, size.z - 1.2)
		hole.operation = CSGShape3D.OPERATION_SUBTRACTION
		mark.add_child(hole)
		hole.owner = _root


# --- Puntos de aparición -----------------------------------------------------

## Repartidos por el mapa, mirando hacia el centro. El primero es el de inicio.
const SPAWN_POINTS := [
	Vector3(0, 0.05, 22), Vector3(-26, 0.05, 26), Vector3(14, 0.05, 28),
	Vector3(-28, 0.05, 2), Vector3(28, 0.05, 6), Vector3(-4, 0.05, -26),
	Vector3(16, 0.05, -12), Vector3(-14, 0.05, 8),
]


func _add_spawn_points() -> void:
	var spawns := Node3D.new()
	spawns.name = "SpawnPoints"
	_add(spawns)
	var mark_mat := _tex("trigger", Color(0.6, 0.8, 1.0), false, 1.0)
	for i in SPAWN_POINTS.size():
		var pos: Vector3 = SPAWN_POINTS[i]
		var point := SpawnPoint.new()
		point.name = "Spawn%d" % i
		point.position = pos
		# Mira al centro del mapa (o hacia -Z si está en el centro).
		var to_center := Vector3(-pos.x, 0, -pos.z)
		point.rotation.y = atan2(-to_center.x, -to_center.z) if i > 0 else 0.0
		spawns.add_child(point)
		point.owner = _root
		_floor_mark(spawns, "SpawnMark%d" % i, Vector3(pos.x, 0, pos.z), Vector3(1, 0.02, 1), mark_mat)


# --- Modo de juego -----------------------------------------------------------

## Dexgar's Classic Gun Game con la lista clásica. Se empieza con F3.
func _add_game_mode() -> void:
	# Se carga al ejecutar (y no con su nombre de clase) porque el script usa
	# autoloads, que no existen al compilar esta herramienta.
	var mode: Node = load("res://scripts/game/gun_game_mode.gd").new()
	mode.name = "GunGame"
	mode.set("ladder", load("res://data/gun_game/clasica.tres"))
	_add(mode)


## Objeto "sin modelo" escondido en el edificio (logro "Error 404").
func _add_missing_model() -> void:
	var missing: Node3D = load("res://scenes/game/missing_model.gd").new()
	missing.name = "MissingModel"
	missing.position = Vector3(-18.6, 0.02, -19.6)
	_add(missing)


func _add_net_players() -> void:
	var net: Node = load("res://scripts/game/net_players.gd").new()
	net.name = "NetPlayers"
	_add(net)


# --- Jugador ------------------------------------------------------------------

func _add_player_and_hud() -> void:
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(0, 0.05, 22)
	_add(player)

	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	_add(hud)


func _add(node: Node) -> void:
	_root.add_child(node, true)
	node.owner = _root
