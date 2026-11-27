@tool
class_name SpawnPoint
extends Marker3D
## Punto de aparición. Se coloca en el mapa mirando hacia donde debe mirar el
## jugador al aparecer (eje -Z, como la cámara).

const GROUP := &"spawn_points"
## Radio en el que otro jugador bloquea el punto.
const BLOCK_RADIUS := 1.0

## Bando que puede aparecer aquí. Vacío: cualquiera (FFA). Para Red vs Blue y FBI.
@export var team: StringName = &""
@export var enabled := true


func _enter_tree() -> void:
	add_to_group(GROUP)


## Elige el punto más lejano a los demás jugadores, con algo de azar entre los
## mejores para que no se aparezca siempre en el mismo sitio.
## `others` son las posiciones de los jugadores vivos que hay que evitar.
## Con `for_team` se usan los puntos de ese bando; si el mapa no tiene, los
## puntos sin bando (D-038).
static func pick(tree: SceneTree, others: Array[Vector3] = [], for_team: StringName = &"") -> SpawnPoint:
	var wanted := &""
	if for_team != &"":
		for node in tree.get_nodes_in_group(GROUP):
			var point := node as SpawnPoint
			if point != null and point.enabled and point.team == for_team:
				wanted = for_team
				break
	var candidates: Array[Dictionary] = []
	for node in tree.get_nodes_in_group(GROUP):
		var point := node as SpawnPoint
		if point == null or not point.enabled or not point.is_inside_tree():
			continue
		if point.team != wanted:
			continue
		var nearest := INF
		for pos in others:
			nearest = minf(nearest, pos.distance_to(point.global_position))
		if nearest < BLOCK_RADIUS:
			continue
		candidates.append({"point": point, "score": nearest})
	if candidates.is_empty():
		return null
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	# Entre la mitad más lejana (al menos uno), uno al azar.
	var pool := maxi(1, ceili(candidates.size() / 2.0))
	return candidates[randi() % pool].point


## Rotación horizontal (yaw) con la que se aparece.
func get_spawn_yaw() -> float:
	return global_rotation.y
