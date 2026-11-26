class_name GunGameLadder
extends Resource
## Lista de armas del Gun Game: el orden en que se consiguen las armas.
## Cada lista es un archivo .tres en data/gun_game/ que se edita desde el
## Inspector de Godot: arrastra armas de data/weapons/ a "Weapons" y ordénalas.
##
## Con "Shuffle Each Round" activo, cada ronda sortea un orden nuevo con
## build_round(): las armas se agrupan por categoría, se barajan dentro de su
## grupo y los grupos van en el orden de "Category Order" (D-022). Con la misma
## semilla sale el mismo orden, así el host podrá mandarlo a los clientes.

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
## Sortear un orden nuevo en cada ronda. Si está apagado se usa "Weapons" tal cual.
@export var shuffle_each_round := true
## Orden de las categorías al sortear (valores de WeaponData.Category).
## Por defecto: Pistol, SMG, Shotgun, Automatic Rifle, Rifle, Melee.
@export var category_order: Array[int] = [0, 1, 2, 3, 4, 5]


## Lista de una ronda: el orden sorteado con esta semilla (o "Weapons" tal
## cual si no se baraja). Devuelve una copia de la lista con ese orden, que es
## la que usa el modo durante la ronda.
func build_round(seed_value: int) -> GunGameLadder:
	var round_ladder := duplicate() as GunGameLadder
	round_ladder.weapons = shuffled_weapons(seed_value) if shuffle_each_round else weapons.duplicate()
	return round_ladder


## Armas agrupadas por categoría en el orden de category_order, barajadas
## dentro de cada categoría. Misma semilla, mismo orden.
func shuffled_weapons(seed_value: int) -> Array[WeaponData]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var result: Array[WeaponData] = []
	for category in category_order:
		var group: Array[WeaponData] = []
		for weapon in weapons:
			if weapon != null and weapon.category == category:
				group.append(weapon)
		# Fisher-Yates con el generador de la semilla (shuffle() usa el global).
		for i in range(group.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp := group[i]
			group[i] = group[j]
			group[j] = tmp
		result.append_array(group)
	return result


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
	for weapon in weapons:
		if weapon == null:
			continue
		if weapon.is_melee() != (weapon.category == WeaponData.Category.MELEE):
			errors.append("%s: un arma cuerpo a cuerpo debe tener la categoría Melee, y solo ella." % weapon.display_name)
		if shuffle_each_round and not weapon.category in category_order:
			errors.append("%s: su categoría (%s) no está en el orden de categorías." % [weapon.display_name, weapon.get_category_name()])
	if shuffle_each_round and (category_order.is_empty() or category_order[-1] != WeaponData.Category.MELEE):
		errors.append("Al sortear, la última categoría tiene que ser Melee (el cuchillo va al final).")
	return errors
