class_name GameModes
## Modos de juego de la alpha (D-037). Cada modo es un conjunto de reglas para
## el Gun Game: cuántos jugadores pide, si hay equipos y a cuántas rondas se
## juega. El host elige el modo al crear el servidor y se lo manda a cada
## cliente al aceptarlo. Las reglas solo se exigen en red: sin red (práctica o
## pantalla dividida) se juega siempre.
##
## Para agregar un modo: una entrada en LIST. Red vs Blue (0.1.32) y 1v1
## (0.1.33) se suman aquí cuando sus reglas estén hechas.

const FFA := &"ffa"
const DEFAULT := FFA

## id -> reglas.
##   name, short: nombre largo y corto (HUD).
##   description: una línea para el menú.
##   min_players: jugadores para poder empezar la partida.
##   max_players: jugadores que caben en el servidor.
##   teams: si hay equipos (rojo y azul).
##   rounds: rondas por partida (gana quien gana más).
const LIST := {
	FFA: {
		"name": "Gun Game FFA",
		"short": "FFA",
		"description": "Todos contra todos: cada baja sube tu arma y gana quien mata con la última.",
		"min_players": 2,
		"max_players": 8,
		"teams": false,
		"rounds": 1,
	},
}


static func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in LIST:
		result.append(id)
	return result


static func has(id: StringName) -> bool:
	return LIST.has(id)


## Las reglas de un modo (las de FFA si el id no existe).
static func info(id: StringName) -> Dictionary:
	return LIST.get(id, LIST[DEFAULT])


static func display_name(id: StringName) -> String:
	return info(id).name


## Por qué no se puede empezar con esa cantidad de jugadores ("" si se puede).
static func start_problem(id: StringName, players: int) -> String:
	var rules := info(id)
	if players < rules.min_players:
		return "%s necesita al menos %d jugadores (hay %d)." % [rules.name, rules.min_players, players]
	if players > rules.max_players:
		return "%s es para %d jugadores como máximo (hay %d)." % [rules.name, rules.max_players, players]
	return ""


## Por qué no puede entrar uno más ("" si puede). `players` cuenta al host.
static func join_problem(id: StringName, players: int) -> String:
	var rules := info(id)
	if players >= rules.max_players:
		return "El servidor juega %s y ya está lleno (%d de %d)." % [rules.name, players, rules.max_players]
	return ""
