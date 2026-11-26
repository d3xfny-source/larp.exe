class_name MissingModel
extends Node3D
## Objeto "sin modelo": una caja con la textura de cuadros magenta y negro de
## los archivos que faltan. Acercarse desbloquea el logro "Error 404".
## Está escondido en el edificio del mapa de prototipo.

## Distancia en metros a la que cuenta como "cerca".
@export var radius := 2.5


func _ready() -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 0.8, 0.8)
	mesh.mesh = box
	mesh.position.y = 0.4
	mesh.material_override = _checker_material()
	add_child(mesh)

	var label := Label3D.new()
	label.name = "Label"
	label.text = "404"
	label.font_size = 64
	label.modulate = Color(1, 0, 1)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.15
	add_child(label)

	var area := Area3D.new()
	area.name = "Near"
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(&"player"):
		Achievements.trigger("missing_models")


static func _checker_material() -> StandardMaterial3D:
	var image := Image.create(8, 8, false, Image.FORMAT_RGB8)
	for y in 8:
		for x in 8:
			image.set_pixel(x, y, Color(1, 0, 1) if (x / 4 + y / 4) % 2 == 0 else Color.BLACK)
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.uv1_scale = Vector3(3, 2, 1)
	return material
