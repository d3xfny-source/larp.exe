class_name BotNav
extends NavigationRegion3D
## Malla de navegación de los bots (D-043). Se hornea al cargar el mapa a
## partir de sus colisiones fijas (suelo, paredes, cajas que no se mueven), así
## los mapas no necesitan una malla hecha a mano. En los mapas de ahora tarda
## entre 20 y 80 ms.

const GROUP := &"bot_nav"

var _ready_to_use := false


## La malla del mapa actual, o null si no hay.
static func find(tree: SceneTree) -> BotNav:
	return tree.get_first_node_in_group(GROUP) as BotNav if tree != null else null


func _enter_tree() -> void:
	add_to_group(GROUP)


## Hornea la malla con todo lo que cuelga de `root`.
func bake_from(root: Node) -> void:
	var mesh := NavigationMesh.new()
	# Un poco más ancho y bajo que el jugador, para no rozar las paredes.
	mesh.agent_radius = 0.4
	mesh.agent_height = 1.4
	mesh.agent_max_climb = 0.4
	mesh.agent_max_slope = 45.0
	mesh.cell_size = 0.2
	mesh.cell_height = 0.1
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = 1
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, root)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	navigation_mesh = mesh
	_ready_to_use = mesh.get_polygon_count() > 0


func is_usable() -> bool:
	return _ready_to_use and is_inside_tree()


## Camino de `from` a `to` sobre la malla (vacío si no hay malla).
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if not is_usable():
		return PackedVector3Array([to])
	var map := get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return PackedVector3Array([to])
	return NavigationServer3D.map_get_path(map, from, to, true)


## Un punto al azar de la malla.
func random_point(rng: RandomNumberGenerator) -> Vector3:
	var map := get_navigation_map()
	if is_usable() and NavigationServer3D.map_get_iteration_id(map) > 0:
		return NavigationServer3D.map_get_random_point(map, navigation_layers, true)
	var points := get_tree().get_nodes_in_group(SpawnPoint.GROUP)
	if not points.is_empty():
		return (points[rng.randi_range(0, points.size() - 1)] as Node3D).global_position
	return global_position
