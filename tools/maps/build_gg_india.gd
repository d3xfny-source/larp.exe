extends SceneTree
## Genera el mapa gg_india (scenes/maps/gg_india.tscn), pensado para 1v1 y 2v2.
##
## Uso (desde la carpeta del proyecto):
##   godot --headless --script tools/maps/build_gg_india.gd
##
## Trazado aprobado por Connie (2026-11-27): docs/mapas/gg_india.md. Toma el
## ambiente de un mapa de CS 1.6 que mandó Connie (fuerte de arenisca, arena,
## cajas, plataforma al centro), con trazado y modelos propios.
##
## Las medidas se escriben como en el plano: metros, x hacia el este (0 a 40)
## e y hacia el sur (0 a 28). El mapa tiene simetría de giro de 180 grados:
## casi todo se escribe una vez y `_both()` pone la copia girada. En Godot el
## centro del mapa queda en el origen (y del plano = z).

const OUTPUT := "res://scenes/maps/gg_india.tscn"
const W := 40.0
const H := 28.0

## Alturas (m).
const WALL_H := 6.0
const DECK := 2.4
const DECK_SLAB := 0.2
const PASSAGE_H := DECK - DECK_SLAB
const PARAPET := 0.9
const LOW_WALL := 1.1
const DOME_BASE := 5.4
## El altar está hundido medio metro.
const ALTAR_FLOOR := -0.5

## Pabellón central y sus pasajes.
const PAVILION := Rect2(16, 10, 8, 8)
## Pasaje norte-sur (sala bajo el pabellón) con una columna al centro.
const HALL := Rect2(18.3, 10, 3.4, 8)
const HALL_PILLAR := Rect2(19.4, 13.4, 1.2, 1.2)
## Pasaje oeste (el este es su copia girada): quedan corridos, así no hay
## una línea recta de base a base por debajo del pabellón.
const SIDE_PASSAGE := Rect2(16, 12, 2.3, 2)
## Cuarto del altar, en el bloque noreste del pabellón.
const ALTAR_ROOM := Rect2(22.0, 10.3, 1.7, 3.4)
## Se pasa un poco a la sala y al cuarto: con caras justo en el mismo plano
## el corte de CSG no abre la puerta.
const ALTAR_DOOR := Rect2(21.5, 11.2, 0.7, 1.2)

## Apariciones de Rojo (oeste); Azul es la copia girada. Quedan detrás del
## pabellón para que las bases no se vean.
const RED_SPAWNS := [Vector2(3, 11), Vector2(3, 13), Vector2(3, 15), Vector2(3, 17)]
## Apariciones FFA de una mitad (la otra es la copia girada).
const FFA_SPAWNS := [Vector2(3, 9), Vector2(14, 4.5), Vector2(24, 7.5), Vector2(10, 16.5)]

var _root: Node3D
var _world: CSGCombiner3D
var _materials := {}


func _initialize() -> void:
	_root = Node3D.new()
	_root.name = "GgIndia"
	_add_environment()
	_world = CSGCombiner3D.new()
	_world.name = "World"
	_world.use_collision = true
	_add(_world)
	_add_ground_and_walls()
	_add_doors_and_windows()
	_add_ramparts()
	_add_pavilion()
	_add_stairs()
	_add_cover()
	_add_passages_and_altar_room()
	_add_ladders()
	_add_dome()
	_add_wells_water()
	_add_graffiti()
	_add_altar()
	_add_props()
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

static func rot(r: Rect2) -> Rect2:
	return Rect2(W - r.position.x - r.size.x, H - r.position.y - r.size.y, r.size.x, r.size.y)


static func rot_point(p: Vector2) -> Vector2:
	return Vector2(W - p.x, H - p.y)


static func to_world(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x - W * 0.5, h, p.y - H * 0.5)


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


func _both(parent: Node, block_name: String, r: Rect2, from_h: float, to_h: float,
		material: Material, operation := CSGShape3D.OPERATION_UNION) -> void:
	_block(parent, block_name, r, from_h, to_h, material, operation)
	_block(parent, block_name, rot(r), from_h, to_h, material, operation)


## Cilindro de pie (eje vertical) en un punto del plano.
func _cyl(parent: Node, cyl_name: String, at: Vector2, radius: float, from_h: float, to_h: float,
		material: Material, operation := CSGShape3D.OPERATION_UNION, sides := 16) -> CSGCylinder3D:
	var c := CSGCylinder3D.new()
	c.name = cyl_name
	c.radius = radius
	c.height = to_h - from_h
	c.sides = sides
	c.position = to_world(at, (from_h + to_h) * 0.5)
	c.material = material
	c.operation = operation
	parent.add_child(c, true)
	c.owner = _root
	return c


## Bóveda: cilindro acostado a lo largo de x (`along_x`) o de y del plano.
func _vault(parent: Node, vault_name: String, center: Vector2, length: float, radius: float,
		h: float, along_x: bool, material: Material) -> void:
	var c := CSGCylinder3D.new()
	c.name = vault_name
	c.radius = radius
	c.height = length
	c.sides = 16
	c.position = to_world(center, h)
	c.rotation = Vector3(0, 0, PI * 0.5) if along_x else Vector3(PI * 0.5, 0, 0)
	c.material = material
	c.operation = CSGShape3D.OPERATION_SUBTRACTION
	parent.add_child(c, true)
	c.owner = _root


func _group(group_name: String, parent: Node = null) -> CSGCombiner3D:
	var group := CSGCombiner3D.new()
	group.name = group_name
	(parent if parent != null else _world).add_child(group, true)
	group.owner = _root
	return group


func _add(node: Node) -> void:
	_root.add_child(node, true)
	node.owner = _root


# --- Ambiente: sol fuerte de tarde ----------------------------------------------

func _add_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.22, 0.42, 0.75)
	sky_material.sky_horizon_color = Color(0.78, 0.8, 0.82)
	sky_material.ground_horizon_color = Color(0.72, 0.62, 0.5)
	sky_material.ground_bottom_color = Color(0.45, 0.36, 0.27)
	sky_material.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Luz ambiente cálida: con la del cielo las sombras sobre la arena se
	# veían azules.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.78, 0.68)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.ssao_enabled = true
	env.ssao_intensity = 1.3
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.05
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	_add(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42.0, -55.0, 0.0)
	sun.light_color = Color(1.0, 0.9, 0.76)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 55.0
	_add(sun)


# --- Suelo, muralla, torreones y almenas -----------------------------------------

func _add_ground_and_walls() -> void:
	var sand := _wtex("own/arena", Color.WHITE, 3.0)
	var wall := _sandstone()
	_block(_world, "Ground", Rect2(-2, -2, W + 4, H + 4), -1.0, 0.0, sand)
	_both(_world, "WallNS", Rect2(0, 0, W, 1), 0.0, WALL_H, wall)
	_both(_world, "WallWE", Rect2(0, 1, 1, H - 2), 0.0, WALL_H, wall)
	# Almenas sobre la muralla, cada 2 m.
	var x := 0.5
	while x < W - 1.0:
		_both(_world, "Merlon", Rect2(x, 0, 1, 1), WALL_H, WALL_H + 0.7, wall)
		x += 2.0
	var y := 2.5
	while y < H - 2.0:
		_both(_world, "Merlon", Rect2(0, y, 1, 1), WALL_H, WALL_H + 0.7, wall)
		y += 2.0
	# Torreones redondos en las esquinas (no se suben).
	for p: Vector2 in [Vector2(1.6, 1.6), Vector2(W - 1.6, 1.6)]:
		for pp: Vector2 in [p, rot_point(p)]:
			_cyl(_world, "Tower", pp, 2.4, 0.0, WALL_H + 1.5, wall, CSGShape3D.OPERATION_UNION, 20)
			_cyl(_world, "TowerCap", pp, 2.6, WALL_H + 1.5, WALL_H + 1.8, wall, CSGShape3D.OPERATION_UNION, 20)


## Puertas y ventanas con arco en la muralla: nichos oscuros que no se abren.
func _add_doors_and_windows() -> void:
	var wood := _wtex("wood_dark", Color(0.75, 0.6, 0.45), 1.0)
	var dark := _paint(Color(0.1, 0.08, 0.07))
	# Puerta grande detrás de cada base (muro oeste; la del este es la copia).
	_arch_niche(Rect2(0.8, 13, 0.2, 2), 2.2, true, dark)
	_arch_niche(rot(Rect2(0.8, 13, 0.2, 2)), 2.2, true, dark)
	for r: Rect2 in [Rect2(0.88, 13.05, 0.05, 1.9), rot(Rect2(0.88, 13.05, 0.05, 1.9))]:
		_block(_world, "DoorBoards", r, 0.0, 2.2, wood)
	# Ventanas en la muralla norte (y su copia al sur), arriba del adarve.
	for x: float in [5.0, 13.0, 27.0]:
		var r := Rect2(x, 0.8, 1.2, 0.2)
		_arch_niche(r, 1.0, false, dark, 3.4)
		_arch_niche(rot(r), 1.0, false, dark, 3.4)


## Nicho con arco de medio punto cortado en la muralla. `facing_x` dice si el
## muro corre de norte a sur (oeste/este) o de este a oeste (norte/sur).
func _arch_niche(r: Rect2, straight_h: float, facing_x: bool, mat: Material, from_h := 0.0) -> void:
	_block(_world, "Niche", r, from_h, from_h + straight_h, mat, CSGShape3D.OPERATION_SUBTRACTION)
	var radius := (r.size.y if facing_x else r.size.x) * 0.5
	var c := CSGCylinder3D.new()
	c.name = "NicheArch"
	c.radius = radius
	c.height = r.size.x if facing_x else r.size.y
	c.sides = 16
	c.position = to_world(r.get_center(), from_h + straight_h)
	c.rotation = Vector3(0, 0, PI * 0.5) if facing_x else Vector3(PI * 0.5, 0, 0)
	c.material = mat
	c.operation = CSGShape3D.OPERATION_SUBTRACTION
	_world.add_child(c, true)
	c.owner = _root


# --- Adarves (camino sobre la muralla) ----------------------------------------------

func _add_ramparts() -> void:
	var stone := _wtex("brick_white", Color(0.9, 0.74, 0.55), 2.0)
	_both(_world, "Rampart", Rect2(10, 1, 20, 1.6), 0.0, DECK, stone)


# --- Pabellón central -----------------------------------------------------------------

func _add_pavilion() -> void:
	var stucco := _wtex("stucco_beige", Color(1.0, 0.9, 0.76), 2.5)
	_block(_world, "Pavilion", PAVILION, 0.0, DECK, stucco)
	# Parapetos: todo el borde norte y el oeste desde donde llega la escalera
	# (y sus copias al sur y al este).
	_both(_world, "Parapet", Rect2(PAVILION.position.x, PAVILION.position.y, PAVILION.size.x, 0.3), DECK, DECK + PARAPET, stucco)
	_both(_world, "Parapet", Rect2(PAVILION.position.x, 12, 0.3, 6), DECK, DECK + PARAPET, stucco)
	# Columnas del techo con cúpula.
	var column := _wtex("brick_white", Color(0.95, 0.82, 0.62), 1.5)
	for p: Vector2 in [Vector2(16.5, 10.5), Vector2(23.5, 10.5)]:
		for pp: Vector2 in [p, rot_point(p)]:
			_block(_world, "Column", Rect2(pp - Vector2(0.3, 0.3), Vector2(0.6, 0.6)), DECK, DOME_BASE, column)
	_block(_world, "Roof", PAVILION.grow(0.3), DOME_BASE, DOME_BASE + 0.25, stucco)


func _add_stairs() -> void:
	var stone := _wtex("brick_white", Color(0.88, 0.72, 0.52), 1.5)
	var steps := 12
	for i in steps:
		var r := Rect2(10 + i * 0.5, 10, 0.5, 2)
		_both(_world, "Step", r, 0.0, (i + 1) * DECK / steps, stone)


# --- Cobertura: cajas, muros bajos, pozos y puestos ------------------------------------

func _add_cover() -> void:
	var crate := _wtex("wood_planks", Color(0.9, 0.78, 0.6), 1.6)
	for r: Rect2 in [Rect2(6.2, 5.2, 1.6, 1.6), Rect2(11.2, 21.2, 1.6, 1.6)]:
		_both(_world, "Crate", r, 0.0, 1.6, crate)
	for r: Rect2 in [Rect2(7.8, 5.6, 0.8, 0.8), Rect2(12.8, 21.6, 0.8, 0.8)]:
		_both(_world, "CrateSmall", r, 0.0, 0.8, crate)
	var low := _wtex("brick_white", Color(0.82, 0.66, 0.48), 1.5)
	for r: Rect2 in [Rect2(6, 12, 0.4, 4), Rect2(24, 4, 4, 0.4)]:
		_both(_world, "LowWall", r, 0.0, LOW_WALL, low)
	# Pozos: brocal de piedra hueco.
	var stone := _wtex("stone_dark", Color(1.25, 1.1, 0.9), 1.5)
	for p: Vector2 in [Vector2(30, 9), rot_point(Vector2(30, 9))]:
		_cyl(_world, "Well", p, 1.0, 0.0, 0.9, stone)
		_cyl(_world, "WellHole", p, 0.78, 0.35, 0.95, stone, CSGShape3D.OPERATION_SUBTRACTION)
	# Puestos con toldo: mostrador, cuatro postes y tela.
	var wood := _wtex("wood_dark", Color(0.85, 0.7, 0.55), 1.0)
	var cloth := _paint(Color(0.72, 0.22, 0.14))
	for r: Rect2 in [Rect2(31, 3.4, 3, 2), rot(Rect2(31, 3.4, 3, 2))]:
		var counter := Rect2(r.position.x, r.position.y, r.size.x, 0.6)
		if r.position.y > H * 0.5:
			counter = Rect2(r.position.x, r.end.y - 0.6, r.size.x, 0.6)
		_block(_world, "StallCounter", counter, 0.0, 1.0, wood)
		for c: Vector2 in [r.position, Vector2(r.end.x - 0.12, r.position.y), Vector2(r.position.x, r.end.y - 0.12), r.end - Vector2(0.12, 0.12)]:
			_block(_world, "StallPost", Rect2(c, Vector2(0.12, 0.12)), 0.0, 2.3, wood)
		_block(_world, "Awning", r.grow(0.15), 2.3, 2.38, cloth)


## Pasajes bajo el pabellón y el cuarto hundido del altar (van al final para
## restarse de todo lo anterior).
func _add_passages_and_altar_room() -> void:
	var stucco := _wtex("stucco_beige", Color(0.92, 0.82, 0.68), 2.0)
	_block(_world, "Hall", HALL, 0.0, PASSAGE_H, stucco, CSGShape3D.OPERATION_SUBTRACTION)
	for r: Rect2 in [SIDE_PASSAGE, rot(SIDE_PASSAGE)]:
		_block(_world, "Passage", Rect2(r.position, Vector2(r.size.x, r.size.y)), 0.0, 1.2, stucco, CSGShape3D.OPERATION_SUBTRACTION)
		_vault(_world, "PassageVault", r.get_center(), r.size.x, r.size.y * 0.5, 1.2, true, stucco)
	_block(_world, "HallPillar", HALL_PILLAR, 0.0, PASSAGE_H, _wtex("brick_white", Color(0.95, 0.82, 0.62), 1.5))
	# Cuarto del altar: medio metro hundido, se entra desde la sala.
	var plaster := _wtex("stucco_beige", Color(0.55, 0.52, 0.5), 2.0)
	_block(_world, "AltarRoom", ALTAR_ROOM, ALTAR_FLOOR, PASSAGE_H, plaster, CSGShape3D.OPERATION_SUBTRACTION)
	_block(_world, "AltarDoor", ALTAR_DOOR, 0.0, 2.0, plaster, CSGShape3D.OPERATION_SUBTRACTION)
	_block(_world, "AltarStep", Rect2(ALTAR_ROOM.position.x, ALTAR_DOOR.position.y, 0.3, ALTAR_DOOR.size.y), ALTAR_FLOOR, ALTAR_FLOOR * 0.5, plaster)
	# Mesa del altar (con colisión), contra la pared este.
	var wood := _wtex("wood_dark", Color(0.45, 0.35, 0.3), 1.0)
	_block(_world, "AltarTable", Rect2(23.05, 10.8, 0.6, 2.4), ALTAR_FLOOR, 0.33, wood)
	_block(_world, "AltarCloth", Rect2(23.03, 10.77, 0.65, 2.46), 0.1, 0.35, _paint(Color(0.06, 0.06, 0.07)))


func _add_dome() -> void:
	var stucco := _wtex("stucco_beige", Color(1.0, 0.93, 0.82), 2.0)
	var dome := _group("Dome")
	var sphere := CSGSphere3D.new()
	sphere.name = "Shell"
	sphere.radius = 3.0
	sphere.radial_segments = 24
	sphere.rings = 12
	sphere.position = to_world(PAVILION.get_center(), DOME_BASE + 0.25)
	sphere.material = stucco
	dome.add_child(sphere)
	sphere.owner = _root
	_block(dome, "Cut", PAVILION.grow(1.0), DOME_BASE - 3.0, DOME_BASE + 0.25, stucco, CSGShape3D.OPERATION_SUBTRACTION)
	_cyl(_world, "Finial", PAVILION.get_center(), 0.15, DOME_BASE + 3.2, DOME_BASE + 3.9, _paint(Color(0.8, 0.62, 0.25)), CSGShape3D.OPERATION_UNION, 8)


func _add_ladders() -> void:
	var ladders := Node3D.new()
	ladders.name = "Ladders"
	_add(ladders)
	var red := _paint(Color(0.55, 0.38, 0.22))
	_ladder(ladders, Vector2(10.5, 2.6), Vector2(0, 1), 0.0, DECK, red)
	_ladder(ladders, rot_point(Vector2(10.5, 2.6)), Vector2(0, -1), 0.0, DECK, red)


func _ladder(parent: Node, at: Vector2, out: Vector2, from_h: float, to_h: float, mat: Material) -> void:
	var ladder := Ladder.new()
	ladder.name = "Ladder"
	ladder.height = to_h - from_h
	ladder.position = to_world(at, from_h)
	ladder.rotation.y = atan2(out.x, out.y)
	parent.add_child(ladder, true)
	ladder.owner = _root
	var rails := CSGCombiner3D.new()
	rails.name = "Mesh"
	ladder.add_child(rails)
	rails.owner = _root
	var h := ladder.height + 0.6
	for side: float in [-0.4, 0.4]:
		var rail := CSGBox3D.new()
		rail.size = Vector3(0.07, h, 0.07)
		rail.position = Vector3(side, h * 0.5, 0.08)
		rail.material = mat
		rails.add_child(rail, true)
		rail.owner = _root
	var y := 0.3
	while y < h:
		var rung := CSGBox3D.new()
		rung.size = Vector3(0.8, 0.05, 0.05)
		rung.position = Vector3(0, y, 0.08)
		rung.material = mat
		rails.add_child(rung, true)
		rung.owner = _root
		y += 0.3


func _add_wells_water() -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.12, 0.2, 0.22, 0.85)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.05
	water.metallic = 0.5
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.78
	mesh.bottom_radius = 0.78
	mesh.height = 0.02
	mesh.radial_segments = 16
	for p: Vector2 in [Vector2(30, 9), rot_point(Vector2(30, 9))]:
		var mi := MeshInstance3D.new()
		mi.name = "WellWater"
		mi.mesh = mesh
		mi.material_override = water
		mi.position = to_world(p, 0.5)
		_add(mi)


# --- Grafitis ---------------------------------------------------------------------------

const GRAFFITI_DIR := "res://assets/textures/decals/graffiti/"
## Nombre, punto del plano en la pared, altura del centro, hacia dónde mira
## la pared y ancho en metros.
const GRAFFITI := [
	["larp_logo", Vector2(20, 1), 4.3, Vector2(0, 1), 1.8],
	["godot_logo", Vector2(16, 16), 1.2, Vector2(-1, 0), 1.3],
	["dexgar", Vector2(6, 27), 2.4, Vector2(0, -1), 2.6],
	["muerte", Vector2(21.7, 17), 1.25, Vector2(-1, 0), 1.4],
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
		var quad := _wall_decal(tex, to_world(item[1], item[2]), normal, width, height)
		quad.name = String(item[0]).to_pascal_case()
		group.add_child(quad, true)
		quad.owner = _root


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


# --- Altar hundido -------------------------------------------------------------------------

## Altar de la Santa Muerte en el cuarto hundido bajo el pabellón (pedido de
## Connie con fotos de referencia, 2026-11-27). Modelos propios con figuras
## simples: respaldo con arco ojival y columnas plateadas, figura con manto,
## calavera, corona y guadaña, cuervo sobre una lápida, dos lápidas "RIP",
## tres calaveras apiladas, velas y un cuaderno abierto con la oración, que
## se lee con "usar" (scripts/game/altar_notebook.gd).
func _add_altar() -> void:
	var altar := Node3D.new()
	altar.name = "Altar"
	_add(altar)
	var top := 0.35
	var black := _paint(Color(0.05, 0.05, 0.06))
	var bone := _paint(Color(0.86, 0.83, 0.74))
	var silver := _paint(Color(0.7, 0.7, 0.72))
	silver.metallic = 0.85
	silver.roughness = 0.35
	var grey := _paint(Color(0.32, 0.32, 0.34))
	var white := _paint(Color(0.95, 0.95, 0.93))

	# Respaldo con arco ojival y dos columnas plateadas.
	var back_x := 23.62
	_prim(altar, _box(Vector3(0.04, 1.2, 1.05)), Vector2(back_x, 12.0), top + 0.6, grey)
	for side: float in [-1.0, 1.0]:
		var arch := _prim(altar, _box(Vector3(0.04, 0.08, 0.75)), Vector2(back_x - 0.01, 12.0 + side * 0.25), top + 1.38, silver)
		arch.rotation.x = side * 0.62
		_prim(altar, _cone(0.045, 0.045, 1.15), Vector2(back_x - 0.06, 12.0 + side * 0.47), top + 0.58, silver)
	_prim(altar, _box(Vector3(0.12, 0.08, 1.1)), Vector2(back_x - 0.06, 12.0), top + 0.04, silver)

	# Santa Muerte: manto negro, calavera, corona y guadaña.
	var fig := Vector2(23.35, 12.0)
	_prim(altar, _cone(0.06, 0.2, 0.85), fig, top + 0.43, black)
	_prim(altar, _cone(0.07, 0.12, 0.25), fig, top + 0.92, black)
	_prim(altar, _sphere(0.085), fig + Vector2(-0.03, 0), top + 0.95, bone)
	_prim(altar, _cone(0.075, 0.065, 0.06), fig, top + 1.08, silver)
	_prim(altar, _cone(0.012, 0.012, 1.25), fig + Vector2(-0.12, -0.17), top + 0.62, silver)
	var blade := _prim(altar, _box(Vector3(0.3, 0.025, 0.06)), fig + Vector2(-0.2, -0.17), top + 1.22, silver)
	blade.rotation.z = -0.35

	# Lápidas "RIP" a los lados; un cuervo sobre la de la izquierda.
	for y: float in [11.05, 12.95]:
		_prim(altar, _box(Vector3(0.07, 0.3, 0.24)), Vector2(23.3, y), top + 0.15, grey)
		var cap := _prim(altar, _cone(0.12, 0.12, 0.07), Vector2(23.3, y), top + 0.3, grey)
		cap.rotation.z = PI * 0.5
		var rip := Label3D.new()
		rip.text = "RIP"
		rip.font_size = 32
		rip.pixel_size = 0.0025
		rip.modulate = Color(0.85, 0.85, 0.82)
		rip.outline_size = 0
		rip.position = to_world(Vector2(23.26, y), top + 0.14)
		rip.rotation.y = -PI * 0.5
		altar.add_child(rip)
		rip.owner = _root
	var crow := Vector2(23.3, 11.05)
	_prim(altar, _sphere(0.07), crow, top + 0.42, black)
	_prim(altar, _sphere(0.045), crow + Vector2(-0.05, 0), top + 0.52, black)
	var beak := _prim(altar, _cone(0.0, 0.015, 0.05), crow + Vector2(-0.1, 0), top + 0.52, grey)
	beak.rotation.z = PI * 0.5

	# Tres calaveras apiladas al frente.
	for i in 3:
		_prim(altar, _sphere(0.075), Vector2(23.15, 12.0), top + 0.075 + i * 0.13, bone)

	# Velas.
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color(1.0, 0.75, 0.3)
	for at: Vector2 in [Vector2(23.15, 10.9), Vector2(23.5, 11.45), Vector2(23.5, 12.6), Vector2(23.15, 13.1)]:
		_prim(altar, _cone(0.022, 0.022, 0.16), at, top + 0.08, white)
		_prim(altar, _cone(0.0, 0.011, 0.03), at, top + 0.18, flame)

	# Cuaderno abierto con la oración.
	var notebook: Node3D = load("res://scripts/game/altar_notebook.gd").new()
	notebook.name = "Notebook"
	notebook.position = to_world(Vector2(23.2, 11.5), top + 0.02)
	notebook.rotation.y = -PI * 0.5
	altar.add_child(notebook)
	notebook.owner = _root
	var cover := MeshInstance3D.new()
	cover.name = "Cover"
	cover.mesh = _box(Vector3(0.36, 0.01, 0.25))
	cover.material_override = _paint(Color(0.35, 0.08, 0.08))
	notebook.add_child(cover)
	cover.owner = _root
	var ink := _paint(Color(0.15, 0.15, 0.2))
	for side: float in [-1.0, 1.0]:
		var page := MeshInstance3D.new()
		page.name = "Page"
		page.mesh = _box(Vector3(0.165, 0.01, 0.23))
		page.material_override = _paint(Color(0.95, 0.93, 0.86))
		page.position = Vector3(side * 0.088, 0.01, 0)
		page.rotation.z = -side * 0.06
		notebook.add_child(page, true)
		page.owner = _root
		# Renglones escritos (solo se insinúan; el texto se lee con "usar").
		for i in 7:
			var line := MeshInstance3D.new()
			line.mesh = _box(Vector3(0.11 - (i % 3) * 0.02, 0.002, 0.006))
			line.material_override = ink
			line.position = Vector3(side * 0.088, 0.017 - side * 0.004, -0.09 + i * 0.028)
			line.rotation.z = -side * 0.06
			notebook.add_child(line, true)
			line.owner = _root

	var light := OmniLight3D.new()
	light.name = "AltarLight"
	light.light_color = Color(1.0, 0.68, 0.4)
	light.light_energy = 1.4
	light.omni_range = 3.5
	light.position = to_world(Vector2(22.7, 12.0), 1.4)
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


# --- Objetos con física ---------------------------------------------------------------

func _add_props() -> void:
	var props := Node3D.new()
	props.name = "Props"
	_add(props)
	# Cajas chicas de madera junto a las grandes.
	var crate := _box(Vector3.ONE * 0.6)
	var crate_shape := BoxShape3D.new()
	crate_shape.size = Vector3.ONE * 0.6
	var crate_mat := _wtex("wood_planks", Color(0.9, 0.78, 0.6), 0.6, true)
	for c: Vector3 in [Vector3(5.6, 7.4, 0.3), Vector3(13.4, 23.4, 0.7), Vector3(9.3, 6.0, 1.1)]:
		for pp: Vector2 in [Vector2(c.x, c.y), rot_point(Vector2(c.x, c.y))]:
			_rigid(props, "Crate", crate, crate_shape, crate_mat, 10.0, pp, 0.31, c.z)
	# Cántaros de barro junto a los pozos y los puestos.
	var pot := _cone(0.09, 0.17, 0.5)
	var pot_shape := CylinderShape3D.new()
	pot_shape.radius = 0.16
	pot_shape.height = 0.5
	var clay := _paint(Color(0.66, 0.36, 0.22))
	for c: Vector2 in [Vector2(31.6, 9.6), Vector2(31.4, 8.2), Vector2(30.6, 6.0), Vector2(34.6, 5.2), Vector2(29.3, 10.6)]:
		for pp: Vector2 in [c, rot_point(c)]:
			_rigid(props, "Pot", pot, pot_shape, clay, 3.0, pp, 0.26)
	# Botellas sobre los mostradores de los puestos.
	var bottle := _cone(0.015, 0.04, 0.28)
	var bottle_shape := CylinderShape3D.new()
	bottle_shape.radius = 0.04
	bottle_shape.height = 0.28
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.18, 0.42, 0.2, 0.85)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	for x: float in [31.6, 32.3, 33.1]:
		for pp: Vector2 in [Vector2(x, 3.7), rot_point(Vector2(x, 3.7))]:
			_rigid(props, "Bottle", bottle, bottle_shape, glass, 0.4, pp, 1.0 + 0.145)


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


# --- Apariciones, modo, jugador y red -----------------------------------------------------

func _add_spawn_points() -> void:
	var spawns := Node3D.new()
	spawns.name = "SpawnPoints"
	_add(spawns)
	var i := 0
	for p: Vector2 in FFA_SPAWNS:
		for pp: Vector2 in [p, rot_point(p)]:
			var to_center := Vector2(W * 0.5, H * 0.5) - pp
			_spawn(spawns, "Spawn%d" % i, pp, atan2(-to_center.x, -to_center.y), &"")
			i += 1
	i = 0
	for p: Vector2 in RED_SPAWNS:
		_spawn(spawns, "Red%d" % i, p, atan2(-1.0, 0.0), &"red")
		_spawn(spawns, "Blue%d" % i, rot_point(p), atan2(1.0, 0.0), &"blue")
		i += 1


func _spawn(parent: Node, spawn_name: String, p: Vector2, yaw: float, team: StringName) -> void:
	var point := SpawnPoint.new()
	point.name = spawn_name
	point.team = team
	point.position = to_world(p, 0.05)
	point.rotation.y = yaw
	parent.add_child(point)
	point.owner = _root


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


# --- Materiales -------------------------------------------------------------------------

const WORLD_SHADER := "res://assets/shaders/world_triplanar.gdshader"
const WORLD_TEXTURES := "res://assets/textures/world/"


## Material del mundo. `texture_name` es de Screaming Brain (sbs/) salvo que
## traiga carpeta, como "own/arena".
func _wtex(texture_name: String, tint := Color.WHITE, meters_per_tile := 2.0, object_space := false) -> ShaderMaterial:
	var key := "w_%s_%s_%s_%s" % [texture_name, tint.to_html(), meters_per_tile, object_space]
	if _materials.has(key):
		return _materials[key]
	var path := WORLD_TEXTURES + (texture_name if "/" in texture_name else "sbs/" + texture_name) + ".jpg"
	var mat := ShaderMaterial.new()
	mat.resource_name = texture_name.get_file()
	mat.shader = load(WORLD_SHADER)
	mat.set_shader_parameter("albedo_texture", load(path))
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("meters_per_tile", meters_per_tile)
	mat.set_shader_parameter("object_space", object_space)
	_materials[key] = mat
	return mat


## Arenisca de la muralla: ladrillo claro teñido.
func _sandstone() -> ShaderMaterial:
	return _wtex("brick_white", Color(0.95, 0.78, 0.56), 3.0)


func _paint(color: Color) -> StandardMaterial3D:
	var key := "paint_%s" % color.to_html()
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.6
	_materials[key] = mat
	return mat
