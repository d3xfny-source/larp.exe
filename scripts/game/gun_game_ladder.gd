class_name GunGameLadder
extends Resource
## Lista de armas del Gun Game: el orden en que se consiguen las armas.
## Cada lista es un archivo .tres en data/gun_game/ que se edita desde el
## Inspector de Godot: arrastra armas de data/weapons/ a "Weapons" y ordénalas.

## Nombre de la lista (por ejemplo "Clásica").
@export var display_name := ""
## Armas en orden. La primera es con la que empieza todo el mundo y quien
## consigue una baja con la última gana la partida.
@export var weapons: Array[WeaponData] = []
## Bajas necesarias para subir de nivel.
@export_range(1, 10) var kills_per_level := 1
## Arma cuerpo a cuerpo que se lleva siempre además del arma del nivel.
@export var melee: WeaponData
## Si una baja con el arma cuerpo a cuerpo baja un nivel a la víctima.
@export var melee_steals_level := true


func level_count() -> int:
	return weapons.size()


## Arma de un nivel (empieza en 0).
func weapon_at(level: int) -> WeaponData:
	if weapons.is_empty():
		return null
	return weapons[clampi(level, 0, weapons.size() - 1)]


func is_last_level(level: int) -> bool:
	return level >= weapons.size() - 1


## Errores de la lista, para avisar al editarla. Vacío si está bien.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if weapons.is_empty():
		errors.append("La lista no tiene armas.")
	for i in weapons.size():
		if weapons[i] == null:
			errors.append("El nivel %d está vacío." % (i + 1))
	if melee != null and not melee.is_melee():
		errors.append("El arma cuerpo a cuerpo (%s) no es cuerpo a cuerpo." % melee.display_name)
	return errors
