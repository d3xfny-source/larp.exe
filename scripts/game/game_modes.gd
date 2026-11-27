class_name GameModes
## Modos de juego de la alpha (D-037). Cada modo es un conjunto de reglas para
## el Gun Game: cuántos jugadores pide, si hay equipos y a cuántas rondas se
## juega. El host elige el modo al crear el servidor y se lo manda a cada
## cliente al aceptarlo. Las reglas solo se exigen en red: sin red (práctica o
## pantalla dividida) se juega siempre.
##
## Para agregar un modo: una entrada en LIST.
##
## Equipos (D-038): los bandos son NO_TEAM, RED y BLUE, con los mismos valores
## que PlayerBody.Team para que el color de la polera sea directo.

const FFA := &"ffa"
const RVB := &"rvb"
const DUEL := &"1v1"
const DEFAULT := FFA

const NO_TEAM := 0
const RED := 1
const BLUE := 2
const TEAMS: Array[int] = [RED, BLUE]

## id -> reglas.
##   name, short: nombre largo y corto (HUD).
##   description: una línea para el menú.
##   min_players: jugadores para poder empezar la partida.
##   max_players: jugadores que caben en el servidor.
##   even_players: si para empezar hace falta un número par de jugadores.
##   teams: si hay equipos (rojo y azul).
##   friendly_fire: si las balas dañan a los del propio equipo.
##   kills_per_player: con equipos, bajas que necesita un equipo para ganar
##     por cada jugador del equipo más grande (2 contra 2 y 10: gana con 20).
##   rounds: rondas por partida. Con más de una se juega al mejor de esas
##     rondas: gana quien gana la mayoría (D-040).
##   maps: mapas que se pueden elegir (nombres de Network.MAPS), el primero
##     es el de siempre.
const LIST := {
	FFA: {
		"name": "Gun Game FFA",
		"short": "FFA",
		"description": "Todos contra todos: cada baja sube tu arma y gana quien mata con la última.",
		"min_players": 2,
		"max_players": 8,
		"even_players": false,
		"teams": false,
		"friendly_fire": true,
		"kills_per_player": 0,
		"rounds": 1,
		"maps": ["gg_azotea", "gg_india"],
	},
	RVB: {
		"name": "Red vs Blue",
		"short": "RVB",
		"description": "Rojo contra azul: cada equipo recibe un set de armas al azar y gana el que llega primero a la meta de bajas.",
		"min_players": 4,
		"max_players": 8,
		"even_players": true,
		"teams": true,
		"friendly_fire": false,
		"kills_per_player": 10,
		"rounds": 1,
		"maps": ["gg_azotea", "gg_india"],
	},
	DUEL: {
		"name": "1v1",
		"short": "1V1",
		"description": "Duelo de Gun Game entre dos, al mejor de 3 rondas: gana el primero que gana dos.",
		"min_players": 2,
		"max_players": 2,
		"even_players": false,
		"teams": false,
		"friendly_fire": true,
		"kills_per_player": 0,
		"rounds": 3,
		"maps": ["gg_india", "gg_azotea"],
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
	if rules.even_players and players % 2 != 0:
		return "%s necesita un número par de jugadores (hay %d)." % [rules.name, players]
	return ""


## Por qué una partida empezada ya no puede seguir ("" si puede). Es más
## suave que start_problem: si alguien entra o sale y quedan impares, se sigue.
static func continue_problem(id: StringName, players: int) -> String:
	var rules := info(id)
	if players < rules.min_players:
		return "%s necesita al menos %d jugadores (quedan %d)." % [rules.name, rules.min_players, players]
	return ""


## Rondas que hay que ganar para llevarse la partida (2 de 3).
static func rounds_to_win(id: StringName) -> int:
	return int(info(id).rounds) / 2 + 1


static func maps_for(id: StringName) -> Array:
	return info(id).get("maps", ["gg_azotea"])


static func default_map(id: StringName) -> String:
	return maps_for(id)[0]


static func has_teams(id: StringName) -> bool:
	return info(id).teams


## Bajas que necesita un equipo para ganar, según el tamaño del equipo más grande.
static func team_kill_goal(id: StringName, biggest_team: int) -> int:
	return info(id).kills_per_player * maxi(biggest_team, 1)


static func team_name(team: int) -> String:
	match team:
		RED:
			return "rojo"
		BLUE:
			return "azul"
	return ""


static func team_color(team: int) -> Color:
	match team:
		RED:
			return Color(0.95, 0.25, 0.2)
		BLUE:
			return Color(0.3, 0.55, 1.0)
	return Color.WHITE


## Etiqueta de los puntos de aparición de ese equipo (SpawnPoint.team).
static func spawn_tag(team: int) -> StringName:
	match team:
		RED:
			return &"red"
		BLUE:
			return &"blue"
	return &""


static func other_team(team: int) -> int:
	return BLUE if team == RED else RED


## Por qué no puede entrar uno más ("" si puede). `players` cuenta al host.
static func join_problem(id: StringName, players: int) -> String:
	var rules := info(id)
	if players >= rules.max_players:
		return "El servidor juega %s y ya está lleno (%d de %d)." % [rules.name, players, rules.max_players]
	return ""
