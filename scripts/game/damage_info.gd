class_name DamageInfo
extends RefCounted
## Datos de un golpe: cuánto daño, quién lo hizo, con qué y dónde pegó.

## Causas que no vienen de un arma.
const CAUSE_FALL := &"caída"
const CAUSE_VOID := &"vacío"
const CAUSE_HAZARD := &"zona de daño"

var amount := 0.0
## Nodo que causó el daño (un jugador, o null para el mapa).
var attacker: Node = null
## Arma o causa del daño (id del arma o una de las causas de arriba).
var cause: StringName = &""
## Nombre para mostrar de la causa ("AKM"); si está vacío se usa `cause`.
var cause_name := ""
## Zona golpeada: &"head", &"body" o &"legs".
var zone: StringName = &"body"
var position := Vector3.ZERO
var direction := Vector3.ZERO


static func make(amount_: float, cause_: StringName, attacker_: Node = null) -> DamageInfo:
	var info := DamageInfo.new()
	info.amount = amount_
	info.cause = cause_
	info.attacker = attacker_
	return info
