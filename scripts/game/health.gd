class_name Health
extends Node
## Puntos de vida de cualquier cosa que pueda recibir daño: jugadores, blancos
## de práctica y, más adelante, NPC civiles.
##
## Los colisionadores que reciben disparos llevan el metadato `hit_zone`
## ("head", "body" o "legs") y un nodo Health en sí mismos o en algún padre.

signal damaged(amount: float, info: DamageInfo)
signal died(info: DamageInfo)
signal revived

@export var max_health := 100.0

var health := 100.0
## Mientras sea verdadero no se recibe daño (por ejemplo, al reaparecer).
var invulnerable := false


func _ready() -> void:
	health = max_health


func is_dead() -> bool:
	return health <= 0.0


## Aplica daño y devuelve el daño real recibido.
func take_damage(info: DamageInfo) -> float:
	if is_dead() or invulnerable or info.amount <= 0.0:
		return 0.0
	var dealt := minf(info.amount, health)
	health -= dealt
	damaged.emit(dealt, info)
	if health <= 0.0:
		health = 0.0
		died.emit(info)
		if is_inside_tree():
			get_tree().call_group(&"kill_feed", &"report_death", get_parent(), info)
	return dealt


func kill(info: DamageInfo) -> void:
	info.amount = maxf(info.amount, health)
	var was_invulnerable := invulnerable
	invulnerable = false
	take_damage(info)
	invulnerable = was_invulnerable


func revive() -> void:
	health = max_health
	revived.emit()


## Busca el Health de un nodo: en el propio nodo, en sus hijos directos o en sus padres.
static func find_for(node: Node) -> Health:
	while node != null:
		if node is Health:
			return node
		for child in node.get_children():
			if child is Health:
				return child
		node = node.get_parent()
	return null


## Zona del cuerpo del colisionador que recibió el golpe.
static func zone_of(collider: Node) -> StringName:
	return collider.get_meta(&"hit_zone", &"body") if collider != null else &"body"
