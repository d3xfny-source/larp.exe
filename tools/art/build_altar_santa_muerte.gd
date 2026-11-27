extends SceneTree
## Modelo propio del altar de la Santa Muerte de gg_india, hecho a partir de
## la foto que mandó Connie (2026-11-27) y de la iconografía de la Santa
## Muerte: figura de pie con manto y capucha negros, corona, guadaña en la
## mano derecha y globo en la izquierda, balanza colgando del cordón; nicho
## con arco ojival, borde plateado con remaches y columnas caladas; cuervo
## parado sobre una lápida con cruz y calavera; otra lápida negra con RIP;
## tres calaveras apiladas que se tapan los ojos, los oídos y la boca; daga y
## velas. Segunda vuelta (2026-11-27): estatua, calaveras y cuervo rehechos
## mirando la foto de cerca, sin el fantasma, y fondo calado plateado.
##
## Se arma con figuras de CSG (perfiles girados y siluetas extruidas), se
## hornea a mallas y se guarda como escena liviana sin colisión.
##
## Uso (desde la carpeta del proyecto):
##   godot --headless --script tools/art/build_altar_santa_muerte.gd
##
## Ejes del modelo: origen en el centro de la cara de arriba de la mesa, +Z
## hacia quien mira, +Y arriba. Cabe en una mesa de 2,4 × 0,6 m.

const OUTPUT := "res://assets/models/altar/altar_santa_muerte.scn"
const TEX_DIR := "res://assets/models/altar/"

var _root: Node3D
var _work: Node3D
var _mats := {}


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	_work = Node3D.new()
	root.add_child(_work)
	_root = Node3D.new()
	_root.name = "AltarSantaMuerte"

	_shrine()
	_figure()
	_tombstone_cross(Vector3(-0.78, 0, -0.02))
	_tombstone_rip(Vector3(0.78, 0, -0.02))
	_crow(Vector3(-0.78, 0.455, -0.02), -0.7)
	_skull_stack(Vector3(0.0, 0.0, 0.17))
	_dagger(Vector3(0.2, 0.0, 0.1))
	_candles()

	# Los CSG se calculan al cuadro siguiente.
	for i in 3:
		await process_frame
	_bake_all()

	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err == OK:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT.get_base_dir()))
		err = ResourceSaver.save(packed, OUTPUT)
	if err != OK:
		push_error("No se pudo guardar el altar: %s" % error_string(err))
		quit(1)
		return
	print("Altar guardado en ", OUTPUT)
	quit(0)


# --- Piezas -----------------------------------------------------------------------

## Nicho: panel negro con arco ojival, borde plateado con remaches, calado
## plateado detrás de la figura, arco interior con alas, R y P a los lados
## de la cabeza, cuatro columnas y la base plateada.
func _shrine() -> void:
	var g := _part("Shrine")
	var w := 0.96
	var side_h := 0.95
	var rise := 0.42
	# Panel del fondo.
	_extrude(g, _arch(w, side_h, rise, 0.0), 0.03, Vector3(0, 0.1, -0.27), _mat("black"))
	# Calado plateado (venas negras sobre plata) detrás de la figura.
	_box(g, Vector3(0.84, 0.84, 0.008), Vector3(0, 0.1125 + 0.42, -0.238), _mat("silver_lace"))
	# Borde plateado: arco exterior menos el interior.
	var band := CSGCombiner3D.new()
	g.add_child(band)
	_extrude(band, _arch(w, side_h, rise, 0.0), 0.04, Vector3(0, 0.1, -0.23), _mat("silver"))
	_extrude(band, _arch(w, side_h, rise, 0.07), 0.08, Vector3(0, 0.1, -0.21), _mat("silver"), CSGShape3D.OPERATION_SUBTRACTION)
	# Remaches a lo largo del borde.
	for p: Vector2 in _arch_path(w - 0.07, side_h, rise * (w - 0.07) / w, 0.045):
		_sphere(g, 0.011, Vector3(p.x, p.y + 0.1, -0.225), _mat("silver_bright"), CSGShape3D.OPERATION_UNION, 6)
	# Arco interior (sobre el calado) con dos "alas" en punta de flecha.
	var inner := CSGCombiner3D.new()
	g.add_child(inner)
	var inner_y := 0.93
	_extrude(inner, _arch(0.62, 0.14, 0.3, 0.0), 0.015, Vector3(0, inner_y, -0.232), _mat("silver_dark"))
	_extrude(inner, _arch(0.62, 0.14, 0.3, 0.025), 0.05, Vector3(0, inner_y, -0.22), _mat("silver_dark"), CSGShape3D.OPERATION_SUBTRACTION)
	for s: float in [-1.0, 1.0]:
		var wing := PackedVector2Array([Vector2(0.12 * s, 0), Vector2(0.3 * s, 0.03), Vector2(0.36 * s, 0.16),
			Vector2(0.28 * s, 0.1), Vector2(0.17 * s, 0.13)])
		_extrude(g, _ccw(wing), 0.012, Vector3(0, inner_y + 0.03, -0.229), _mat("silver_dark"))
	# R y P a los lados de la cabeza (la calavera hace de I).
	_label(g, "R", Vector3(-0.2, 1.1, -0.224), 0.0028, Color(0.72, 0.72, 0.74))
	_label(g, "P", Vector3(0.2, 1.1, -0.224), 0.0028, Color(0.72, 0.72, 0.74))
	# Base plateada calada con moldura.
	_box(g, Vector3(1.1, 0.1, 0.34), Vector3(0, 0.05, -0.12), _mat("silver_lace"))
	_box(g, Vector3(1.14, 0.025, 0.37), Vector3(0, 0.1, -0.12), _mat("silver"))
	_box(g, Vector3(1.14, 0.025, 0.37), Vector3(0, 0.0125, -0.12), _mat("silver"))
	# Cuatro columnas caladas (dos por lado).
	for x: float in [-0.5, -0.4, 0.4, 0.5]:
		_column(g, Vector3(x, 0.1125, -0.14 if absf(x) > 0.45 else -0.08), 0.86)


## Columna plateada: basa, fuste con anillos y textura calada, capitel.
func _column(parent: Node, at: Vector3, h: float) -> void:
	var profile := PackedVector2Array([
		Vector2(0, 0), Vector2(0.04, 0), Vector2(0.04, 0.03), Vector2(0.03, 0.045),
		Vector2(0.026, 0.06), Vector2(0.026, h - 0.07), Vector2(0.034, h - 0.05),
		Vector2(0.04, h - 0.02), Vector2(0.04, h), Vector2(0, h),
	])
	_spin(parent, profile, at, _mat("silver_dotted"), 16)
	for t: float in [0.32, 0.62]:
		_spin(parent, _ring(0.03, 0.02), at + Vector3(0, h * t, 0), _mat("silver_bright"), 16)


## La Santa Muerte de pie, como la de la foto: figura alta y angosta, manto
## negro brillante que cae casi recto desde la capucha en punta, abierto
## adelante sobre la túnica; calavera gris de cara alargada; corona alta;
## el puño derecho agarra el asta contra el pecho y la mano izquierda sostiene
## el globo; cinturón con la balanza colgando.
func _figure() -> void:
	var g := _part("Figure")
	var base := Vector3(0, 0.1125, -0.1)
	var zs := 0.5
	# Túnica interior: se ve por la abertura del manto.
	var tunic := _spin(g, PackedVector2Array([Vector2(0, 0), Vector2(0.2, 0), Vector2(0.19, 0.3),
		Vector2(0.17, 0.6), Vector2(0.15, 0.8), Vector2(0, 0.8)]), base, _mat("black_robe"), 24)
	tunic.scale = Vector3(1, 1, zs)
	# Manto y capucha en una sola pieza, con la abertura del frente y de la cara.
	var cloak := CSGCombiner3D.new()
	g.add_child(cloak)
	var mantle := _spin(cloak, PackedVector2Array([Vector2(0, 0), Vector2(0.29, 0), Vector2(0.285, 0.03),
		Vector2(0.26, 0.32), Vector2(0.24, 0.62), Vector2(0.225, 0.76), Vector2(0.17, 0.86),
		Vector2(0.12, 0.9), Vector2(0, 0.9)]), base, _mat("black_robe"), 28)
	mantle.scale = Vector3(1, 1, zs)
	var hood := _spin(cloak, PackedVector2Array([Vector2(0, 0.84), Vector2(0.12, 0.86), Vector2(0.135, 0.95),
		Vector2(0.125, 1.03), Vector2(0.095, 1.1), Vector2(0.05, 1.15), Vector2(0.015, 1.18),
		Vector2(0, 1.185)]), base + Vector3(0, 0, -0.01), _mat("black_robe"), 24)
	hood.scale = Vector3(1, 1, 0.85)
	# Pliegues: costillas a los costados del manto.
	for a: float in [-1.3, -1.0, -0.7, 0.7, 1.0, 1.3]:
		var fold := _box(cloak, Vector3(0.016, 0.66, 0.025), base + Vector3(sin(a) * 0.262, 0.36, cos(a) * 0.262 * zs), _mat("black_robe"))
		fold.rotation.y = atan2(sin(a) / 1.0, cos(a) / zs)
		fold.rotation.z = -0.05 * signf(a)
	# Abertura del frente: trapecio angosto arriba.
	var slit := PackedVector2Array([Vector2(-0.1, -0.01), Vector2(0.1, -0.01), Vector2(0.02, 0.78), Vector2(-0.02, 0.78)])
	_extrude(cloak, slit, 0.2, base + Vector3(0, 0, 0.285), _mat("black_robe"), CSGShape3D.OPERATION_SUBTRACTION)
	# Hueco de la cara en la capucha.
	var face_cut := _sphere(cloak, 0.085, base + Vector3(0, 0.99, 0.075), _mat("black_robe"), CSGShape3D.OPERATION_SUBTRACTION)
	face_cut.scale = Vector3(0.95, 1.35, 1.0)
	# Calavera.
	_skull(g, base + Vector3(0, 0.99, 0.035), 0.07, 0.05, _mat("bone_grey"), true)
	# Corona plateada alta, con puntas y piedras.
	var crown_at := base + Vector3(0, 1.125, -0.01)
	_spin(g, _ring(0.068, 0.02), crown_at, _mat("silver_bright"), 16)
	for i in 9:
		var a := TAU * i / 9.0 + PI * 0.5
		var p := crown_at + Vector3(cos(a) * 0.066, 0.0, sin(a) * 0.066)
		_cone(g, 0.0, 0.013, 0.085, p + Vector3(0, 0.05, 0), _mat("silver_bright"))
		_sphere(g, 0.007, p + Vector3(0, 0.095, 0), _mat("silver_bright"), CSGShape3D.OPERATION_UNION, 8)
	_sphere(g, 0.011, crown_at + Vector3(0, 0.02, 0.07), _mat("ruby"), CSGShape3D.OPERATION_UNION, 10)
	# Asta de la guadaña: larga, delante del lado derecho; la hoja queda atrás.
	var staff_x := -0.1
	var staff_z := 0.155
	var staff_bottom := base + Vector3(staff_x, 0.0, staff_z)
	_limb(g, staff_bottom, staff_bottom + Vector3(0, 1.15, 0), 0.011, _mat("silver"))
	_sphere(g, 0.016, staff_bottom + Vector3(0, 1.16, 0), _mat("silver_bright"), CSGShape3D.OPERATION_UNION, 10)
	var blade := PackedVector2Array()
	for i in 11:
		var t := i / 10.0
		blade.append(Vector2(t * 0.2, 0.025 * sin(t * PI) - t * t * 0.06))
	for i in 11:
		var t := 1.0 - i / 10.0
		blade.append(Vector2(t * 0.2, 0.05 * (1.0 - t) * (1.0 - t) + 0.04 * sin(t * PI) - t * t * 0.06 + 0.008))
	var b := _extrude(g, _ccw(blade), 0.006, staff_bottom + Vector3(0.003, 1.08, 0), _mat("silver_bright"))
	b.rotation.y = PI * 0.5
	# Brazo derecho: manga ancha que termina en el puño sobre el asta.
	var r_sh := base + Vector3(-0.17, 0.8, 0.0)
	var r_el := base + Vector3(-0.16, 0.6, 0.04)
	var r_wr := base + Vector3(-0.12, 0.7, 0.135)
	_limb(g, r_sh, r_el, 0.045, _mat("black_robe"))
	_sphere(g, 0.045, r_el, _mat("black_robe"), CSGShape3D.OPERATION_UNION, 10)
	_tube(g, r_el, r_wr, 0.045, 0.058, _mat("black_robe"))
	_fist(g, base + Vector3(staff_x, 0.705, staff_z), _mat("bone_grey"))
	# Brazo izquierdo: la mano sostiene el globo contra el pecho.
	var l_sh := base + Vector3(0.17, 0.8, 0.0)
	var l_el := base + Vector3(0.16, 0.58, 0.04)
	var l_wr := base + Vector3(0.12, 0.64, 0.125)
	_limb(g, l_sh, l_el, 0.045, _mat("black_robe"))
	_sphere(g, 0.045, l_el, _mat("black_robe"), CSGShape3D.OPERATION_UNION, 10)
	_tube(g, l_el, l_wr, 0.045, 0.056, _mat("black_robe"))
	_hand(g, base + Vector3(0.075, 0.645, 0.15), Vector3(-1, 0.35, 0.2), _mat("bone_grey"), Vector3(0, 1, 0.3), 0.95)
	var globe_at := base + Vector3(0.06, 0.69, 0.15)
	_sphere(g, 0.036, globe_at, _mat("globe"), CSGShape3D.OPERATION_UNION, 14)
	_spin(g, _ring(0.038, 0.004), globe_at, _mat("silver_bright"), 14)
	# Cinturón sobre la túnica y balanza colgando.
	var belt_at := base + Vector3(0, 0.43, 0.095)
	_box(g, Vector3(0.13, 0.022, 0.02), belt_at, _mat("silver_dark"))
	_box(g, Vector3(0.03, 0.03, 0.01), belt_at + Vector3(0, 0, 0.012), _mat("silver_bright"))
	var scale_top := belt_at + Vector3(0, -0.07, 0.02)
	_limb(g, belt_at + Vector3(0, -0.012, 0.012), scale_top, 0.004, _mat("silver_dark"))
	_box(g, Vector3(0.13, 0.007, 0.007), scale_top, _mat("silver_bright"))
	for s: float in [-1.0, 1.0]:
		var pan := scale_top + Vector3(0.06 * s, -0.075, 0.0)
		_limb(g, scale_top + Vector3(0.06 * s, 0, 0), pan, 0.0025, _mat("silver_dark"))
		_cone(g, 0.024, 0.012, 0.012, pan, _mat("silver_bright"))


## Lápida gris de bordes redondos con cruz, calavera y RIP; el cuervo se
## para arriba.
func _tombstone_cross(at: Vector3) -> void:
	var g := _part("TombstoneCross")
	var shape := PackedVector2Array([Vector2(-0.16, 0), Vector2(0.16, 0), Vector2(0.16, 0.36)])
	for i in range(1, 8):
		var a := lerpf(0.0, PI, i / 8.0)
		shape.append(Vector2(cos(a) * 0.16, 0.36 + sin(a) * 0.1))
	shape.append(Vector2(-0.16, 0.36))
	_extrude(g, shape, 0.07, at + Vector3(0, 0, 0.035), _mat("stone"))
	# Marco en relieve.
	var frame := CSGCombiner3D.new()
	g.add_child(frame)
	_extrude(frame, _scaled(shape, 0.9, Vector2(0, 0.02)), 0.01, at + Vector3(0, 0, 0.045), _mat("stone_light"))
	_extrude(frame, _scaled(shape, 0.8, Vector2(0, 0.04)), 0.03, at + Vector3(0, 0, 0.06), _mat("stone_light"), CSGShape3D.OPERATION_SUBTRACTION)
	# Cruz.
	_box(g, Vector3(0.022, 0.13, 0.015), at + Vector3(0, 0.34, 0.04), _mat("stone_dark"))
	_box(g, Vector3(0.08, 0.022, 0.015), at + Vector3(0, 0.37, 0.04), _mat("stone_dark"))
	# RIP grande y calavera abajo.
	_label(g, "RIP", at + Vector3(0, 0.22, 0.042), 0.0032, Color(0.92, 0.92, 0.9))
	_skull(g, at + Vector3(0.02, 0.09, 0.02), 0.045, 0.25, _mat("bone_stack"), false)


## Lápida negra de punta ojival con marco y RIP, sin adornos.
func _tombstone_rip(at: Vector3) -> void:
	var g := _part("TombstoneRip")
	var shape := PackedVector2Array([Vector2(-0.17, 0), Vector2(0.17, 0), Vector2(0.17, 0.05), Vector2(0.15, 0.06),
		Vector2(0.15, 0.38), Vector2(0.11, 0.45), Vector2(0.05, 0.5), Vector2(0, 0.52),
		Vector2(-0.05, 0.5), Vector2(-0.11, 0.45), Vector2(-0.15, 0.38), Vector2(-0.15, 0.06), Vector2(-0.17, 0.05)])
	_extrude(g, shape, 0.08, at + Vector3(0, 0, 0.04), _mat("stone_black"))
	var frame := CSGCombiner3D.new()
	g.add_child(frame)
	_extrude(frame, _scaled(shape, 0.88, Vector2(0, 0.03)), 0.01, at + Vector3(0, 0, 0.05), _mat("stone_dark"))
	_extrude(frame, _scaled(shape, 0.78, Vector2(0, 0.05)), 0.03, at + Vector3(0, 0, 0.065), _mat("stone_dark"), CSGShape3D.OPERATION_SUBTRACTION)
	_label(g, "RIP", at + Vector3(0, 0.2, 0.05), 0.0036, Color(0.55, 0.55, 0.57))


## Cuervo negro parado sobre la lápida, derecho, con la cola cayendo atrás.
func _crow(at: Vector3, turn: float) -> void:
	var g := _part("Crow")
	var n := Node3D.new()
	n.position = at
	n.rotation.y = turn
	g.add_child(n)
	var body := _sphere(n, 0.05, Vector3(0, 0.075, 0), _mat("feathers"))
	body.scale = Vector3(0.9, 1.45, 1.05)
	body.rotation.x = 0.2
	var chest := _sphere(n, 0.04, Vector3(0, 0.085, 0.022), _mat("feathers"))
	chest.scale = Vector3(1.0, 1.2, 1.0)
	var head := _sphere(n, 0.034, Vector3(0, 0.16, 0.03), _mat("feathers"))
	head.scale = Vector3(0.95, 1.0, 1.1)
	var beak := _cone(n, 0.0, 0.012, 0.048, Vector3(0, 0.153, 0.078), _mat("beak"))
	beak.rotation.x = PI * 0.5 + 0.2
	for s: float in [-1.0, 1.0]:
		_sphere(n, 0.0055, Vector3(0.024 * s, 0.168, 0.05), _mat("eye"), CSGShape3D.OPERATION_UNION, 8)
		var wing := _sphere(n, 0.05, Vector3(0.04 * s, 0.065, -0.02), _mat("feathers"))
		wing.scale = Vector3(0.24, 1.35, 0.75)
		wing.rotation.x = 0.45
		_limb(n, Vector3(0.016 * s, 0.03, 0.01), Vector3(0.016 * s, 0.0, 0.014), 0.004, _mat("beak"))
		_box(n, Vector3(0.012, 0.005, 0.032), Vector3(0.016 * s, 0.0025, 0.02), _mat("beak"))
	var tail := _box(n, Vector3(0.045, 0.01, 0.095), Vector3(0, 0.03, -0.07), _mat("feathers"))
	tail.rotation.x = -0.6


## Tres calaveras apiladas en una columna, como la de la foto: arriba se tapa
## la boca, al medio los oídos y abajo los ojos, con manos huesudas cruzadas.
func _skull_stack(at: Vector3) -> void:
	var g := _part("SkullStack")
	var r := 0.078
	var step := r * 1.6
	# Núcleo que las une en una sola pieza.
	_cone(g, 0.05, 0.065, step * 2.0 + 0.04, at + Vector3(0, 0.02 + r + step, -0.015), _mat("bone_stack"))
	for i in 3:
		var c := at + Vector3(0, 0.02 + r + step * i, 0)
		_skull(g, c, r, 0.0, _mat("bone_stack"), true)
		match i:
			0:  # Abajo: manos cruzadas sobre los ojos.
				_hand(g, c + Vector3(-0.012, -0.2 * r, r * 0.86), Vector3(0.75, 0.66, 0.1), _mat("bone_hand"), Vector3(0, 0, -1), 1.2)
				_hand(g, c + Vector3(0.012, -0.2 * r, r * 0.93), Vector3(-0.75, 0.66, 0.1), _mat("bone_hand"), Vector3(0, 0, -1), 1.2)
			1:  # Al medio: se tapa los oídos.
				for s: float in [-1.0, 1.0]:
					_hand(g, c + Vector3(r * 0.84 * s, -0.3 * r, 0.05 * r), Vector3(-0.4 * s, 1, 0).normalized(), _mat("bone_hand"), Vector3(-s, 0, 0), 1.2)
			2:  # Arriba: manos cruzadas sobre la boca.
				_hand(g, c + Vector3(-0.012, -0.7 * r, r * 0.78), Vector3(0.75, 0.66, 0.1), _mat("bone_hand"), Vector3(0, 0, -1), 1.2)
				_hand(g, c + Vector3(0.012, -0.7 * r, r * 0.85), Vector3(-0.75, 0.66, 0.1), _mat("bone_hand"), Vector3(0, 0, -1), 1.2)


## Daga clavada en la mesa delante de la base, con la punta hacia abajo.
func _dagger(at: Vector3) -> void:
	var g := _part("Dagger")
	_box(g, Vector3(0.022, 0.13, 0.004), at + Vector3(0, 0.035, 0), _mat("silver_bright"))
	_box(g, Vector3(0.07, 0.012, 0.014), at + Vector3(0, 0.105, 0), _mat("silver_dark"))
	_limb(g, at + Vector3(0, 0.11, 0), at + Vector3(0, 0.19, 0), 0.009, _mat("black"))
	_sphere(g, 0.013, at + Vector3(0, 0.195, 0), _mat("silver_dark"))


## Velas negras y blancas con llama que no proyecta sombra.
func _candles() -> void:
	var g := _part("Candles")
	var spots := [[-1.06, 0.12, true], [-1.02, -0.1, false], [-0.4, -0.2, true],
		[0.4, -0.2, false], [1.02, -0.1, true], [1.07, 0.13, false], [0.36, 0.2, false], [0.55, 0.2, true]]
	for s: Array in spots:
		var at := Vector3(s[0], 0, s[1])
		var h := 0.14 if s[2] else 0.2
		_cone(g, 0.022, 0.024, h, at + Vector3(0, h * 0.5, 0), _mat("wax_black" if s[2] else "wax_white"))
		_cone(g, 0.0, 0.012, 0.035, at + Vector3(0, h + 0.02, 0), _mat("flame"))


# --- Calavera y manos -------------------------------------------------------------

## Calavera de cara alargada: cráneo, arco de las cejas, pómulos, maxilar,
## mandíbula y mentón; cuencas hondas y nariz en forma de pera. Con `teeth`
## lleva la fila de dientes.
func _skull(parent: Node, c: Vector3, r: float, tilt: float, mat: Material, teeth: bool) -> void:
	var skull := CSGCombiner3D.new()
	skull.position = c
	skull.rotation.x = tilt
	parent.add_child(skull)
	var cranium := _sphere(skull, r, Vector3(0, 0.15 * r, -0.1 * r), mat, CSGShape3D.OPERATION_UNION, 18)
	cranium.scale = Vector3(0.86, 0.92, 1.0)
	var brow := _sphere(skull, r * 0.55, Vector3(0, 0.04 * r, 0.5 * r), mat, CSGShape3D.OPERATION_UNION, 14)
	brow.scale = Vector3(1.45, 0.55, 0.7)
	for s: float in [-1.0, 1.0]:
		var cheek := _sphere(skull, r * 0.24, Vector3(0.48 * r * s, -0.36 * r, 0.5 * r), mat, CSGShape3D.OPERATION_UNION, 10)
		cheek.scale = Vector3(1.0, 0.8, 1.0)
	var maxilla := _sphere(skull, r * 0.48, Vector3(0, -0.48 * r, 0.48 * r), mat, CSGShape3D.OPERATION_UNION, 14)
	maxilla.scale = Vector3(1.0, 0.9, 0.85)
	var jaw := PackedVector2Array([Vector2(-0.42 * r, 0), Vector2(0.42 * r, 0), Vector2(0.28 * r, -0.36 * r),
		Vector2(0.12 * r, -0.44 * r), Vector2(-0.12 * r, -0.44 * r), Vector2(-0.28 * r, -0.36 * r)])
	_extrude(skull, _ccw(jaw), 0.75 * r, Vector3(0, -0.62 * r, 0.72 * r), mat)
	for s: float in [-1.0, 1.0]:
		var eye := _sphere(skull, r * 0.235, Vector3(0.34 * r * s, -0.1 * r, 0.8 * r), _mat("socket"), CSGShape3D.OPERATION_SUBTRACTION, 12)
		eye.scale = Vector3(1.0, 1.08, 1.0)
	_cone(skull, 0.0, r * 0.12, r * 0.3, Vector3(0, -0.36 * r, 0.86 * r), _mat("socket"), CSGShape3D.OPERATION_SUBTRACTION)
	if teeth:
		for i in 8:
			var t := lerpf(-1.0, 1.0, i / 7.0)
			_box(skull, Vector3(r * 0.1, r * 0.2, r * 0.1), Vector3(t * 0.3 * r, -0.66 * r, (0.83 - t * t * 0.12) * r), _mat("teeth"))
		_box(skull, Vector3(r * 0.8, r * 0.045, r * 0.3), Vector3(0, -0.66 * r, 0.82 * r), _mat("socket"), CSGShape3D.OPERATION_SUBTRACTION)


## Mano huesuda: palma, cuatro dedos con nudillos que apuntan hacia
## `fingers` y pulgar; `palm` es hacia dónde mira la palma; `k` la escala.
func _hand(parent: Node, at: Vector3, fingers: Vector3, mat: Material, palm := Vector3(0, 0, -1), k := 1.0) -> void:
	var hand := Node3D.new()
	var up := fingers.normalized()
	var normal := palm.normalized()
	var side := up.cross(normal).normalized()
	normal = side.cross(up).normalized()
	hand.transform = Transform3D(Basis(side, up, normal).scaled(Vector3.ONE * k), at)
	parent.add_child(hand)
	_box(hand, Vector3(0.034, 0.032, 0.009), Vector3.ZERO, mat)
	for i in 4:
		var x := lerpf(-0.0125, 0.0125, i / 3.0)
		var length := 0.036 - absf(x) * 0.5
		_sphere(hand, 0.0055, Vector3(x, 0.016, 0.001), mat, CSGShape3D.OPERATION_UNION, 6)
		_limb(hand, Vector3(x, 0.016, 0.001), Vector3(x, 0.016 + length, -0.002), 0.0042, mat)
		_sphere(hand, 0.0045, Vector3(x, 0.016 + length * 0.55, 0.0), mat, CSGShape3D.OPERATION_UNION, 6)
	_limb(hand, Vector3(-0.018, -0.006, 0), Vector3(-0.034, 0.014, -0.003), 0.005, mat)


## Puño cerrado alrededor de un asta vertical: nudillos al frente y pulgar
## arriba.
func _fist(parent: Node, at: Vector3, mat: Material) -> void:
	var fist := _box(parent, Vector3(0.04, 0.046, 0.034), at + Vector3(-0.006, 0, 0.004), mat)
	fist.rotation.y = 0.2
	for i in 4:
		_sphere(parent, 0.0085, at + Vector3(0.01, lerpf(0.016, -0.016, i / 3.0), 0.02), mat, CSGShape3D.OPERATION_UNION, 8)
	_limb(parent, at + Vector3(-0.02, 0.026, 0.01), at + Vector3(0.012, 0.03, 0.018), 0.007, mat)


## Tubo que se abre de `ra` a `rb` entre dos puntos (mangas).
func _tube(parent: Node, a: Vector3, b: Vector3, ra: float, rb: float, mat: Material) -> void:
	var h := a.distance_to(b)
	var p := _spin(parent, PackedVector2Array([Vector2(0, 0), Vector2(ra, 0), Vector2(rb, h), Vector2(0, h)]), Vector3.ZERO, mat, 12)
	var up := (b - a).normalized()
	var any := Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD
	var x := up.cross(any).normalized()
	var z := x.cross(up).normalized()
	p.transform = Transform3D(Basis(x, up, z), a)


# --- Figuras base ---------------------------------------------------------------

func _part(part_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = part_name
	_work.add_child(n)
	return n


func _shape_add(parent: Node, shape: CSGShape3D, operation: int) -> void:
	shape.operation = operation
	if parent is CSGShape3D:
		parent.add_child(shape)
	else:
		# Cada figura suelta va en su propio combinador para hornearla.
		var holder := CSGCombiner3D.new()
		parent.add_child(holder)
		holder.add_child(shape)


func _extrude(parent: Node, poly: PackedVector2Array, depth: float, front: Vector3, mat: Material,
		operation := CSGShape3D.OPERATION_UNION) -> CSGPolygon3D:
	var p := CSGPolygon3D.new()
	p.polygon = poly
	p.mode = CSGPolygon3D.MODE_DEPTH
	p.depth = depth
	p.position = front
	p.material = mat
	p.smooth_faces = false
	_shape_add(parent, p, operation)
	return p


func _spin(parent: Node, profile: PackedVector2Array, at: Vector3, mat: Material, sides := 16,
		operation := CSGShape3D.OPERATION_UNION) -> CSGPolygon3D:
	var p := CSGPolygon3D.new()
	p.polygon = profile
	p.mode = CSGPolygon3D.MODE_SPIN
	p.spin_degrees = 360.0
	p.spin_sides = sides
	p.position = at
	p.material = mat
	p.smooth_faces = true
	_shape_add(parent, p, operation)
	return p


func _sphere(parent: Node, r: float, at: Vector3, mat: Material, operation := CSGShape3D.OPERATION_UNION, segments := 16) -> CSGSphere3D:
	var s := CSGSphere3D.new()
	s.radius = r
	s.radial_segments = segments
	s.rings = maxi(segments * 5 / 8, 3)
	s.position = at
	s.material = mat
	_shape_add(parent, s, operation)
	return s


func _box(parent: Node, size: Vector3, at: Vector3, mat: Material, operation := CSGShape3D.OPERATION_UNION) -> CSGBox3D:
	var b := CSGBox3D.new()
	b.size = size
	b.position = at
	b.material = mat
	_shape_add(parent, b, operation)
	return b


func _cone(parent: Node, top: float, bottom: float, h: float, at: Vector3, mat: Material,
		operation := CSGShape3D.OPERATION_UNION) -> CSGShape3D:
	var c := CSGCylinder3D.new()
	c.radius = bottom
	c.height = h
	c.sides = 12
	c.cone = top <= 0.0
	c.position = at
	c.material = mat
	if top > 0.0 and absf(top - bottom) > 0.001:
		# CSGCylinder no hace troncos de cono: se usa un perfil girado.
		c.queue_free()
		return _spin(parent, PackedVector2Array([Vector2(0, -h * 0.5), Vector2(bottom, -h * 0.5), Vector2(top, h * 0.5), Vector2(0, h * 0.5)]), at, mat, 12, operation)
	_shape_add(parent, c, operation)
	return c


## Cilindro delgado entre dos puntos (brazos, asta, dedos).
func _limb(parent: Node, a: Vector3, b: Vector3, r: float, mat: Material) -> CSGCylinder3D:
	var c := CSGCylinder3D.new()
	c.radius = r
	c.height = a.distance_to(b)
	c.sides = 8
	c.material = mat
	var up := (b - a).normalized()
	var any := Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD
	var x := up.cross(any).normalized()
	var z := x.cross(up).normalized()
	c.transform = Transform3D(Basis(x, up, z), (a + b) * 0.5)
	_shape_add(parent, c, CSGShape3D.OPERATION_UNION)
	return c


func _label(parent: Node, text: String, at: Vector3, pixel: float, color: Color) -> void:
	var l := Label3D.new()
	l.name = "Label"
	l.text = text
	l.font_size = 48
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 0
	l.position = at
	l.font = load("res://assets/fonts/special_elite/SpecialElite-Regular.ttf")
	parent.add_child(l)


# --- Siluetas ---------------------------------------------------------------------

## Arco ojival de ancho `w`, lados rectos de `side_h` y punta `rise` más
## arriba; `inset` lo achica hacia adentro (para bordes).
static func _arch(w: float, side_h: float, rise: float, inset: float) -> PackedVector2Array:
	var hw := w * 0.5 - inset
	var top := side_h + rise * (hw / (w * 0.5)) - inset * 0.3
	var pts := PackedVector2Array([Vector2(-hw, inset), Vector2(hw, inset), Vector2(hw, side_h)])
	for i in range(1, 10):
		var t := i / 10.0
		# Curva de cada mitad: sube rápido al principio y cierra en punta.
		pts.append(Vector2(hw * (1.0 - t), side_h + (top - side_h) * sin(t * PI * 0.5)))
	pts.append(Vector2(0, top))
	for i in range(9, 0, -1):
		var t := i / 10.0
		pts.append(Vector2(-hw * (1.0 - t), side_h + (top - side_h) * sin(t * PI * 0.5)))
	pts.append(Vector2(-hw, side_h))
	return pts


## Puntos cada `step` a lo largo del borde de un arco (sin la base).
static func _arch_path(w: float, side_h: float, rise: float, step: float) -> Array[Vector2]:
	var outline := _arch(w, side_h, rise, 0.0)
	var path: Array[Vector2] = []
	for i in range(2, outline.size()):
		path.append(outline[i])
	path.append(outline[1])
	path.insert(0, outline[0])
	var out: Array[Vector2] = []
	var carry := 0.0
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var d := a.distance_to(b)
		var t := carry
		while t < d:
			out.append(a.lerp(b, t / d))
			t += step
		carry = t - d
	return out


static func _ring(r: float, thick: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(r - thick * 0.5, -thick * 0.5), Vector2(r + thick * 0.5, -thick * 0.5),
		Vector2(r + thick * 0.5, thick * 0.5), Vector2(r - thick * 0.5, thick * 0.5)])


static func _scaled(poly: PackedVector2Array, k: float, offset: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(p * k + offset)
	return out


## Asegura sentido antihorario (CSGPolygon3D lo pide para las caras).
static func _ccw(poly: PackedVector2Array) -> PackedVector2Array:
	var area := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		area += a.x * b.y - b.x * a.y
	if area >= 0.0:
		return poly
	var out := PackedVector2Array()
	for i in range(poly.size() - 1, -1, -1):
		out.append(poly[i])
	return out


# --- Materiales -------------------------------------------------------------------

func _mat(mat_name: String) -> Material:
	if _mats.has(mat_name):
		return _mats[mat_name]
	var m := StandardMaterial3D.new()
	m.resource_name = mat_name
	match mat_name:
		"black":
			m.albedo_color = Color(0.03, 0.03, 0.035)
			m.roughness = 0.3
		"black_robe":
			# Plástico negro brillante, como las figuras de yeso pintadas.
			m.albedo_color = Color(0.035, 0.035, 0.04)
			m.roughness = 0.22
			m.albedo_texture = _noise(4.0, 0.0)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 6.0
		"feathers":
			m.albedo_color = Color(0.05, 0.05, 0.06)
			m.roughness = 0.35
			m.metallic = 0.2
		"silver", "silver_bright", "silver_dark", "silver_hammered", "silver_dotted":
			# Plateado envejecido: metal con manchas oscuras.
			m.metallic = 0.9
			m.roughness = 0.35
			m.albedo_color = {"silver": Color(0.62, 0.62, 0.62), "silver_bright": Color(0.8, 0.8, 0.82),
				"silver_dark": Color(0.4, 0.4, 0.41), "silver_hammered": Color(0.55, 0.55, 0.56),
				"silver_dotted": Color(0.6, 0.6, 0.62)}[mat_name]
			m.albedo_texture = _dots() if mat_name == "silver_dotted" else _noise(18.0 if mat_name == "silver_hammered" else 6.0, 0.45)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * (14.0 if mat_name == "silver_dotted" else 5.0)
		"bone_grey":
			# Calavera y manos de la estatua: gris plateado, como pintadas.
			m.albedo_color = Color(0.6, 0.59, 0.56)
			m.metallic = 0.35
			m.roughness = 0.4
			m.albedo_texture = _noise(12.0, 0.5)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 10.0
		"bone_stack", "bone_hand":
			# Resina gris marfil con grietas oscuras; las manos, más oscuras.
			m.albedo_color = Color(0.64, 0.62, 0.58) if mat_name == "bone_stack" else Color(0.48, 0.46, 0.42)
			m.roughness = 0.6
			m.albedo_texture = _noise(16.0, 0.65)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 9.0
		"silver_lace":
			m.metallic = 0.85
			m.roughness = 0.35
			m.albedo_color = Color(0.5, 0.5, 0.52)
			m.albedo_texture = _lace()
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 5.0
		"bone", "bone_dark", "teeth":
			m.albedo_color = {"bone": Color(0.86, 0.82, 0.7), "bone_dark": Color(0.55, 0.5, 0.42), "teeth": Color(0.92, 0.9, 0.82)}[mat_name]
			m.roughness = 0.55
			m.albedo_texture = _noise(10.0, 0.35)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 8.0
		"socket":
			m.albedo_color = Color(0.12, 0.1, 0.08)
			m.roughness = 0.9
		"stone", "stone_light", "stone_dark", "stone_black":
			m.albedo_color = {"stone": Color(0.36, 0.36, 0.37), "stone_light": Color(0.46, 0.46, 0.45),
				"stone_dark": Color(0.28, 0.28, 0.29), "stone_black": Color(0.12, 0.12, 0.13)}[mat_name]
			m.roughness = 0.85
			m.albedo_texture = _noise(9.0, 0.5)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 4.0
		"globe":
			m.albedo_color = Color(0.1, 0.12, 0.14)
			m.metallic = 0.5
			m.roughness = 0.3
		"ruby":
			m.albedo_color = Color(0.6, 0.02, 0.04)
			m.metallic = 0.3
			m.roughness = 0.15
		"beak":
			m.albedo_color = Color(0.15, 0.14, 0.13)
		"eye":
			m.albedo_color = Color(0.02, 0.02, 0.02)
			m.roughness = 0.05
		"wax_black":
			m.albedo_color = Color(0.06, 0.06, 0.06)
			m.roughness = 0.5
		"wax_white":
			m.albedo_color = Color(0.95, 0.94, 0.9)
			m.roughness = 0.5
		"flame":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(1.0, 0.75, 0.3)
	_mats[mat_name] = m
	return m


## Ruido para manchas y desgaste (entre 1 y 1 - `dark`).
func _noise(freq: float, dark: float) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = freq / 256.0
	noise.fractal_octaves = 4
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var v := (noise.get_noise_2d(x, y) + 1.0) * 0.5
			var k := 1.0 - dark * (1.0 - v)
			img.set_pixel(x, y, Color(k, k, k))
	return _save_tex(img, "ruido_%d_%d" % [int(freq), int(dark * 100)])


## Puntitos oscuros en grilla: el metal calado de las columnas.
func _dots() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var dx := (x % 16) - 8.0
			var dy := (y % 16) - 8.0
			var k := 0.25 if dx * dx + dy * dy < 14.0 else 1.0
			img.set_pixel(x, y, Color(k, k, k))
	return _save_tex(img, "calado")


## Calado: venas negras entre celdas de plata (ruido celular).
func _lace() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 0.045
	noise.seed = 7
	var src := noise.get_seamless_image(256, 256)
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var v := src.get_pixel(x, y).r
			var k := clampf((v - 0.1) / 0.1, 0.0, 1.0) * 0.9 + 0.08
			img.set_pixel(x, y, Color(k, k, k))
	return _save_tex(img, "calado_venas")


## Guarda la textura como PNG junto al modelo y la carga desde ahí (así la
## escena no lleva las imágenes adentro).
## Si el PNG ya fue importado por Godot se usa ese; la primera vez hay que
## importar (godot --headless --import) y correr el script de nuevo.
func _save_tex(img: Image, tex_name: String) -> Texture2D:
	var path := TEX_DIR + "altar_" + tex_name + ".png"
	if _mats.has(path):
		return _mats[path]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEX_DIR))
	img.save_png(path)
	var tex: Texture2D
	if ResourceLoader.exists(path):
		tex = load(path)
	else:
		push_warning("Falta importar %s: corre --import y este script otra vez." % path)
		tex = ImageTexture.create_from_image(img)
	_mats[path] = tex
	return tex


# --- Horneado ---------------------------------------------------------------------

## Cada pieza se hornea a una sola malla, con una superficie por material,
## para que el altar entero sean pocas llamadas de dibujo. Las etiquetas se
## copian como están.
func _bake_all() -> void:
	for part in _work.get_children():
		var inv := (part as Node3D).global_transform.affine_inverse()
		var tools := {}
		var labels: Array[Label3D] = []
		for n in part.find_children("*", "", true, false):
			if n is CSGShape3D and not (n.get_parent() is CSGShape3D):
				var mesh: ArrayMesh = (n as CSGShape3D).bake_static_mesh()
				if mesh == null:
					continue
				var xform := inv * (n as Node3D).global_transform
				for si in mesh.get_surface_count():
					var mat := mesh.surface_get_material(si)
					if not tools.has(mat):
						var st := SurfaceTool.new()
						st.begin(Mesh.PRIMITIVE_TRIANGLES)
						tools[mat] = st
					(tools[mat] as SurfaceTool).append_from(mesh, si, xform)
			elif n is Label3D:
				labels.append(n)
		var merged := ArrayMesh.new()
		for mat: Material in tools:
			var st: SurfaceTool = tools[mat]
			st.set_material(mat)
			st.commit(merged)
		var mi := MeshInstance3D.new()
		mi.name = part.name
		mi.mesh = merged
		_root.add_child(mi)
		mi.owner = _root
		for l in labels:
			var copy: Label3D = l.duplicate()
			copy.transform = inv * l.global_transform
			mi.add_child(copy, true)
			copy.owner = _root
