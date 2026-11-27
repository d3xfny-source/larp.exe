extends SceneTree
## Genera el mapa gg_azotea (scenes/maps/gg_azotea.tscn), primera versión en
## gris (maqueta) para probar distancias, saltos y apariciones.
##
## Uso (desde la carpeta del proyecto):
##   godot --headless --script tools/maps/build_gg_azotea.gd
##
## Trazado aprobado por Connie (2026-11-27): docs/mapas/gg_azotea.md.
## Inspirado en el ambiente de ankh_morpork de leggie (CS 1.6), con trazado propio.
##
## Las medidas se escriben como en el plano: metros, x hacia el este (0 a 60)
## e y hacia el sur (0 a 60). El mapa tiene simetría de giro de 180 grados:
## casi todo se escribe una vez para la mitad oeste/norte y `_both()` pone la
## copia girada. En Godot el centro del mapa queda en el origen (y del plano = z).

const OUTPUT := "res://scenes/maps/gg_azotea.tscn"
const PROTO_SHADER := "res://assets/shaders/proto_texture.gdshader"
const PROTO_TEXTURES := "res://assets/textures/prototype/"
const SIZE := 60.0

## Alturas (m).
const ROOF := 4.0
const ROOF_SLAB := 0.3
const UPPER_DECK := 6.0
const DECK_LOW := 2.2
const DECK_HIGH := 4.4
const LOW_WALL := 1.2
const DOOR_H := 2.2
const PERIMETER_H := 10.0

## Apariciones FFA de la mitad oeste/norte (la otra mitad es la copia girada).
const FFA_SPAWNS := [
	Vector2(4, 22), Vector2(6, 30), Vector2(4, 38), Vector2(14, 10),
	Vector2(30, 3), Vector2(20, 16.2), Vector2(38.5, 9.5), Vector2(17, 40),
]
## Apariciones de Rojo (oeste). Azul es la copia girada.
const RED_SPAWNS := [
	Vector2(3, 21), Vector2(3, 27), Vector2(3, 33), Vector2(3, 39),
	Vector2(8, 21), Vector2(8, 27), Vector2(8, 33), Vector2(8, 39),
]

var _root: Node3D
var _world: CSGCombiner3D
var _materials := {}
var _lighting: Node


func _initialize() -> void:
	_root = Node3D.new()
	_root.name = "GgAzotea"

	_lighting = Node.new()
	_lighting.name = "Lighting"
	_lighting.set_script(load("res://scripts/game/map_lighting.gd"))
	_add(_lighting)
	_add_environment()
	_add_lights()
	_add_night()
	_world = CSGCombiner3D.new()
	_world.name = "World"
	_world.use_collision = true
	_add(_world)
	_add_ground_and_perimeter()
	_add_lamp_posts()
	_add_north_buildings()
	_add_courtyard()
	_add_scaffold()
	_add_ladders()
	_add_props()
	_add_interior_floors()
	_add_skyline()
	_add_graffiti()
	_add_altar()
	_add_spawn_points()
	_add_game_mode()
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


# --- Plano --------------------------------------------------------------------

## Rectángulo del plano (x, y, ancho, fondo) girado 180 grados.
static func rot(r: Rect2) -> Rect2:
	return Rect2(SIZE - r.position.x - r.size.x, SIZE - r.position.y - r.size.y, r.size.x, r.size.y)


static func rotated_rect(a: Rect2, original: Rect2) -> bool:
	return not a.is_equal_approx(original)


static func rot_point(p: Vector2) -> Vector2:
	return Vector2(SIZE - p.x, SIZE - p.y)


## Punto del plano a mundo (altura `h`).
static func to_world(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x - SIZE * 0.5, h, p.y - SIZE * 0.5)


## Caja desde un rectángulo del plano y un rango de alturas.
func _block(parent: Node, block_name: String, r: Rect2, from_h: float, to_h: float,
		material: Material, operation := CSGShape3D.OPERATION_UNION) -> CSGBox3D:
	var box := CSGBox3D.new()
	box.name = block_name
	box.position = to_world(r.get_center(), (from_h + to_h) * 0.5)
	box.size = Vector3(r.size.x, to_h - from_h, r.size.y)
	box.material = material
	box.operation = operation
	parent.add_child(box, true)
	box.owner = _root
	return box


## La misma caja en su lugar y en el lugar girado.
func _both(parent: Node, block_name: String, r: Rect2, from_h: float, to_h: float,
		material: Material, operation := CSGShape3D.OPERATION_UNION) -> void:
	_block(parent, block_name, r, from_h, to_h, material, operation)
	_block(parent, block_name, rot(r), from_h, to_h, material, operation)


func _group(group_name: String, parent: Node = null) -> CSGCombiner3D:
	var group := CSGCombiner3D.new()
	group.name = group_name
	(parent if parent != null else _world).add_child(group, true)
	group.owner = _root
	return group


# --- Ambiente: nublado de día ------------------------------------------------

func _add_environment() -> void:
	# Cielo nublado de Screaming Brain (CC0), desaturado.
	var sky_material := PanoramaSkyMaterial.new()
	sky_material.panorama = load("res://assets/textures/world/sky/nublado.jpg")
	sky_material.energy_multiplier = 0.8

	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	env.ssao_enabled = true
	env.ssao_intensity = 1.4
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.57, 0.6)
	env.fog_density = 0.0045
	env.fog_aerial_perspective = 0.5
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 0.8

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	_add_light_node("Day", world_env)


func _add_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-58.0, -30.0, 0.0)
	sun.light_color = Color(0.95, 0.95, 1.0)
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	sun.shadow_blur = 2.5
	sun.directional_shadow_max_distance = 70.0
	_add_light_node("Day", sun)


## Agrega un nodo a la luz "Day" o "Night" (MapLighting deja solo una).
func _add_light_node(mode: String, node: Node) -> void:
	var holder := _lighting.get_node_or_null(mode)
	if holder == null:
		holder = Node3D.new()
		holder.name = mode
		_lighting.add_child(holder)
		holder.owner = _root
	holder.add_child(node, true)
	node.owner = _root


## Faroles: postes en el patio (siempre están) y su luz, solo de noche.
const LAMPS := [Vector2(15, 20.5), Vector2(27.2, 15.5), Vector2(12.6, 44.0), Vector2(23.5, 30.5)]


# --- Noche ------------------------------------------------------------------------

func _add_night() -> void:
	var sky_material := PanoramaSkyMaterial.new()
	sky_material.panorama = load("res://assets/textures/world/sky/noche.jpg")
	sky_material.energy_multiplier = 0.35
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.38, 0.55)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.1, 0.16)
	env.fog_density = 0.01
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.85
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	_add_light_node("Night", world_env)

	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-50.0, 140.0, 0.0)
	moon.light_color = Color(0.6, 0.7, 1.0)
	moon.light_energy = 0.22
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 60.0
	_add_light_node("Night", moon)

	# Luz de cada farol (sin sombras para cuidar los FPS).
	for p: Vector2 in LAMPS:
		for pp: Vector2 in [p, rot_point(p)]:
			var lamp := OmniLight3D.new()
			lamp.name = "Lamp"
			lamp.light_color = Color(1.0, 0.78, 0.45)
			lamp.light_energy = 2.2
			lamp.omni_range = 10.0
			lamp.omni_attenuation = 1.4
			lamp.position = to_world(pp, 3.3)
			_add_light_node("Night", lamp)


func _add_lamp_posts() -> void:
	var metal := _wtex("metal_plain", Color(0.2, 0.2, 0.22), 1.0)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.9, 0.7)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.8, 0.5)
	glow.emission_energy_multiplier = 1.5
	var heads := Node3D.new()
	heads.name = "LampHeads"
	_add(heads)
	for p: Vector2 in LAMPS:
		for pp: Vector2 in [p, rot_point(p)]:
			var pole := CSGCylinder3D.new()
			pole.name = "LampPost"
			pole.radius = 0.08
			pole.height = 3.4
			pole.sides = 8
			pole.material = metal
			pole.position = to_world(pp, 1.7)
			_world.add_child(pole, true)
			pole.owner = _root
			_prim(heads, _box(Vector3(0.35, 0.18, 0.35)), pp, 3.45, glow)


# --- Suelo, muro exterior y edificios del borde --------------------------------

func _add_ground_and_perimeter() -> void:
	var concrete := _wtex("concrete", Color(0.52, 0.51, 0.5), 3.0)
	var wall := _wtex("brick_dark", Color(0.85, 0.82, 0.8), 2.5)
	_block(_world, "Ground", Rect2(-2, -2, SIZE + 4, SIZE + 4), -1.0, 0.0, concrete)
	# Muro exterior de 1 m: los edificios del borde se apoyan en él.
	_both(_world, "PerimeterNS", Rect2(0, 0, SIZE, 1), 0.0, PERIMETER_H, wall)
	_both(_world, "PerimeterWE", Rect2(0, 1, 1, SIZE - 2), 0.0, PERIMETER_H, wall)
	# Edificios del borde (no se suben).
	_both(_world, "BrickTower", Rect2(1, 1, 9, 17), 0.0, 12.0, _wtex("brick_red", Color.WHITE, 2.0))
	_both(_world, "StoneHouse", Rect2(49, 1, 10, 17), 0.0, 9.0, _wtex("stone_dark", Color.WHITE, 2.5))


# --- Bodegas del norte (y su copia girada al sur) -----------------------------

func _add_north_buildings() -> void:
	var beige := _wtex("stucco_beige", Color.WHITE, 3.0)
	var white_brick := _wtex("brick_white", Color(1.0, 1.0, 0.98), 2.0)
	var steps := _wtex("concrete", Color(0.6, 0.6, 0.58), 1.5)
	for rotated: bool in [false, true]:
		var suffix := "S" if rotated else "N"
		_stucco_warehouse("StuccoWarehouse" + suffix, rotated, beige, steps)
		_white_building("WhiteBuilding" + suffix, rotated, white_brick)
		_catwalk("Catwalk" + suffix, rotated)


func _r(r: Rect2, rotated: bool) -> Rect2:
	return rot(r) if rotated else r


## Bodega de estuco: azotea a 4 m, cuarto abajo con escalera interior.
func _stucco_warehouse(group_name: String, rotated: bool, mat: Material, step_mat: Material) -> void:
	var g := _group(group_name)
	var sub := CSGShape3D.OPERATION_SUBTRACTION
	_block(g, "Shell", _r(Rect2(10, 1, 16, 13), rotated), 0.0, ROOF, mat)
	_block(g, "RoofCap", _r(Rect2(10, 1, 16, 13), rotated), ROOF - 0.05, ROOF + 0.02, _roof_mat())
	_block(g, "Inside", _r(Rect2(10.3, 1.3, 15.4, 12.4), rotated), 0.0, ROOF - ROOF_SLAB, mat, sub)
	_block(g, "DoorSouthW", _r(Rect2(11.5, 13.5, 1.6, 1), rotated), 0.0, DOOR_H, mat, sub)
	_block(g, "DoorSouthE", _r(Rect2(24, 13.5, 1.6, 1), rotated), 0.0, DOOR_H, mat, sub)
	_block(g, "DoorEast", _r(Rect2(25.5, 9, 1, 1.6), rotated), 0.0, DOOR_H, mat, sub)
	_block(g, "WindowSouth", _r(Rect2(16, 13.5, 3, 1), rotated), 1.1, 2.1, mat, sub)
	# Hueco en el techo sobre la escalera.
	# Llega hasta y 9.5 para que la cabeza no choque con el techo al subir.
	_block(g, "StairHole", _r(Rect2(10.3, 4.5, 2, 5), rotated), ROOF - ROOF_SLAB - 0.1, ROOF + 0.1, mat, sub)
	# 16 peldaños de 25 cm, de sur a norte, pegados al muro oeste.
	for i in 16:
		var top := 0.25 * (i + 1)
		_block(g, "Step%d" % i, _r(Rect2(10.3, 12.5 - 0.5 * (i + 1), 2, 0.5), rotated), 0.0, top, step_mat)
	# Baranda alrededor del hueco y pretil hacia el patio.
	_block(g, "HoleRail", _r(Rect2(12.3, 4.5, 0.15, 5.15), rotated), ROOF, ROOF + 1.0, mat)
	_block(g, "HoleRailS", _r(Rect2(10.3, 9.5, 2.15, 0.15), rotated), ROOF, ROOF + 1.0, mat)
	_block(g, "ParapetW", _r(Rect2(10, 13.75, 11.4, 0.25), rotated), ROOF, ROOF + 0.6, mat)
	_block(g, "ParapetE", _r(Rect2(22.6, 13.75, 3.4, 0.25), rotated), ROOF, ROOF + 0.6, mat)


## Edificio de ladrillo blanco: azotea a 4 m, bodega abajo, cubierta alta a 6 m
## con estanque de agua.
func _white_building(group_name: String, rotated: bool, mat: Material) -> void:
	var g := _group(group_name)
	var sub := CSGShape3D.OPERATION_SUBTRACTION
	_block(g, "Shell", _r(Rect2(34, 1, 15, 11), rotated), 0.0, ROOF, mat)
	_block(g, "RoofCap", _r(Rect2(34, 1, 15, 11), rotated), ROOF - 0.05, ROOF + 0.02, _roof_mat())
	_block(g, "Inside", _r(Rect2(34.3, 1.3, 14.4, 10.4), rotated), 0.0, ROOF - ROOF_SLAB, mat, sub)
	_block(g, "DoorSouthW", _r(Rect2(36, 11.5, 1.6, 1), rotated), 0.0, DOOR_H, mat, sub)
	_block(g, "DoorSouthE", _r(Rect2(45, 11.5, 1.6, 1), rotated), 0.0, DOOR_H, mat, sub)
	_block(g, "DoorWest", _r(Rect2(33.5, 9, 1, 1.6), rotated), 0.0, DOOR_H, mat, sub)
	_block(g, "WindowSouth", _r(Rect2(40, 11.5, 2.5, 1), rotated), 1.1, 2.1, mat, sub)
	_block(g, "UpperDeck", _r(Rect2(42, 1, 7, 5), rotated), ROOF, UPPER_DECK, mat)
	_block(g, "Parapet", _r(Rect2(34, 11.75, 15, 0.25), rotated), ROOF, ROOF + 0.6, mat)
	# Cuarto escondido en la esquina (al sur está el altar; al norte, una
	# bodega con cajas). Solo se entra agachado por una ventila desde el pasaje.
	_block(g, "SecretWallE", _r(Rect2(38.85, 1.3, 0.3, 6.0), rotated), 0.0, ROOF - ROOF_SLAB, mat)
	_block(g, "SecretWallS", _r(Rect2(34.3, 7.0, 4.85, 0.3), rotated), 0.0, ROOF - ROOF_SLAB, mat)
	_block(g, "Vent", _r(Rect2(33.6, 3.5, 1.0, 1.0), rotated), 0.0, 0.85, mat, sub)
	var tank := CSGCylinder3D.new()
	tank.name = "WaterTank"
	tank.radius = 1.0
	tank.height = 2.4
	tank.sides = 16
	var tank_pos := Vector2(47, 3.3)
	if rotated:
		tank_pos = rot_point(tank_pos)
	tank.position = to_world(tank_pos, UPPER_DECK + 1.2)
	tank.material = _wtex("metal_rust", Color.WHITE, 2.0)
	g.add_child(tank, true)
	tank.owner = _root


## Pasarela de vigas negras a 4 m entre las dos azoteas, sobre el pasaje.
func _catwalk(group_name: String, rotated: bool) -> void:
	var g := _group(group_name)
	var beam := _wtex("metal_plain", Color(0.25, 0.25, 0.26), 1.0)
	_block(g, "Deck", _r(Rect2(26, 6, 8, 1.4), rotated), ROOF - 0.15, ROOF, beam)
	_block(g, "RailN", _r(Rect2(26, 6, 8, 0.08), rotated), ROOF, ROOF + 1.0, beam)
	_block(g, "RailS", _r(Rect2(26, 7.32, 8, 0.08), rotated), ROOF, ROOF + 1.0, beam)
	for x: float in [26.0, 30.0, 33.85]:
		_block(g, "Post", _r(Rect2(x, 6, 0.15, 0.15), rotated), 0.0, ROOF - 0.15, beam)


# --- Patio: muros bajos, contenedores, cajas, jardineras, charcos -------------

func _add_courtyard() -> void:
	var g := _group("Courtyard")
	var wall := _wtex("concrete", Color(0.6, 0.59, 0.57), 1.5)
	for r: Rect2 in [Rect2(11.8, 18, 0.4, 2), Rect2(11.8, 24, 0.4, 4), Rect2(11.8, 32, 0.4, 4), Rect2(11.8, 40, 0.4, 2)]:
		_both(g, "LowWall", r, 0.0, LOW_WALL, wall)

	var container := _wtex("metal_corrugated", Color(0.35, 0.48, 0.85), 2.0)
	for r: Rect2 in [Rect2(36, 15, 6, 2.5), Rect2(17, 33, 6, 2.5)]:
		for rr: Rect2 in [r, rot(r)]:
			var c := _group("Container", g)
			_block(c, "Shell", rr, 0.0, 2.6, container)
			# Abierto solo por un extremo (el oeste en la mitad norte): sirve de
			# escondite y no deja ver de punta a punta.
			var open_w := 0.2 if not rotated_rect(rr, r) else -0.1
			var open_e := -0.1 if not rotated_rect(rr, r) else 0.2
			_block(c, "Inside", rr.grow_individual(open_w, -0.1, open_e, -0.1), 0.1, 2.5, container, CSGShape3D.OPERATION_SUBTRACTION)

	var crate := _wtex("wood_planks", Color(0.95, 0.85, 0.7), 1.2)
	var tarp := _wtex("tarp", Color(0.75, 1.0, 0.7), 1.0)
	for r: Rect2 in [Rect2(22, 19, 2, 2), Rect2(19.5, 27, 1.6, 1.6), Rect2(40.5, 9, 2, 2), Rect2(13, 43, 1.5, 1.5)]:
		_both(g, "Crate", r, 0.0, 1.2, crate)
		_both(g, "Tarp", r.grow(0.05), 1.2, 1.3, tarp)

	# Pilas de cajas de dos alturas: cortan las vistas largas de base a base.
	for r: Rect2 in [Rect2(23.5, 23.5, 2, 2), Rect2(33, 38, 2, 2)]:
		_both(g, "CrateStack", r, 0.0, 1.9, crate)
		_both(g, "CrateStackTop", Rect2(r.position + Vector2(0.4, 0.4), Vector2(1.2, 1.2)), 1.9, 2.7, crate)
		_both(g, "Tarp", r.grow(0.05), 1.9, 2.0, tarp)

	var grass := _wtex("grass", Color.WHITE, 2.0)
	for r: Rect2 in [Rect2(13.5, 15, 3.5, 1.4), Rect2(44, 30.5, 3, 1.4)]:
		_both(g, "Planter", r, 0.0, 0.6, grass)

	# Charcos: una lámina de agua apenas sobre el suelo, sin colisión.
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.16, 0.18, 0.2, 0.75)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.04
	water.metallic = 0.6
	var puddles := Node3D.new()
	puddles.name = "Puddles"
	_add(puddles)
	for r: Rect2 in [Rect2(18.5, 22.5, 4, 2.6), Rect2(27, 39.5, 5, 2.6)]:
		for rr: Rect2 in [r, rot(r)]:
			var mesh := PlaneMesh.new()
			mesh.size = rr.size
			var puddle := MeshInstance3D.new()
			puddle.name = "Puddle"
			puddle.mesh = mesh
			puddle.material_override = water
			puddle.position = to_world(rr.get_center(), 0.01)
			puddles.add_child(puddle, true)
			puddle.owner = _root


# --- Andamio central ------------------------------------------------------------

func _add_scaffold() -> void:
	var g := _group("Scaffold")
	var wood := _wtex("wood_planks", Color(1.0, 0.92, 0.8), 1.5)
	var post := _wtex("wood_dark", Color(0.6, 0.55, 0.5), 1.0)
	# Postes del piso bajo (8 x 8 m) y del piso alto (4 x 4 m, al centro).
	for p: Vector2 in [Vector2(26, 26), Vector2(30, 26), Vector2(34, 26), Vector2(26, 30)]:
		for pp: Vector2 in [p, rot_point(p)]:
			_block(g, "Post", Rect2(pp - Vector2(0.15, 0.15), Vector2(0.3, 0.3)), 0.0, DECK_LOW, post)
	for p: Vector2 in [Vector2(28, 28), Vector2(32, 28)]:
		for pp: Vector2 in [p, rot_point(p)]:
			_block(g, "PostHigh", Rect2(pp - Vector2(0.15, 0.15), Vector2(0.3, 0.3)), 0.0, DECK_HIGH, post)
	_block(g, "DeckLow", Rect2(26, 26, 8, 8), DECK_LOW - 0.15, DECK_LOW, wood)
	# Núcleo de cajas apiladas bajo el piso alto: corta la vista de base a base
	# y es la pared donde se apoya la escalera de arriba.
	var stack := _wtex("wood_planks", Color(0.85, 0.75, 0.6), 1.2)
	_block(g, "CrateCore", Rect2(27, 27, 6, 6), 0.0, DECK_LOW - 0.15, stack)
	_block(g, "CrateCoreHigh", Rect2(28, 28, 4, 4), DECK_LOW, DECK_HIGH - 0.15, stack)
	# Tablones detrás de las escaleras que suben desde el suelo.
	_both(g, "LadderBoard", Rect2(29.3, 33.85, 1.4, 0.15), 0.0, DECK_LOW - 0.15, wood)
	_block(g, "DeckHigh", Rect2(28, 28, 4, 4), DECK_HIGH - 0.15, DECK_HIGH, wood)
	# Cajas arriba (cobertura).
	var crate := _wtex("wood_planks", Color(0.9, 0.8, 0.65), 1.2)
	_both(g, "DeckCrate", Rect2(26.4, 31.6, 1.2, 1.2), DECK_LOW, DECK_LOW + 1.0, crate)
	_both(g, "DeckCrate", Rect2(31.2, 26.3, 1.0, 1.0), DECK_LOW, DECK_LOW + 0.8, crate)
	_block(g, "TopCrate", Rect2(29.4, 29.4, 1.2, 1.2), DECK_HIGH, DECK_HIGH + 0.9, crate)


# --- Escaleras de mano rojas --------------------------------------------------

## Cada escalera: pie en el plano, hacia dónde mira (afuera de la pared), alto
## y desde qué altura arranca.
func _add_ladders() -> void:
	var ladders := Node3D.new()
	ladders.name = "Ladders"
	_add(ladders)
	var list := [
		# Patio → azotea de la bodega de estuco (cara sur, mira al sur).
		{"at": Vector2(22, 14), "out": Vector2(0, 1), "from": 0.0, "to": ROOF},
		# Azotea del edificio blanco → cubierta alta (cara sur del bloque alto).
		{"at": Vector2(44, 6), "out": Vector2(0, 1), "from": ROOF, "to": UPPER_DECK},
		# Suelo → piso bajo del andamio (cara sur).
		{"at": Vector2(30, 34), "out": Vector2(0, 1), "from": 0.0, "to": DECK_LOW},
		# Piso bajo → piso alto del andamio (cara oeste del piso alto).
		{"at": Vector2(28, 30), "out": Vector2(-1, 0), "from": DECK_LOW, "to": DECK_HIGH},
	]
	var red := _paint(Color(0.72, 0.08, 0.06))
	for item: Dictionary in list:
		for rotated: bool in [false, true]:
			var at: Vector2 = item.at
			var out: Vector2 = item.out
			if rotated:
				at = rot_point(at)
				out = -out
			_ladder(ladders, at, out, item.from, item.to, red)


func _ladder(parent: Node, at: Vector2, out: Vector2, from_h: float, to_h: float, mat: Material) -> void:
	var ladder := Ladder.new()
	ladder.name = "Ladder"
	ladder.height = to_h - from_h
	ladder.position = to_world(at, from_h)
	# +Z del nodo hacia afuera de la pared.
	ladder.rotation.y = atan2(out.x, out.y)
	parent.add_child(ladder, true)
	ladder.owner = _root
	# Dibujo: dos largueros y peldaños cada 30 cm, separados 5 cm de la pared.
	var rails := CSGCombiner3D.new()
	rails.name = "Mesh"
	ladder.add_child(rails)
	rails.owner = _root
	var h := ladder.height + 0.6
	for side: float in [-0.4, 0.4]:
		var rail := CSGBox3D.new()
		rail.size = Vector3(0.06, h, 0.06)
		rail.position = Vector3(side, h * 0.5, 0.08)
		rail.material = mat
		rails.add_child(rail, true)
		rail.owner = _root
	var y := 0.3
	while y < h:
		var rung := CSGBox3D.new()
		rung.size = Vector3(0.8, 0.04, 0.04)
		rung.position = Vector3(0, y, 0.08)
		rung.material = mat
		rails.add_child(rung, true)
		rung.owner = _root
		y += 0.3


# --- Pisos interiores y rascacielos de fondo -----------------------------------

func _add_interior_floors() -> void:
	var tile := _wtex("tile_floor", Color(0.85, 0.85, 0.85), 2.0)
	var floors := Node3D.new()
	floors.name = "InteriorFloors"
	_add(floors)
	for r: Rect2 in [Rect2(12.3, 1.3, 13.4, 12.4), Rect2(34.3, 1.3, 14.4, 10.4)]:
		for rr: Rect2 in [r, rot(r)]:
			var mesh := PlaneMesh.new()
			mesh.size = rr.size
			var mi := MeshInstance3D.new()
			mi.name = "Floor"
			mi.mesh = mesh
			mi.material_override = tile
			mi.position = to_world(rr.get_center(), 0.005)
			floors.add_child(mi, true)
			mi.owner = _root


## Rascacielos alrededor del mapa: cajas simples sin colisión ni sombras.
func _add_skyline() -> void:
	var skyline := Node3D.new()
	skyline.name = "Skyline"
	_add(skyline)
	var mats := [
		_wtex("concrete", Color(0.4, 0.42, 0.45), 6.0),
		_wtex("brick_white", Color(0.5, 0.5, 0.52), 5.0),
		_wtex("metal_plain", Color(0.42, 0.48, 0.55), 4.0),
		_wtex("stucco_beige", Color(0.55, 0.52, 0.48), 6.0),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 2017
	for i in 36:
		var angle := TAU * i / 36.0 + rng.randf_range(-0.05, 0.05)
		var dist := rng.randf_range(70.0, 110.0)
		var w := rng.randf_range(8.0, 16.0)
		var h := rng.randf_range(16.0, 55.0)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(w, h, rng.randf_range(8.0, 16.0))
		var mi := MeshInstance3D.new()
		mi.name = "Tower"
		mi.mesh = mesh
		mi.material_override = mats[i % mats.size()]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(cos(angle) * dist, h * 0.5 - 2.0, sin(angle) * dist)
		mi.rotation.y = rng.randf_range(-0.3, 0.3)
		skyline.add_child(mi, true)
		mi.owner = _root


# --- Grafitis -------------------------------------------------------------------

const GRAFFITI_DIR := "res://assets/textures/decals/graffiti/"

## Grafitis (tools/art/make_graffiti.py): nombre, punto del plano en la pared,
## altura del centro, hacia dónde mira la pared (en el plano) y ancho en metros.
const GRAFFITI := [
	["godot_logo", Vector2(17.5, 14), 3.0, Vector2(0, 1), 1.6],
	["larp_logo", Vector2(31.5, 33), 1.0, Vector2(0, 1), 1.6],
	["larp_logo", Vector2(40, 15.1), 1.3, Vector2(0, 1), 1.5],
	["larp_logo", Vector2(47.8, 34), 0.6, Vector2(-1, 0), 1.1],
	["claude_code", Vector2(47, 1), 7.2, Vector2(0, 1), 1.6],
	["muerte", Vector2(26, 56.2), 2.3, Vector2(1, 0), 3.6],
	["penis", Vector2(26, 3), 1.5, Vector2(1, 0), 1.0],
	["dexgar", Vector2(30, 32), 3.2, Vector2(0, 1), 2.8],
	["soy_claude", Vector2(46.5, 6), 5.0, Vector2(0, 1), 2.0],
	["fuck_police", Vector2(34, 55), 1.8, Vector2(-1, 0), 3.2],
	["habibi", Vector2(20, 44.9), 1.3, Vector2(0, -1), 1.8],
	["mbape", Vector2(59, 24), 2.4, Vector2(-1, 0), 3.2],
	["siuuu", Vector2(1, 30), 2.6, Vector2(1, 0), 8.0],
	["mo_money", Vector2(42, 46.3), 2.0, Vector2(0, 1), 2.6],
	["ofendiendo", Vector2(41.5, 12), 3.0, Vector2(0, 1), 3.0],
	["pezo", Vector2(18.75, 48), 3.1, Vector2(0, -1), 3.4],
	["tony_mostasa", Vector2(49, 15), 2.0, Vector2(-1, 0), 3.4],
	["satanass", Vector2(50, 44), 1.6, Vector2(-1, 0), 2.0],
	["dino_inodoro", Vector2(10, 16), 2.0, Vector2(1, 0), 3.4],
	["vice_dale", Vector2(5.5, 42), 2.6, Vector2(0, -1), 4.5],
]


func _add_graffiti() -> void:
	var group := Node3D.new()
	group.name = "Graffiti"
	_add(group)
	for item: Array in GRAFFITI:
		var tex: Texture2D = load(GRAFFITI_DIR + item[0] + ".png")
		var normal := Vector3(item[3].x, 0.0, item[3].y)
		var width: float = item[4]
		var height := width * tex.get_height() / tex.get_width()
		var decal := _wall_decal(tex, to_world(item[1], item[2]), normal, width, height)
		decal.name = String(item[0]).to_pascal_case()
		if item[0] == "claude_code":
			# El de Claude Code se usa: da el logro oculto "Vibe Coding Larp".
			var secret: Node3D = load("res://scripts/game/secret_graffiti.gd").new()
			secret.name = "ClaudeCodeSecret"
			secret.transform = decal.transform
			decal.transform = Transform3D.IDENTITY
			decal.name = "Paint"
			group.add_child(secret, true)
			secret.owner = _root
			secret.add_child(decal)
			decal.owner = _root
			continue
		group.add_child(decal, true)
		decal.owner = _root


## Lámina pegada a una pared que mira hacia `normal`, apenas despegada para
## que no parpadee. Se usa un plano con transparencia en vez de un Decal
## porque funciona igual en todos los renderizadores y es más barato.
func _wall_decal(tex: Texture2D, center: Vector3, normal: Vector3, width: float, height: float) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(width, height)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness = 0.85
	mesh.material = mat
	var quad := MeshInstance3D.new()
	quad.mesh = mesh
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var x := Vector3.UP.cross(normal).normalized()
	quad.transform = Transform3D(Basis(x, Vector3.UP, normal), center + normal * 0.012)
	return quad


# --- Altar escondido -------------------------------------------------------------

## Altar de la Santa Muerte en el cuarto escondido de la bodega blanca del sur
## (plano x 21-25,7, y 53-58,7). Modelos propios hechos con figuras simples,
## en el estilo de la época Source: figura con manto negro, corona y globo,
## ángel con alas, mesa con mantel, copas y vasos, velas, búho a los pies,
## focos y una ventana con rejas.
func _add_altar() -> void:
	var altar := Node3D.new()
	altar.name = "Altar"
	_add(altar)
	# Mesa y mantel (con colisión).
	var wood := _wtex("wood_dark", Color(0.7, 0.55, 0.45), 1.0)
	var cloth := _paint(Color(0.92, 0.9, 0.84))
	var g := _group("AltarTable")
	_block(g, "Table", Rect2(21.2, 54.4, 0.9, 3.2), 0.0, 0.85, wood)
	_block(g, "Cloth", Rect2(21.18, 54.35, 0.96, 3.3), 0.6, 0.87, cloth)
	_block(g, "Step", Rect2(21.2, 55.3, 0.5, 1.4), 0.87, 1.15, cloth)
	var table_top := 0.87

	var black := _paint(Color(0.05, 0.05, 0.06))
	var bone := _paint(Color(0.9, 0.87, 0.78))
	var gold := _paint(Color(0.85, 0.65, 0.2))
	gold.metallic = 0.8
	var blue := _paint(Color(0.15, 0.35, 0.7))
	var white := _paint(Color(0.95, 0.95, 0.97))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.8, 0.9, 1.0, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	var brown := _paint(Color(0.42, 0.3, 0.2))
	var yellow := _paint(Color(1.0, 0.8, 0.1))

	# Santa Muerte: manto negro, calavera, corona dorada y globo azul.
	var base := Vector2(21.45, 56.0)
	var y0 := table_top + 0.28
	_prim(altar, _cone(0.05, 0.3, 1.1), base, y0 + 0.55, black)
	_prim(altar, _sphere(0.12), base, y0 + 1.18, bone)
	_prim(altar, _cone(0.06, 0.13, 0.3), base + Vector2(0.03, 0), y0 + 1.1, black)  # capucha
	_prim(altar, _cone(0.11, 0.09, 0.08), base, y0 + 1.34, gold)
	for i in 5:
		var a := TAU * i / 5.0
		_prim(altar, _cone(0.0, 0.02, 0.08), base + Vector2(cos(a), sin(a)) * 0.09, y0 + 1.42, gold)
	_prim(altar, _sphere(0.08), base + Vector2(0.22, 0), y0 + 0.78, blue)
	_prim(altar, _sphere(0.035), base + Vector2(0.22, 0), y0 + 0.88, gold)

	# Ángel con alas.
	var angel := Vector2(21.5, 54.85)
	_prim(altar, _cone(0.04, 0.17, 0.6), angel, table_top + 0.3, white)
	_prim(altar, _sphere(0.07), angel, table_top + 0.68, bone)
	for side: float in [-1.0, 1.0]:
		var wing := _prim(altar, _box(Vector3(0.03, 0.35, 0.22)), angel + Vector2(-0.06, side * 0.14), table_top + 0.55, white)
		wing.rotation.x = side * 0.45

	# Copas y vasos.
	for i in 6:
		var at := Vector2(21.85, 54.7 + i * 0.5)
		if i == 2 or i == 3:
			continue
		if i % 2 == 0:
			_prim(altar, _cone(0.04, 0.03, 0.12), at, table_top + 0.06, glass)
		else:
			_prim(altar, _cone(0.05, 0.015, 0.08), at, table_top + 0.16, glass)
			_prim(altar, _cone(0.005, 0.005, 0.1), at, table_top + 0.06, glass)
	# Velas con llama que brilla.
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color(1.0, 0.75, 0.3)
	for at: Vector2 in [Vector2(21.9, 55.4), Vector2(21.9, 56.6), Vector2(21.4, 57.3), Vector2(21.4, 54.4)]:
		_prim(altar, _cone(0.025, 0.025, 0.18), at, table_top + 0.09, white)
		_prim(altar, _cone(0.0, 0.012, 0.035), at, table_top + 0.2, flame)

	# Búho a los pies del altar.
	var owl := Vector2(22.45, 56.0)
	_prim(altar, _sphere(0.16), owl, 0.16, brown)
	_prim(altar, _sphere(0.11), owl, 0.38, brown)
	for side: float in [-1.0, 1.0]:
		_prim(altar, _sphere(0.035), owl + Vector2(0.09, side * 0.045), 0.4, yellow)
		_prim(altar, _cone(0.0, 0.03, 0.08), owl + Vector2(0.0, side * 0.07), 0.5, brown)

	# Focos en la pared y ventana con rejas en el muro sur.
	var bulb := StandardMaterial3D.new()
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.85, 0.6)
	bulb.emission_energy_multiplier = 3.0
	for at: Vector2 in [Vector2(21.25, 55.0), Vector2(21.25, 57.0)]:
		_prim(altar, _sphere(0.06), at, 2.6, bulb)
	var dark := _paint(Color(0.08, 0.09, 0.12))
	_prim(altar, _box(Vector3(1.4, 1.0, 0.04)), Vector2(23.6, 58.68), 1.8, dark)
	for i in 6:
		_prim(altar, _box(Vector3(0.03, 1.0, 0.03)), Vector2(23.0 + i * 0.24, 58.64), 1.8, black)

	# Luz cálida del cuarto (sin sombras, barata).
	var light := OmniLight3D.new()
	light.name = "AltarLight"
	light.light_color = Color(1.0, 0.7, 0.45)
	light.light_energy = 1.6
	light.omni_range = 4.5
	light.position = to_world(Vector2(22.6, 56.0), 2.3)
	altar.add_child(light)
	light.owner = _root


func _prim(parent: Node, mesh: Mesh, at: Vector2, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = to_world(at, h)
	parent.add_child(mi, true)
	mi.owner = _root
	return mi


static func _cone(top: float, bottom: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 12
	m.rings = 1
	return m


static func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12
	m.rings = 6
	return m


static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


# --- Objetos con física ---------------------------------------------------------

func _add_props() -> void:
	var props := Node3D.new()
	props.name = "Props"
	_add(props)
	# Barriles: se empujan caminando y saltan con los disparos.
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.3
	barrel.bottom_radius = 0.3
	barrel.height = 0.9
	barrel.radial_segments = 12
	var barrel_shape := CylinderShape3D.new()
	barrel_shape.radius = 0.3
	barrel_shape.height = 0.9
	var barrel_mat := _wtex("metal_rust", Color(0.9, 0.8, 0.75), 1.0, true)
	for p: Vector2 in [Vector2(25, 38), Vector2(25.9, 38.4), Vector2(31, 16.5), Vector2(5.5, 41.2)]:
		for pp: Vector2 in [p, rot_point(p)]:
			_rigid(props, "Barrel", barrel, barrel_shape, barrel_mat, 15.0, pp, 0.46)

	# Cajas sueltas de madera (60 cm) junto a las cajas grandes del patio.
	var crate := BoxMesh.new()
	crate.size = Vector3.ONE * 0.6
	var crate_shape := BoxShape3D.new()
	crate_shape.size = crate.size
	var crate_mat := _wtex("wood_planks", Color(0.95, 0.85, 0.7), 0.6, true)
	for c: Vector3 in [Vector3(24.5, 19.6, 0.2), Vector3(24.6, 20.4, 0.9), Vector3(15.1, 43.6, 0.4), Vector3(43.0, 9.6, 1.1)]:
		for pp: Vector2 in [Vector2(c.x, c.y), rot_point(Vector2(c.x, c.y))]:
			_rigid(props, "Crate", crate, crate_shape, crate_mat, 10.0, pp, 0.31, c.z)

	# Cuarto escondido del norte (la otra bodega blanca tiene el altar): solo
	# cajas apiladas, sin copia girada.
	for c: Vector4 in [Vector4(38.1, 1.9, 0.31, 0.0), Vector4(37.4, 1.9, 0.31, 0.3), Vector4(38.1, 1.9, 0.92, 0.6),
			Vector4(38.1, 2.6, 0.31, 1.2), Vector4(36.6, 6.3, 0.31, 0.4), Vector4(35.1, 6.2, 0.31, 0.9)]:
		_rigid(props, "Crate", crate, crate_shape, crate_mat, 10.0, Vector2(c.x, c.y), c.z, c.w)

	# Cajas de cartón: livianas, salen volando.
	var box := BoxMesh.new()
	box.size = Vector3(0.45, 0.35, 0.45)
	var box_shape := BoxShape3D.new()
	box_shape.size = box.size
	var box_mat := _wtex("stucco_beige", Color(0.78, 0.6, 0.4), 0.5, true)
	for c: Vector3 in [Vector3(17.5, 21.5, 0.5), Vector3(18.1, 21.8, 1.2), Vector3(44.6, 25.2, 0.3), Vector3(29.5, 45.5, 0.8)]:
		for pp: Vector2 in [Vector2(c.x, c.y), rot_point(Vector2(c.x, c.y))]:
			_rigid(props, "Box", box, box_shape, box_mat, 2.0, pp, 0.18, c.z)

	# Botellas sobre las cajas tapadas y los muros bajos: caen con un tiro.
	var bottle := CylinderMesh.new()
	bottle.top_radius = 0.015
	bottle.bottom_radius = 0.04
	bottle.height = 0.28
	bottle.radial_segments = 8
	bottle.rings = 1
	var bottle_shape := CylinderShape3D.new()
	bottle_shape.radius = 0.04
	bottle_shape.height = 0.28
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.18, 0.42, 0.2, 0.85)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	glass.metallic = 0.3
	for c: Vector3 in [Vector3(22.7, 19.6, 1.3), Vector3(23.3, 20.2, 1.3), Vector3(19.9, 27.5, 1.3),
			Vector3(12.0, 25.0, LOW_WALL), Vector3(12.0, 25.4, LOW_WALL), Vector3(12.0, 33.6, LOW_WALL)]:
		for pp: Vector2 in [Vector2(c.x, c.y), rot_point(Vector2(c.x, c.y))]:
			_rigid(props, "Bottle", bottle, bottle_shape, glass, 0.4, pp, c.z + 0.145)


## Un objeto con física: se empuja caminando y reacciona a los disparos.
func _rigid(parent: Node3D, node_name: String, mesh: Mesh, shape: Shape3D, mat: Material, mass: float, at: Vector2, y: float, yaw := 0.0) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = node_name
	body.mass = mass
	body.position = to_world(at, y)
	body.rotation.y = yaw
	parent.add_child(body, true)
	body.owner = _root
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.material_override = mat
	body.add_child(mi)
	mi.owner = _root
	var col := CollisionShape3D.new()
	col.name = "Collision"
	col.shape = shape
	body.add_child(col)
	col.owner = _root
	return body


# --- Apariciones --------------------------------------------------------------

func _add_spawn_points() -> void:
	var spawns := Node3D.new()
	spawns.name = "SpawnPoints"
	_add(spawns)
	var i := 0
	for p: Vector2 in FFA_SPAWNS:
		for pp: Vector2 in [p, rot_point(p)]:
			# Mira hacia el centro del mapa.
			var to_center := Vector2(SIZE * 0.5, SIZE * 0.5) - pp
			_spawn(spawns, "Spawn%d" % i, pp, atan2(-to_center.x, -to_center.y), &"")
			i += 1
	i = 0
	for p: Vector2 in RED_SPAWNS:
		# Rojo mira al este, Azul al oeste.
		_spawn(spawns, "Red%d" % i, p, atan2(-1.0, 0.0), &"red")
		_spawn(spawns, "Blue%d" % i, rot_point(p), atan2(1.0, 0.0), &"blue")
		i += 1


func _spawn(parent: Node, spawn_name: String, p: Vector2, yaw: float, team: StringName) -> void:
	var point := SpawnPoint.new()
	point.name = spawn_name
	point.team = team
	# El piso de las bodegas está a la altura del suelo, así que todo va a 0.05 m.
	point.position = to_world(p, 0.05)
	point.rotation.y = yaw
	parent.add_child(point)
	point.owner = _root


# --- Modo, jugador y red --------------------------------------------------------

func _add_game_mode() -> void:
	var mode: Node = load("res://scripts/game/gun_game_mode.gd").new()
	mode.name = "GunGame"
	mode.set("ladder", load("res://data/gun_game/clasica.tres"))
	_add(mode)


func _add_player_and_hud() -> void:
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = to_world(RED_SPAWNS[1], 0.05)
	player.rotation.y = atan2(-1.0, 0.0)
	_add(player)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	_add(hud)


func _add_net_players() -> void:
	var net: Node = load("res://scripts/game/net_players.gd").new()
	net.name = "NetPlayers"
	_add(net)


func _add(node: Node) -> void:
	_root.add_child(node, true)
	node.owner = _root


const WORLD_SHADER := "res://assets/shaders/world_triplanar.gdshader"
const WORLD_TEXTURES := "res://assets/textures/world/sbs/"


## Material del mundo con una textura de Screaming Brain (assets/textures/world/sbs).
func _wtex(texture_name: String, tint := Color.WHITE, meters_per_tile := 2.0, object_space := false) -> ShaderMaterial:
	var key := "w_%s_%s_%s_%s" % [texture_name, tint.to_html(), meters_per_tile, object_space]
	if _materials.has(key):
		return _materials[key]
	var mat := ShaderMaterial.new()
	mat.resource_name = texture_name
	mat.shader = load(WORLD_SHADER)
	mat.set_shader_parameter("albedo_texture", load(WORLD_TEXTURES + texture_name + ".jpg"))
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("meters_per_tile", meters_per_tile)
	mat.set_shader_parameter("object_space", object_space)
	_materials[key] = mat
	return mat


## Azotea: concreto más oscuro, como membrana de techo.
func _roof_mat() -> ShaderMaterial:
	return _wtex("concrete", Color(0.38, 0.37, 0.36), 2.0)


## Pintura lisa (escaleras rojas).
func _paint(color: Color) -> StandardMaterial3D:
	var key := "paint_%s" % color.to_html()
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.6
	_materials[key] = mat
	return mat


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
