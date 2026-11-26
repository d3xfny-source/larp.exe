extends SceneTree
## Genera las animaciones del modelo de jugador (Character_07) y las guarda
## como AnimationLibrary. Son propias del proyecto: el pack no trae animaciones.
##
## Uso:
##   godot --headless --script tools/art/build_player_anims.gd
##
## Cada pose se escribe en el espacio del personaje (mira hacia +Z, su
## izquierda es +X, arriba es +Y) como giros en grados de cada hueso respecto
## a su padre. El script los pasa al espacio local de cada hueso con la pose de
## descanso del esqueleto, así no hay que pensar en los ejes raros de Mixamo.
##
## Convenciones útiles (pierna o brazo colgando hacia abajo):
##   X negativo = hacia adelante, X positivo = hacia atrás.
##   Columna: X positivo = inclinarse hacia adelante.
##   Brazo izquierdo: Z negativo = pegarlo al cuerpo (el derecho, Z positivo).

const MODEL := "res://assets/models/characters/character_07/character_07.glb"
const OUTPUT := "res://assets/models/characters/character_07/animaciones.tres"
const PREFIX := "mixamorig_"
## Muestras por ciclo en las animaciones que se repiten.
const SAMPLES := 12

var _rest_global: Array[Basis] = []
var _rest_local_pos: Array[Vector3] = []
var _parents: Array[int] = []
var _names: Array[String] = []


func _init() -> void:
	var model: Node = (load(MODEL) as PackedScene).instantiate()
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in skeleton.get_bone_count():
		_names.append(skeleton.get_bone_name(i).trim_prefix(PREFIX))
		_parents.append(skeleton.get_bone_parent(i))
		_rest_global.append(skeleton.get_bone_global_rest(i).basis.orthonormalized())
		_rest_local_pos.append(skeleton.get_bone_rest(i).origin)
	model.free()

	var library := AnimationLibrary.new()
	library.add_animation("idle", _cycle(2.4, _idle_pose))
	library.add_animation("walk", _cycle(0.62, _walk_pose))
	library.add_animation("run", _cycle(0.5, _run_pose))
	library.add_animation("crouch_idle", _cycle(2.4, _crouch_idle_pose))
	library.add_animation("crouch_walk", _cycle(0.9, _crouch_walk_pose))
	library.add_animation("jump", _keys(0.3, [[0.0, _jump_pose(0.0)], [0.3, _jump_pose(1.0)]], false))
	library.add_animation("death", _keys(1.0, [
		[0.0, _death_pose(0.0)],
		[0.25, _death_pose(0.35)],
		[0.65, _death_pose(0.9)],
		[0.8, _death_pose(1.05)],
		[1.0, _death_pose(1.0)],
	], false))
	var err := ResourceSaver.save(library, OUTPUT)
	print("Animaciones guardadas en %s (%s)" % [OUTPUT, error_string(err)])
	quit(0 if err == OK else 1)


# --- Poses -------------------------------------------------------------------
# Cada función devuelve {"bones": {hueso: Vector3 grados}, "hips": Vector3 metros}.

func _base_arms(pose: Dictionary, swing_l := 0.0, swing_r := 0.0, elbow := 12.0) -> void:
	pose["LeftArm"] = Vector3(swing_l, 0.0, -9.0)
	pose["RightArm"] = Vector3(swing_r, 0.0, 9.0)
	pose["LeftForeArm"] = Vector3(-elbow, 0.0, 0.0)
	pose["RightForeArm"] = Vector3(-elbow, 0.0, 0.0)


func _idle_pose(p: float) -> Dictionary:
	var b := {}
	var breath := sin(p)
	_base_arms(b, 2.0 * breath, 2.0 * breath, 10.0)
	b["Spine1"] = Vector3(1.5 * breath, 0.0, 0.0)
	b["Neck"] = Vector3(-1.0 * breath, 0.0, 0.0)
	return {"bones": b, "hips": Vector3(0.0, -0.005 * (1.0 + breath), 0.0)}


func _gait(p: float, thigh: float, knee: float, arm: float, elbow: float, bob: float, lean: float) -> Dictionary:
	var b := {}
	var thigh_l := -thigh * sin(p)
	var thigh_r := thigh * sin(p)
	var knee_l := 6.0 + knee * maxf(0.0, cos(p))
	var knee_r := 6.0 + knee * maxf(0.0, -cos(p))
	b["LeftUpLeg"] = Vector3(thigh_l, 0.0, 0.0)
	b["RightUpLeg"] = Vector3(thigh_r, 0.0, 0.0)
	b["LeftLeg"] = Vector3(knee_l, 0.0, 0.0)
	b["RightLeg"] = Vector3(knee_r, 0.0, 0.0)
	b["LeftFoot"] = Vector3(-(thigh_l + knee_l) * 0.6, 0.0, 0.0)
	b["RightFoot"] = Vector3(-(thigh_r + knee_r) * 0.6, 0.0, 0.0)
	_base_arms(b, arm * sin(p), -arm * sin(p), elbow)
	b["Spine"] = Vector3(lean, 5.0 * sin(p), 0.0)
	b["Spine2"] = Vector3(0.0, 4.0 * sin(p), 0.0)
	b["Neck"] = Vector3(-lean * 0.6, -6.0 * sin(p), 0.0)
	var hips := Vector3(0.0, -bob * sin(p) * sin(p), 0.0)
	return {"bones": b, "hips": hips, "hips_rot": Vector3(0.0, -5.0 * sin(p), 0.0)}


func _walk_pose(p: float) -> Dictionary:
	return _gait(p, 26.0, 40.0, 20.0, 14.0, 0.03, 3.0)


func _run_pose(p: float) -> Dictionary:
	return _gait(p, 42.0, 80.0, 38.0, 75.0, 0.06, 12.0)


func _crouch_base(b: Dictionary) -> Vector3:
	b["LeftUpLeg"] = Vector3(-70.0, 0.0, -4.0)
	b["RightUpLeg"] = Vector3(-70.0, 0.0, 4.0)
	b["LeftLeg"] = Vector3(112.0, 0.0, 0.0)
	b["RightLeg"] = Vector3(112.0, 0.0, 0.0)
	b["LeftFoot"] = Vector3(-42.0, 0.0, 0.0)
	b["RightFoot"] = Vector3(-42.0, 0.0, 0.0)
	b["Spine"] = Vector3(28.0, 0.0, 0.0)
	b["Neck"] = Vector3(-18.0, 0.0, 0.0)
	b["Head"] = Vector3(-8.0, 0.0, 0.0)
	return Vector3(0.0, -0.45, -0.1)


func _crouch_idle_pose(p: float) -> Dictionary:
	var b := {}
	var hips := _crouch_base(b)
	_base_arms(b, -25.0 + 1.5 * sin(p), -25.0 + 1.5 * sin(p), 30.0)
	b["Spine1"] = Vector3(1.5 * sin(p), 0.0, 0.0)
	return {"bones": b, "hips": hips}


func _crouch_walk_pose(p: float) -> Dictionary:
	var b := {}
	var hips := _crouch_base(b)
	var swing := 16.0 * sin(p)
	b["LeftUpLeg"] += Vector3(-swing, 0.0, 0.0)
	b["RightUpLeg"] += Vector3(swing, 0.0, 0.0)
	b["LeftLeg"] += Vector3(10.0 * maxf(0.0, cos(p)), 0.0, 0.0)
	b["RightLeg"] += Vector3(10.0 * maxf(0.0, -cos(p)), 0.0, 0.0)
	b["LeftFoot"] += Vector3(swing * 0.6, 0.0, 0.0)
	b["RightFoot"] += Vector3(-swing * 0.6, 0.0, 0.0)
	_base_arms(b, -25.0 + 8.0 * sin(p), -25.0 - 8.0 * sin(p), 30.0)
	hips.y -= 0.02 * sin(p) * sin(p)
	return {"bones": b, "hips": hips}


## t va de 0 (despegue) a 1 (en el aire, piernas recogidas).
func _jump_pose(t: float) -> Dictionary:
	var b := {}
	b["LeftUpLeg"] = Vector3(lerpf(-10.0, -40.0, t), 0.0, 0.0)
	b["RightUpLeg"] = Vector3(lerpf(-5.0, -12.0, t), 0.0, 0.0)
	b["LeftLeg"] = Vector3(lerpf(15.0, 70.0, t), 0.0, 0.0)
	b["RightLeg"] = Vector3(lerpf(10.0, 35.0, t), 0.0, 0.0)
	b["LeftFoot"] = Vector3(lerpf(-5.0, -15.0, t), 0.0, 0.0)
	b["RightFoot"] = Vector3(-10.0, 0.0, 0.0)
	b["LeftArm"] = Vector3(lerpf(0.0, -20.0, t), 0.0, lerpf(-9.0, 22.0, t))
	b["RightArm"] = Vector3(lerpf(0.0, -10.0, t), 0.0, lerpf(9.0, -22.0, t))
	b["LeftForeArm"] = Vector3(lerpf(-12.0, -35.0, t), 0.0, 0.0)
	b["RightForeArm"] = Vector3(lerpf(-12.0, -35.0, t), 0.0, 0.0)
	b["Spine"] = Vector3(lerpf(2.0, 8.0, t), 0.0, 0.0)
	return {"bones": b, "hips": Vector3.ZERO}


## t: 0 de pie, 0.35 se doblan las rodillas, 1 tendido de espaldas.
func _death_pose(t: float) -> Dictionary:
	var b := {}
	var buckle := clampf(t / 0.35, 0.0, 1.0)
	var fall := clampf((t - 0.35) / 0.65, 0.0, 1.2)
	var legs := buckle * (1.0 - clampf(fall, 0.0, 1.0) * 0.8)
	b["LeftUpLeg"] = Vector3(-35.0 * legs, 0.0, -6.0 * fall)
	b["RightUpLeg"] = Vector3(-25.0 * legs, 0.0, 8.0 * fall)
	b["LeftLeg"] = Vector3(60.0 * legs + 10.0 * fall, 0.0, 0.0)
	b["RightLeg"] = Vector3(45.0 * legs + 15.0 * fall, 0.0, 0.0)
	b["LeftArm"] = Vector3(-15.0 * buckle, 0.0, -9.0 + 70.0 * fall)
	b["RightArm"] = Vector3(-10.0 * buckle, 0.0, 9.0 - 80.0 * fall)
	b["LeftForeArm"] = Vector3(-12.0 - 25.0 * fall, 0.0, 0.0)
	b["RightForeArm"] = Vector3(-12.0 - 15.0 * fall, 0.0, 0.0)
	b["Spine"] = Vector3(15.0 * buckle * (1.0 - clampf(fall, 0.0, 1.0)), 0.0, 0.0)
	b["Neck"] = Vector3(10.0 * fall, 15.0 * fall, 0.0)
	var hips := Vector3(0.0, -0.22 * buckle - 0.66 * clampf(fall, 0.0, 1.0), -0.25 * fall)
	return {"bones": b, "hips": hips, "hips_rot": Vector3(-88.0 * fall, 0.0, 0.0)}


# --- Construcción de las animaciones -----------------------------------------

func _cycle(length: float, pose_func: Callable) -> Animation:
	var keys := []
	for i in SAMPLES:
		var t := length * i / SAMPLES
		keys.append([t, pose_func.call(TAU * i / SAMPLES)])
	keys.append([length, pose_func.call(TAU)])
	return _keys(length, keys, true)


func _keys(length: float, keys: Array, loop: bool) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var rot_tracks := {}
	for i in _names.size():
		var track := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(track, "Skeleton3D:%s%s" % [PREFIX, _names[i]])
		rot_tracks[i] = track
	var pos_track := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pos_track, "Skeleton3D:%sHips" % PREFIX)
	for key in keys:
		var t: float = key[0]
		var pose: Dictionary = key[1]
		var bones: Dictionary = pose.get("bones", {})
		for i in _names.size():
			var degrees: Vector3 = bones.get(_names[i], Vector3.ZERO)
			if i == 0:
				degrees += pose.get("hips_rot", Vector3.ZERO)
			anim.rotation_track_insert_key(rot_tracks[i], t, _local_rotation(i, degrees))
		anim.position_track_insert_key(pos_track, t, _rest_local_pos[0] + pose.get("hips", Vector3.ZERO))
	return anim


## Pasa un giro expresado en el espacio del personaje al espacio local del hueso.
## Si D es el giro, la pose global es D_padre * D * descanso, y como D_padre se
## cancela, el local queda descanso_padre⁻¹ * D * descanso.
func _local_rotation(bone: int, degrees: Vector3) -> Quaternion:
	var r := degrees * PI / 180.0
	var delta := Basis(Vector3.UP, r.y) * Basis(Vector3.RIGHT, r.x) * Basis(Vector3.BACK, r.z)
	var parent := _parents[bone]
	var parent_rest := _rest_global[parent] if parent >= 0 else Basis.IDENTITY
	return (parent_rest.inverse() * delta * _rest_global[bone]).get_rotation_quaternion()
