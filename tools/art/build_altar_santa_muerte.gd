extends SceneTree
## Modelo propio del altar de la Santa Muerte de gg_india, hecho a partir de
## la foto que mandó Connie (2026-11-27) y de la iconografía de la Santa
## Muerte: figura de pie con manto y capucha negros, corona, guadaña en la
## mano derecha y globo en la izquierda, balanza colgando del cordón; nicho
## con arco ojival, borde plateado con remaches y columnas caladas; cuervo
## sobre una lápida con cruz y calavera; otra lápida con un fantasma; tres
## calaveras apiladas que se tapan los ojos, los oídos y la boca; daga y velas.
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
	_tombstone_ghost(Vector3(0.78, 0, -0.02))
	_crow(Vector3(-0.8, 0.5, -0.02))
	_skull_stack(Vector3(0.0, 0.0, 0.13))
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

## Nicho: panel negro con arco ojival, borde plateado con remaches, adorno
## calado arriba, cuatro columnas y la base plateada.
func _shrine() -> void:
	var g := _part("Shrine")
	var w := 0.96
	var side_h := 0.95
	var rise := 0.42
	# Panel del fondo.
	_extrude(g, _arch(w, side_h, rise, 0.0), 0.03, Vector3(0, 0.1, -0.27), _mat("black"))
	# Borde plateado: arco exterior menos el interior.
	var band := CSGCombiner3D.new()
	g.add_child(band)
	_extrude(band, _arch(w, side_h, rise, 0.0), 0.04, Vector3(0, 0.1, -0.23), _mat("silver"))
	_extrude(band, _arch(w, side_h, rise, 0.07), 0.08, Vector3(0, 0.1, -0.21), _mat("silver"), CSGShape3D.OPERATION_SUBTRACTION)
	# Remaches a lo largo del borde.
	for p: Vector2 in _arch_path(w - 0.07, side_h, rise * (w - 0.07) / w, 0.045):
		_sphere(g, 0.011, Vector3(p.x, p.y + 0.1, -0.225), _mat("silver_bright"), CSGShape3D.OPERATION_UNION, 6)
	# Adorno calado arriba: arco interior más chico y dos "alas".
	var inner := CSGCombiner3D.new()
	g.add_child(inner)
	_extrude(inner, _arch(0.6, 0.82, 0.3, 0.0), 0.015, Vector3(0, 0.1, -0.235), _mat("silver_dark"))
	_extrude(inner, _arch(0.6, 0.82, 0.3, 0.025), 0.05, Vector3(0, 0.1, -0.22), _mat("silver_dark"), CSGShape3D.OPERATION_SUBTRACTION)
	for s: float in [-1.0, 1.0]:
		var wing := PackedVector2Array([Vector2(0, 0), Vector2(0.2 * s, 0.06), Vector2(0.27 * s, 0.2), Vector2(0.16 * s, 0.12), Vector2(0.05 * s, 0.16)])
		_extrude(g, _ccw(wing), 0.012, Vector3(0, 1.0, -0.232), _mat("silver_dark"))
	# Placa con RIP detrás de la cabeza.
	_box(g, Vector3(0.2, 0.06, 0.01), Vector3(0, 1.08, -0.233), _mat("silver_dark"))
	_label(g, "RIP", Vector3(0, 1.08, -0.226), 0.0016, Color(0.08, 0.08, 0.09))
	# Base plateada con moldura.
	_box(g, Vector3(1.1, 0.1, 0.34), Vector3(0, 0.05, -0.12), _mat("silver_hammered"))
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


## La Santa Muerte de pie sobre la base: manto, capucha, calavera, corona,
## brazos, guadaña, globo, cordón y balanza.
func _figure() -> void:
	var g := _part("Figure")
	var base := Vector3(0, 0.125, -0.06)
	# Manto: túnica larga que se abre abajo, cintura marcada, hombros.
	var robe := PackedVector2Array([
		Vector2(0, 0), Vector2(0.2, 0), Vector2(0.21, 0.03), Vector2(0.17, 0.12),
		Vector2(0.135, 0.3), Vector2(0.11, 0.42), Vector2(0.1, 0.48), Vector2(0.115, 0.58),
		Vector2(0.13, 0.66), Vector2(0.125, 0.71), Vector2(0.09, 0.74), Vector2(0.05, 0.76),
		Vector2(0, 0.76),
	])
	var body := _spin(g, robe, base, _mat("black_robe"), 20)
	body.scale = Vector3(1.0, 1.0, 0.72)
	# Pliegues del manto: costillas verticales.
	for i in 7:
		var a := lerpf(-1.2, 1.2, i / 6.0)
		var fold := _box(g, Vector3(0.018, 0.4, 0.03), base + Vector3(sin(a) * 0.16, 0.17, cos(a) * 0.115), _mat("black_robe"))
		fold.rotation = Vector3(-0.22 * cos(a), a, -0.22 * sin(a))
	# Capucha: casquete abierto adelante.
	var hood := CSGCombiner3D.new()
	g.add_child(hood)
	var hood_out := _sphere(hood, 0.105, base + Vector3(0, 0.81, -0.01), _mat("black_robe"))
	hood_out.scale = Vector3(1.0, 1.15, 1.0)
	var hood_in := _sphere(hood, 0.09, base + Vector3(0, 0.8, 0.04), _mat("black_robe"), CSGShape3D.OPERATION_SUBTRACTION)
	hood_in.scale = Vector3(1.0, 1.1, 1.1)
	_box(hood, Vector3(0.3, 0.3, 0.2), base + Vector3(0, 0.81, 0.17), _mat("black_robe"), CSGShape3D.OPERATION_SUBTRACTION)
	# Caída de la capucha sobre los hombros (capa corta).
	var cape := _spin(g, PackedVector2Array([Vector2(0, 0.62), Vector2(0.15, 0.62), Vector2(0.14, 0.68), Vector2(0.1, 0.74), Vector2(0, 0.76)]), base, _mat("black_robe"), 20)
	cape.scale = Vector3(1.0, 1.0, 0.8)
	# Calavera.
	_skull(g, base + Vector3(0, 0.8, 0.015), 0.068, 0.0)
	# Corona plateada con puntas y piedras.
	var crown_at := base + Vector3(0, 0.885, 0.0)
	_spin(g, _ring(0.075, 0.018), crown_at, _mat("silver_bright"), 16)
	for i in 8:
		var a := TAU * i / 8.0
		var p := crown_at + Vector3(cos(a) * 0.07, 0.03, sin(a) * 0.07)
		_cone(g, 0.0, 0.016, 0.05, p + Vector3(0, 0.015, 0), _mat("silver_bright"))
		_sphere(g, 0.006, p + Vector3(0, 0.05, 0), _mat("silver_bright"))
	_sphere(g, 0.012, crown_at + Vector3(0, 0.02, 0.075), _mat("ruby"))
	# Brazos (mangas) y manos huesudas.
	var right_hand := base + Vector3(-0.16, 0.5, 0.06)
	_limb(g, base + Vector3(-0.11, 0.68, 0.0), base + Vector3(-0.15, 0.55, 0.04), 0.035, _mat("black_robe"))
	_limb(g, base + Vector3(-0.15, 0.55, 0.04), right_hand, 0.04, _mat("black_robe"))
	_hand(g, right_hand + Vector3(0, -0.01, 0.01), Vector3(0, 0, 1), _mat("bone"))
	var left_hand := base + Vector3(0.05, 0.56, 0.1)
	_limb(g, base + Vector3(0.11, 0.68, 0.0), base + Vector3(0.13, 0.55, 0.06), 0.035, _mat("black_robe"))
	_limb(g, base + Vector3(0.13, 0.55, 0.06), left_hand, 0.04, _mat("black_robe"))
	_hand(g, left_hand + Vector3(0.0, 0.0, 0.025), Vector3(-1, 0, 0), _mat("bone"))
	# Globo terráqueo en la mano izquierda, contra el pecho.
	_sphere(g, 0.045, left_hand + Vector3(-0.02, 0.04, 0.035), _mat("globe"))
	_spin(g, _ring(0.047, 0.004), left_hand + Vector3(-0.02, 0.04, 0.035), _mat("silver_bright"), 16)
	# Guadaña: asta alta y hoja curva, en la mano derecha.
	var staff_bottom := base + Vector3(-0.17, 0.0, 0.07)
	_limb(g, staff_bottom, staff_bottom + Vector3(0.0, 1.12, -0.01), 0.011, _mat("silver"))
	var blade := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		blade.append(Vector2(t * 0.24, 0.03 * sin(t * PI) + t * t * -0.07))
	for i in 13:
		var t := 1.0 - i / 12.0
		blade.append(Vector2(t * 0.24, 0.06 * (1.0 - t) * (1.0 - t) + 0.05 * sin(t * PI) + t * t * -0.07 + 0.01))
	_extrude(g, _ccw(blade), 0.008, staff_bottom + Vector3(0.0, 1.03, -0.006), _mat("silver_bright"))
	_spin(g, _ring(0.016, 0.008), staff_bottom + Vector3(0, 1.02, -0.01), _mat("silver"), 10)
	# Cordón en la cintura y balanza colgando.
	var waist := base + Vector3(0, 0.48, 0)
	var belt := _spin(g, _ring(0.104, 0.008), waist, _mat("silver_dark"), 20)
	belt.scale = Vector3(1.0, 1.0, 0.72)
	var scale_top := waist + Vector3(0.0, -0.06, 0.09)
	_limb(g, waist + Vector3(0, 0, 0.075), scale_top, 0.004, _mat("silver_dark"))
	_box(g, Vector3(0.12, 0.006, 0.006), scale_top, _mat("silver_bright"))
	for s: float in [-1.0, 1.0]:
		var pan := scale_top + Vector3(0.055 * s, -0.07, 0.0)
		_limb(g, scale_top + Vector3(0.055 * s, 0, 0), pan, 0.0025, _mat("silver_dark"))
		_cone(g, 0.022, 0.012, 0.012, pan, _mat("silver_bright"))


## Lápida gris de bordes redondos con cruz, calavera y RIP (la del cuervo).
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
	_box(g, Vector3(0.022, 0.13, 0.015), at + Vector3(0, 0.36, 0.04), _mat("stone_dark"))
	_box(g, Vector3(0.08, 0.022, 0.015), at + Vector3(0, 0.39, 0.04), _mat("stone_dark"))
	# RIP grande y calavera abajo.
	_label(g, "RIP", at + Vector3(0, 0.22, 0.042), 0.0032, Color(0.92, 0.92, 0.9))
	_skull(g, at + Vector3(0.02, 0.09, 0.04), 0.045, 0.25)


## Lápida negra de punta ojival con un fantasma blanco y RIP.
func _tombstone_ghost(at: Vector3) -> void:
	var g := _part("TombstoneGhost")
	var shape := PackedVector2Array([Vector2(-0.17, 0), Vector2(0.17, 0), Vector2(0.17, 0.05), Vector2(0.15, 0.06),
		Vector2(0.15, 0.38), Vector2(0.11, 0.45), Vector2(0.05, 0.5), Vector2(0, 0.52),
		Vector2(-0.05, 0.5), Vector2(-0.11, 0.45), Vector2(-0.15, 0.38), Vector2(-0.15, 0.06), Vector2(-0.17, 0.05)])
	_extrude(g, shape, 0.08, at + Vector3(0, 0, 0.04), _mat("stone_black"))
	var frame := CSGCombiner3D.new()
	g.add_child(frame)
	_extrude(frame, _scaled(shape, 0.88, Vector2(0, 0.03)), 0.01, at + Vector3(0, 0, 0.05), _mat("stone_dark"))
	_extrude(frame, _scaled(shape, 0.78, Vector2(0, 0.05)), 0.03, at + Vector3(0, 0, 0.065), _mat("stone_dark"), CSGShape3D.OPERATION_SUBTRACTION)
	# Fantasma: cabeza redonda, brazos abiertos y cola en zigzag.
	var ghost := PackedVector2Array()
	for i in 9:
		var a := lerpf(0.0, PI, i / 8.0)
		ghost.append(Vector2(cos(a) * 0.045, 0.42 + sin(a) * 0.045))
	ghost.append_array(PackedVector2Array([Vector2(-0.05, 0.38), Vector2(-0.09, 0.36), Vector2(-0.055, 0.34),
		Vector2(-0.05, 0.27), Vector2(-0.035, 0.25), Vector2(-0.02, 0.27), Vector2(0.0, 0.24),
		Vector2(0.02, 0.27), Vector2(0.035, 0.25), Vector2(0.05, 0.27), Vector2(0.055, 0.34),
		Vector2(0.09, 0.36), Vector2(0.05, 0.38)]))
	_extrude(g, _ccw(ghost), 0.008, at + Vector3(0, 0, 0.049), _mat("ghost"))
	for s: float in [-1.0, 1.0]:
		_sphere(g, 0.008, at + Vector3(0.016 * s, 0.425, 0.05), _mat("black"))
	_sphere(g, 0.007, at + Vector3(0, 0.403, 0.05), _mat("black"))
	_label(g, "RIP", at + Vector3(0, 0.14, 0.05), 0.0032, Color(0.55, 0.55, 0.57))


## Cuervo negro de pie sobre la lápida.
func _crow(at: Vector3) -> void:
	var g := _part("Crow")
	var body := _sphere(g, 0.06, at + Vector3(0, 0.07, 0), _mat("feathers"))
	body.scale = Vector3(0.8, 1.0, 1.35)
	body.rotation.x = 0.5
	var head := _sphere(g, 0.036, at + Vector3(0, 0.14, 0.05), _mat("feathers"))
	head.scale = Vector3(0.9, 1.0, 1.1)
	var beak := _cone(g, 0.0, 0.014, 0.05, at + Vector3(0, 0.137, 0.095), _mat("beak"))
	beak.rotation.x = PI * 0.5
	for s: float in [-1.0, 1.0]:
		_sphere(g, 0.006, at + Vector3(0.025 * s, 0.15, 0.07), _mat("eye"))
		var wing := _sphere(g, 0.05, at + Vector3(0.042 * s, 0.07, -0.01), _mat("feathers"))
		wing.scale = Vector3(0.25, 0.75, 1.4)
		wing.rotation.x = 0.55
		_limb(g, at + Vector3(0.015 * s, 0.03, 0.01), at + Vector3(0.015 * s, -0.005, 0.02), 0.004, _mat("beak"))
	var tail := _box(g, Vector3(0.05, 0.012, 0.08), at + Vector3(0, 0.03, -0.09), _mat("feathers"))
	tail.rotation.x = -0.5


## Tres calaveras apiladas: no veo, no oigo, no hablo.
func _skull_stack(at: Vector3) -> void:
	var g := _part("SkullStack")
	_spin(g, PackedVector2Array([Vector2(0, 0), Vector2(0.09, 0), Vector2(0.085, 0.03), Vector2(0, 0.03)]), at, _mat("bone_dark"), 16)
	var r := 0.07
	var y := 0.03 + r
	for i in 3:
		var c := at + Vector3(0, y, 0)
		_skull(g, c, r, 0.0)
		match i:
			0:  # Abajo: se tapa la boca.
				for s: float in [-1.0, 1.0]:
					_hand(g, c + Vector3(0.022 * s, -0.045, r * 0.82), Vector3(-s, 0.3, 0).normalized(), _mat("bone"))
			1:  # Al medio: se tapa los oídos.
				for s: float in [-1.0, 1.0]:
					_hand(g, c + Vector3(r * 0.92 * s, 0.0, 0.0), Vector3(0, 1, 0), _mat("bone"), Vector3(s, 0, 0))
			2:  # Arriba: se tapa los ojos.
				for s: float in [-1.0, 1.0]:
					_hand(g, c + Vector3(0.028 * s, 0.012, r * 0.86), Vector3(-s, 0.15, 0).normalized(), _mat("bone"))
		y += r * 1.75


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


# --- Calavera y mano ------------------------------------------------------------

## Calavera: cráneo, pómulos, mandíbula y dientes; cuencas y nariz hundidas.
func _skull(parent: Node, c: Vector3, r: float, tilt: float) -> void:
	var skull := CSGCombiner3D.new()
	skull.position = c
	skull.rotation.x = tilt
	parent.add_child(skull)
	var cranium := _sphere(skull, r, Vector3(0, 0.1 * r, -0.05 * r), _mat("bone"))
	cranium.scale = Vector3(0.88, 0.92, 1.0)
	var face := _sphere(skull, r * 0.72, Vector3(0, -0.3 * r, 0.32 * r), _mat("bone"))
	face.scale = Vector3(1.0, 0.8, 0.8)
	_box(skull, Vector3(r * 1.05, r * 0.34, r * 0.6), Vector3(0, -0.72 * r, 0.42 * r), _mat("bone"))
	for s: float in [-1.0, 1.0]:
		var eye := _sphere(skull, r * 0.2, Vector3(0.33 * r * s, -0.08 * r, 0.8 * r), _mat("socket"), CSGShape3D.OPERATION_SUBTRACTION)
		eye.scale = Vector3(1.0, 1.1, 0.9)
	var nose := _cone(skull, 0.0, r * 0.12, r * 0.25, Vector3(0, -0.36 * r, 0.82 * r), _mat("socket"), CSGShape3D.OPERATION_SUBTRACTION)
	nose.rotation.x = PI
	# Dientes: una fila de bloquecitos.
	for i in 6:
		_box(skull, Vector3(r * 0.12, r * 0.16, r * 0.1), Vector3(lerpf(-0.3, 0.3, i / 5.0) * r, -0.6 * r, 0.7 * r), _mat("teeth"))
	_box(skull, Vector3(r * 0.85, r * 0.05, r * 0.2), Vector3(0, -0.6 * r, 0.66 * r), _mat("socket"), CSGShape3D.OPERATION_SUBTRACTION)


## Mano huesuda: palma y cuatro dedos que apuntan hacia `fingers`; `palm`
## es hacia dónde mira la palma (por defecto hacia atrás, contra la cara).
func _hand(parent: Node, at: Vector3, fingers: Vector3, mat: Material, palm := Vector3(0, 0, -1)) -> void:
	var hand := Node3D.new()
	var up := fingers.normalized()
	var normal := palm.normalized()
	var side := up.cross(normal).normalized()
	normal = side.cross(up).normalized()
	hand.transform = Transform3D(Basis(side, up, normal), at)
	parent.add_child(hand)
	_box(hand, Vector3(0.032, 0.03, 0.008), Vector3.ZERO, mat)
	for i in 4:
		var x := lerpf(-0.015, 0.015, i / 3.0)
		var length := 0.04 - absf(x) * 0.5
		_limb(hand, Vector3(x, 0.012, 0), Vector3(x, 0.012 + length, 0.004), 0.0038, mat)
	_limb(hand, Vector3(-0.02, -0.005, 0), Vector3(-0.038, 0.015, 0.004), 0.005, mat)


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
		"ghost":
			m.albedo_color = Color(0.93, 0.93, 0.9)
			m.roughness = 0.6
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
			m.albedo_color = Color(0.9, 0.75, 0.2)
			m.roughness = 0.2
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
