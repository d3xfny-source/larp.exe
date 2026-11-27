extends SceneTree
## Prueba automática de las armas: disparo, daño por zona, cadencia, munición,
## recarga, retroceso, escopeta, objetos con física y marcas de impacto.
##
## Uso: godot --headless --script tests/test_weapons.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

var _failures := 0
var _player: CharacterBody3D  # Player (sin tipo de clase: el script usa autoloads)
var _weapons: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/maps/test_map.tscn")
	await _frames(10)
	_player = get_first_node_in_group("player")
	_check(_player != null, "el jugador existe en el mapa")
	if _player == null:
		quit(1)
		return
	_weapons = _player.weapons
	_check(_weapons != null and _weapons.loadout.size() >= 10, "el jugador tiene 9 armas de fuego y el cuchillo")
	_check(_weapons.current != null and _weapons.current.id == &"usp", "empieza con la USP")
	_check(_weapons.get_mag() == 12, "la USP tiene 12 balas en el cargador")
	await _frames(40)

	# Disparo al cuerpo de un blanco a unos 6 m.
	var target: Node3D = current_scene.find_child("PracticeTarget0", true, false)
	var target_health: Health = Health.find_for(target.find_child("BodyHitbox", true, false))
	_teleport(target.global_position + Vector3(0, 0.05, 6))
	await _frames(30)
	_player.start_spawn_protection()
	_aim_at(target.global_position + Vector3(0, 0.84, 0))
	_check(_weapons.try_fire(), "la USP dispara")
	var body_damage := 100.0 - target_health.health
	_check(body_damage > 28.0 and body_damage <= 34.0, "un tiro al cuerpo con la USP quita unos 33 (quitó %.1f)" % body_damage)
	_check(not _player.is_spawn_protected(), "disparar quita la protección de reaparición")
	_check(_weapons.get_mag() == 11, "disparar gasta una bala")
	_check(not _weapons.try_fire(), "la USP no vuelve a disparar antes de su cadencia")
	_check(_player._punch.x > 0.5, "el disparo mueve la cámara hacia arriba (retroceso)")
	target_health.revive()

	# Disparo a la cabeza.
	await _frames(40)
	_aim_at(target.global_position + Vector3(0, 1.235, 0))
	_weapons.try_fire()
	var head_damage := 100.0 - target_health.health
	_check(head_damage > 70.0, "un tiro a la cabeza quita mucho más (quitó %.1f)" % head_damage)
	target_health.revive()

	# Matar al blanco avisa (para la progresión del Gun Game).
	var kills := [0]
	_weapons.killed.connect(func(_t: Health, _i: DamageInfo) -> void: kills[0] += 1)
	for i in 6:
		await _frames(30)
		_aim_at(target.global_position + Vector3(0, 0.84, 0))
		_weapons.try_fire()
		if target_health.is_dead():
			break
	_check(target_health.is_dead() and kills[0] == 1, "matar al blanco avisa una baja")

	# Recarga al vaciar el cargador.
	_weapons.ammo[&"usp"].mag = 0
	_check(not _weapons.try_fire() and _weapons.is_reloading, "sin balas, disparar empieza a recargar")
	await _frames(int(_weapons.current.reload_time * 66) + 5)
	_check(not _weapons.is_reloading and _weapons.get_mag() == 12, "al terminar la recarga el cargador está lleno")
	_check(_weapons.get_reserve() == -1, "la reserva es infinita")

	# Automática: la AKM dispara unas 10 balas por segundo.
	_weapons.equip(4)
	_check(_weapons.current.id == &"akm", "la tecla 5 saca la AKM")
	_check(is_equal_approx(_player.weapon_speed_factor, _weapons.current.move_speed_factor), "el arma cambia la velocidad del jugador")
	await _frames(int(_weapons.current.draw_time * 66) + 5)
	_aim_at(Vector3(22, 3, -32))
	Input.action_press("fire")
	await _frames(66)
	Input.action_release("fire")
	var shots: int = 30 - _weapons.get_mag()
	_check(shots >= 9 and shots <= 11, "la AKM dispara unas 10 balas por segundo (disparó %d)" % shots)
	await _frames(5)
	var decals := current_scene.find_children("*", "Decal", true, false)
	_check(decals.size() > 0, "los disparos dejan marcas en la pared (%d)" % decals.size())
	# Colgadas de una forma CSG la obligarían a rehacerse en cada disparo (D-041).
	_check(decals.all(func(d: Node) -> bool: return not d.get_parent() is CSGShape3D), "las marcas no cuelgan de las formas CSG del mapa")

	# Escopeta: varios perdigones.
	target_health.revive()
	await _frames(int(4.0 * 66))
	_weapons.equip(3)
	await _frames(int(_weapons.current.draw_time * 66) + 5)
	_teleport(target.global_position + Vector3(0, 0.05, 4))
	await _frames(20)
	_aim_at(target.global_position + Vector3(0, 0.84, 0))
	_weapons.try_fire()
	var shotgun_damage := 100.0 - target_health.health
	_check(shotgun_damage > 60.0, "la escopeta a 4 m hace mucho daño (quitó %.1f)" % shotgun_damage)

	# Empujar cajas a tiros.
	var crate: RigidBody3D = current_scene.find_child("Crate5", true, false)
	if crate != null:
		_weapons.equip(4)
		await _frames(int(_weapons.current.draw_time * 66) + 5)
		_teleport(Vector3(crate.global_position.x, 0.05, crate.global_position.z + 5))
		crate.sleeping = false
		await _frames(20)
		_aim_at(crate.global_position)
		var fired: bool = _weapons.try_fire()
		await _frames(2)
		_check(fired and crate.linear_velocity.length() > 0.1, "un disparo empuja una caja (%.2f m/s)" % crate.linear_velocity.length())

	# Cuchillo: cuerpo a cuerpo, brazos animados y bunny hop.
	_weapons.equip(9)
	_check(_weapons.current.id == &"knife" and _weapons.current.is_melee(), "la tecla 0 saca el cuchillo")
	_check(_player.melee_equipped and _player.can_bunnyhop(), "con el cuchillo hay bunny hop")
	_check(current_scene.find_child("MeleeWeapon", true, false) != null, "el cuchillo se ve en la mano de los brazos")
	# Espera a que el blanco se levante (lo mató la escopeta).
	await _frames(int(4.5 * 66))
	_teleport(target.global_position + Vector3(0, 0.05, 1.1))
	await _frames(20)
	_aim_at(target.global_position + Vector3(0, 0.84, 0))
	_check(_weapons.try_fire(), "el cuchillo ataca")
	_check(is_equal_approx(100.0 - target_health.health, 40.0), "un corte quita 40 (quitó %.1f)" % (100.0 - target_health.health))
	await _frames(int(_weapons.current.get_fire_interval() * 66) + 2)
	_aim_at(target.global_position + Vector3(0, 0.84, 0))
	_weapons.try_fire(true)
	_check(target_health.is_dead(), "el ataque fuerte (clic derecho) remata")
	await _frames(int(4.5 * 66))
	_teleport(target.global_position + Vector3(0, 0.05, 3.0))
	await _frames(20)
	_aim_at(target.global_position + Vector3(0, 0.84, 0))
	_weapons.try_fire()
	_check(is_equal_approx(target_health.health, 100.0), "a 3 m el cuchillo no llega")
	_weapons.equip(0)
	_check(not _player.melee_equipped, "al guardar el cuchillo se acaba el bunny hop")

	# Muerto o con el menú abierto no se dispara.
	root.get_node("Settings").menu_open = true
	var mag_before: int = _weapons.get_mag()
	Input.action_press("fire")
	await _frames(30)
	Input.action_release("fire")
	root.get_node("Settings").menu_open = false
	_check(_weapons.get_mag() == mag_before, "con el menú abierto no se dispara")

	print("")
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _aim_at(point: Vector3) -> void:
	_player._update_head(0.0)
	var eye: Vector3 = _player.get_camera().global_position
	var dir := (point - eye).normalized()
	_player._yaw = atan2(-dir.x, -dir.z)
	_player._pitch = asin(dir.y)
	_player._punch = Vector2.ZERO
	_player._update_head(0.0)


func _teleport(pos: Vector3) -> void:
	_player.set_noclip(false)
	_player.global_position = pos
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
