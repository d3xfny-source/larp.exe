@tool
class_name Ladder
extends Node3D
## Escalera de mano. El nodo va al pie de la escalera, pegado a la pared, con
## el eje +Z apuntando hacia afuera (hacia donde está el jugador que sube).
##
## El jugador queda "enganchado" mientras su cuerpo está dentro de la caja
## de la escalera: `width` de ancho, `height` de alto y `depth` hacia afuera.
## Se sube como en los shooters de los 2000: hacia adelante mirando la
## escalera sube, mirando hacia abajo baja, y saltar te suelta.

const GROUP := &"ladders"

## Ancho de la escalera (m).
@export var width := 1.0
## Alto desde el pie hasta arriba del todo (m).
@export var height := 4.0
## Cuánto sobresale la zona de agarre desde la pared (m).
@export var depth := 0.6


func _enter_tree() -> void:
	add_to_group(GROUP)


## Hacia afuera de la pared, en coordenadas de mundo.
func get_out_normal() -> Vector3:
	return global_basis.z.normalized()


## Si el punto (en mundo) está en la zona de agarre. Se deja un margen arriba
## para que al llegar al borde el jugador alcance a pasar por encima.
func has_point(point: Vector3) -> bool:
	var local := global_transform.affine_inverse() * point
	return absf(local.x) <= width * 0.5 \
		and local.y >= -0.2 and local.y <= height + 0.3 \
		and local.z >= -0.05 and local.z <= depth


## La escalera en la que está el cuerpo (de pie, centro y pies), o null.
static func find_at(tree: SceneTree, feet: Vector3, body_height: float) -> Ladder:
	for node in tree.get_nodes_in_group(GROUP):
		var ladder := node as Ladder
		if ladder == null or not ladder.is_inside_tree():
			continue
		if ladder.has_point(feet + Vector3.UP * 0.1) or ladder.has_point(feet + Vector3.UP * body_height * 0.5):
			return ladder
	return null
