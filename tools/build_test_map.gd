extends SceneTree
## Genera el mapa de prueba scenes/maps/test_map.tscn.
##
## Uso (desde la carpeta del proyecto):
##   godot --headless --script tools/build_test_map.gd
##
## El mapa también se puede editar a mano en Godot después de generarlo.
## Si se vuelve a ejecutar este script, los cambios manuales se pierden.

const OUTPUT := "res://scenes/maps/test_map.tscn"
const DEV_GRID := "res://assets/shaders/dev_grid.gdshader"

var _root: Node3D
var _materials := {}


func _initialize() -> void:
	_root = Node3D.new()
	_root.name = "TestMap"

	_add_environment()
	_add_lights()
	_add_geometry()
	_add_props()
	_add_player_and_hud()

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

	var floor_mat := _grid("floor", Color(0.36, 0.36, 0.35), Color(0.29, 0.29, 0.28), Color(0.21, 0.21, 0.2))
	var wall_mat := _grid("wall", Color(0.5, 0.44, 0.36), Color(0.41, 0.36, 0.29), Color(0.3, 0.26, 0.21))
	var orange_mat := _grid("orange", Color(0.78, 0.42, 0.16), Color(0.62, 0.32, 0.12), Color(0.45, 0.22, 0.08))
	var blue_mat := _grid("blue", Color(0.3, 0.42, 0.58), Color(0.23, 0.33, 0.47), Color(0.16, 0.24, 0.35))
	var dark_mat := _grid("dark", Color(0.28, 0.28, 0.3), Color(0.22, 0.22, 0.24), Color(0.15, 0.15, 0.17))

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
	_box(world, "TunnelLeft", Vector3(2.5, 1.5, -14), Vector3(1, 3, 8), wall_mat)
	_box(world, "TunnelRight", Vector3(5.5, 1.5, -14), Vector3(1, 3, 8), wall_mat)
	_box(world, "TunnelRoof", Vector3(4, 2.0, -14), Vector3(2, 2, 8), wall_mat)

	# Bloques de parkour a distintas alturas.
	var parkour := [
		[Vector3(16, 0.5, 14), Vector3(2, 1, 2)],
		[Vector3(19.5, 0.9, 14), Vector3(2, 1.8, 2)],
		[Vector3(23, 1.4, 14), Vector3(2, 2.8, 2)],
		[Vector3(26.5, 1.9, 17), Vector3(2, 3.8, 2)],
		[Vector3(26.5, 2.4, 21), Vector3(2, 4.8, 2)],
	]
	for i in parkour.size():
		_box(world, "Parkour%d" % i, parkour[i][0], parkour[i][1], orange_mat)

	# Columnas.
	for x: float in [-20.0, -8.0, 8.0, 20.0]:
		_box(world, "Pillar", Vector3(x, 4, 24), Vector3(1.2, 8, 1.2), dark_mat)

	# Edificio con puerta y ventana.
	var building := CSGCombiner3D.new()
	building.name = "Building"
	world.add_child(building)
	building.owner = _root
	_box(building, "Shell", Vector3(-13, 2, -16), Vector3(14, 4, 10), wall_mat)
	_box(building, "Inside", Vector3(-13, 1.85, -16), Vector3(13.4, 3.7, 9.4), wall_mat, CSGShape3D.OPERATION_SUBTRACTION)
	_box(building, "Door", Vector3(-9, 1.1, -10.9), Vector3(1.6, 2.2, 1.0), wall_mat, CSGShape3D.OPERATION_SUBTRACTION)
	_box(building, "Window", Vector3(-15, 1.9, -10.9), Vector3(3, 1.2, 1.0), wall_mat, CSGShape3D.OPERATION_SUBTRACTION)
	_box(world, "BuildingFloor", Vector3(-13, 0.01, -16), Vector3(13.4, 0.02, 9.4), dark_mat)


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


func _grid(key: String, base: Color, line: Color, major: Color) -> ShaderMaterial:
	if _materials.has(key):
		return _materials[key]
	var mat := ShaderMaterial.new()
	mat.resource_name = key
	mat.shader = load(DEV_GRID)
	mat.set_shader_parameter("base_color", base)
	mat.set_shader_parameter("line_color", line)
	mat.set_shader_parameter("major_color", major)
	_materials[key] = mat
	return mat


# --- Objetos con física -------------------------------------------------------

func _add_props() -> void:
	var props := Node3D.new()
	props.name = "Props"
	_add(props)

	var crate_mat := _grid("crate", Color(0.6, 0.45, 0.28), Color(0.45, 0.32, 0.18), Color(0.3, 0.2, 0.1))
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
