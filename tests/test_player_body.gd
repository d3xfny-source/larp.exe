extends SceneTree
## Prueba del cuerpo del jugador (Character_07) y sus animaciones.
##
## Uso: godot --headless --script tests/test_player_body.gd
## Termina con código 0 si todo pasa y 1 si algo falla.

const BODY := "res://scenes/player/player_body.tscn"
const MAP := "res://scenes/maps/test_map.tscn"
const ANIMATIONS := ["idle", "walk", "run", "crouch_idle", "crouch_walk", "jump", "death"]
# Valores de PlayerBody.Team.
const TEAM_NONE := 0
const TEAM_RED := 1
const TEAM_BLUE := 2

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_body()
	await _test_player()
	print("TODAS LAS PRUEBAS PASARON" if _failures == 0 else "%d PRUEBAS FALLARON" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_body() -> void:
	var body: Node3D = (load(BODY) as PackedScene).instantiate()
	root.add_child(body)
	var player: AnimationPlayer = body.get_node("AnimationPlayer")
	for animation: String in ANIMATIONS:
		_check(player.has_animation(animation), "existe la animación %s" % animation)
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var mesh: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[0]
	_check(skeleton.get_bone_count() == 28, "el esqueleto tiene los 28 huesos con peso del modelo")
	# La cabeza del modelo debe quedar a la altura de los ojos del jugador (1,22 m).
	var head := skeleton.find_bone("mixamorig_Head")
	var height := skeleton.get_bone_global_rest(head).origin.y * absf(body.get_node("Model").scale.y)
	_check(absf(height - 1.22) < 0.05, "la cabeza queda a la altura de los ojos (%.2f m)" % height)

	body.update_motion(Vector3.ZERO, true, false)
	_check(body.current_animation() == "idle", "quieto → idle")
	body.update_motion(Vector3(3.6, 0.0, 0.0), true, false)
	_check(body.current_animation() == "walk", "caminando → walk")
	body.update_motion(Vector3(0.0, 0.0, -6.1), true, false)
	_check(body.current_animation() == "run", "corriendo → run")
	body.update_motion(Vector3.ZERO, true, true)
	_check(body.current_animation() == "crouch_idle", "agachado → crouch_idle")
	body.update_motion(Vector3(1.2, 0.0, 0.0), true, true)
	_check(body.current_animation() == "crouch_walk", "agachado moviéndose → crouch_walk")
	body.update_motion(Vector3(0.0, 4.0, 0.0), false, false)
	_check(body.current_animation() == "jump", "en el aire → jump")
	body.play_death()
	body.update_motion(Vector3(3.6, 0.0, 0.0), true, false)
	_check(body.current_animation() == "death", "muerto se queda en death")
	body.reset()
	_check(body.current_animation() == "idle" and not body.is_dead, "al reaparecer vuelve a idle")

	var material: StandardMaterial3D = mesh.material_override
	var plain := material.albedo_texture
	body.set_team(TEAM_RED)
	var red := material.albedo_texture
	body.set_team(TEAM_BLUE)
	var blue := material.albedo_texture
	_check(plain != red and red != blue and blue != plain, "cada equipo tiene su polera (normal, roja, azul)")
	body.set_team(TEAM_NONE)
	body.free()


func _test_player() -> void:
	change_scene_to_file(MAP)
	await _frames(5)
	var player: Node = get_first_node_in_group("player")
	_check(player != null and player.has_node("Body"), "el jugador tiene cuerpo")
	if player == null:
		return
	var mesh: MeshInstance3D = player.get_node("Body").find_children("*", "MeshInstance3D", true, false)[0]
	_check(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "en primera persona solo se ve la sombra del cuerpo")
	_check(InputMap.has_action("third_person"), "existe la acción de tercera persona (F5)")

	player.set_third_person(true)
	await _frames(2)
	var camera: Camera3D = player.get_camera()
	_check(camera.position.length() > 0.5, "en tercera persona la cámara se aleja")
	_check(not player.weapons.visible, "en tercera persona no se ven las armas de primera persona")
	_check(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "en tercera persona se ve el cuerpo")
	player.set_third_person(false)
	await _frames(2)
	_check(camera.position == Vector3.ZERO and player.weapons.visible, "al volver a primera persona todo queda como antes")

	player.health.kill(DamageInfo.make(1000.0, DamageInfo.CAUSE_VOID))
	await _frames(2)
	_check(player.get_node("Body").current_animation() == "death", "al morir el cuerpo cae")
	player.respawn()
	await _frames(2)
	_check(player.get_node("Body").current_animation() != "death", "al reaparecer el cuerpo se levanta")


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  OK    ", label)
	else:
		_failures += 1
		print("  FALLO ", label)
