extends SceneTree
## Prueba automática de Dexgar's Classic Gun Game: lista de armas.
##
## Uso: godot --headless --script tests/test_gun_game.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const LADDER_PATH := "res://data/gun_game/clasica.tres"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_ladder()
	print("")
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_ladder() -> void:
	var ladder := load(LADDER_PATH) as GunGameLadder
	_check(ladder != null, "la lista de armas se carga")
	if ladder == null:
		return
	var errors := ladder.validate()
	_check(errors.is_empty(), "la lista no tiene errores %s" % [errors])
	_check(ladder.level_count() >= 2, "la lista tiene varios niveles (%d)" % ladder.level_count())
	var ids := {}
	for weapon in ladder.weapons:
		ids[weapon.id] = true
	_check(ids.size() == ladder.level_count(), "no hay armas repetidas")
	_check(ladder.melee != null and ladder.melee.is_melee(), "el arma de mano es cuerpo a cuerpo")
	_check(ladder.weapon_at(0) == ladder.weapons[0] and ladder.weapon_at(99) == ladder.weapons[-1], "pedir un nivel fuera de rango da la primera o la última arma")
	_check(ladder.is_last_level(ladder.level_count() - 1) and not ladder.is_last_level(0), "se sabe cuál es el último nivel")
	var broken := GunGameLadder.new()
	_check(not broken.validate().is_empty(), "una lista vacía avisa del error")


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
