extends Node
## Pantalla dividida local (D-033): dos jugadores en el mismo PC, el 1 con
## teclado y ratón (mitad izquierda) y el 2 con mando (mitad derecha).
##
## Carga el mapa una sola vez. Cada mitad es un SubViewport que comparte el
## mundo 3D del mapa y tiene su propia cámara, que copia la del jugador, y su
## propio HUD. La pantalla principal deja de dibujar 3D para no gastar un
## tercer dibujo del mundo. Cada cámara esconde las armas en primera persona
## del otro y el cuerpo de su propio jugador usando capas de dibujo.
##
## Sin red: el menú de pausa y los avisos de logros son de la pantalla entera.
## Los logros cuentan para el jugador 1.

const PLAYER := "res://scenes/player/player.tscn"
const HUD := "res://scenes/ui/hud.tscn"
## Capas de dibujo (1 a 20): armas en primera persona y cuerpo de cada jugador.
const VIEW_LAYERS := [11, 12]
const BODY_LAYERS := [13, 14]
const ALL_LAYERS := (1 << 20) - 1
const DIVIDER_WIDTH := 4
const PLAYER_2_NAME := "Jugador 2"

var players: Array[Player] = []
var viewports: Array[SubViewport] = []
var cameras: Array[Camera3D] = []
## HUD de cada mitad (scenes/ui/hud.gd).
var huds: Array = []
var pad_device := 0

var _map: Node


func _ready() -> void:
	# Las cámaras se copian después de que cada jugador movió la suya.
	process_priority = 1000
	pad_device = Inputs.first_pad()
	Inputs.setup_split(pad_device)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)

	_map = (load(Network.map_path()) as PackedScene).instantiate()
	var first: Player = _map.get_node("Player")
	var second: Player = (load(PLAYER) as PackedScene).instantiate()
	second.name = "Player2"
	second.position = first.position + Vector3(2.0, 0.0, 0.0)
	_map.add_child(second)
	players = [first, second]
	_setup_player(first, 0, Inputs.SPLIT_KEYBOARD, true, -2, Settings.player_name)
	_setup_player(second, 1, Inputs.SPLIT_PAD, false, pad_device, PLAYER_2_NAME)

	var first_hud = _map.get_node("HUD")
	_map.remove_child(first_hud)
	first_hud.owner = null
	var second_hud = (load(HUD) as PackedScene).instantiate()
	huds = [first_hud, second_hud]
	for hud in huds:
		hud.with_menus = false
	first_hud.set_player(first)
	second_hud.set_player(second)

	add_child(_map)
	_build_screens()
	for i in 2:
		viewports[i].add_child(huds[i])
		_tag_layers(players[i])
	get_tree().node_added.connect(_on_node_added)

	var pause_menu := PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	var toast := AchievementToast.new()
	toast.name = "AchievementToast"
	add_child(toast)

	get_viewport().disable_3d = true
	for player in players:
		player.respawn()
	var mode := get_tree().get_first_node_in_group(GunGameMode.GROUP) as GunGameMode
	if mode != null:
		mode.players_only = true
		mode.start.call_deferred()


func _exit_tree() -> void:
	get_viewport().disable_3d = false
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)


func _setup_player(player: Player, index: int, prefix: String, mouse: bool, device: int, display: String) -> void:
	player.input_prefix = prefix
	player.uses_mouse = mouse
	player.joy_device = device
	player.body_always_visible = true
	player.set_meta(&"display_name", display)


func _build_screens() -> void:
	var row := HBoxContainer.new()
	row.name = "Screens"
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	var root := get_viewport()
	for i in 2:
		if i == 1:
			var divider := ColorRect.new()
			divider.name = "Divider"
			divider.color = Color("#0B0B0C")
			divider.custom_minimum_size = Vector2(DIVIDER_WIDTH, 0)
			divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(divider)
		var container := SubViewportContainer.new()
		container.name = "Screen%d" % (i + 1)
		container.stretch = true
		container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		container.size_flags_vertical = Control.SIZE_EXPAND_FILL
		container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(container)
		var viewport := SubViewport.new()
		viewport.name = "View"
		viewport.msaa_3d = root.msaa_3d
		viewport.screen_space_aa = root.screen_space_aa
		viewport.scaling_3d_mode = root.scaling_3d_mode
		viewport.scaling_3d_scale = root.scaling_3d_scale
		viewport.positional_shadow_atlas_size = root.positional_shadow_atlas_size
		container.add_child(viewport)
		var camera := Camera3D.new()
		camera.name = "Camera"
		# Se mueve en cada cuadro dibujado (no en la física): sin interpolar.
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		viewport.add_child(camera)
		camera.current = true
		viewports.append(viewport)
		cameras.append(camera)
	_copy_cameras()


func _process(_delta: float) -> void:
	_copy_cameras()


func _copy_cameras() -> void:
	for i in cameras.size():
		var player := players[i]
		if not is_instance_valid(player):
			continue
		var source := player.get_camera()
		var camera := cameras[i]
		# La posición dibujada (interpolada), igual que el arma en primera
		# persona: con global_transform la cámara iba a saltos de física y el
		# arma parecía temblar (D-041).
		camera.global_transform = source.get_global_transform_interpolated()
		camera.fov = source.fov
		camera.near = source.near
		camera.far = source.far
		camera.cull_mask = cull_mask_for(i, player.third_person)


## Lo que ve la cámara del jugador `index`: todo menos las armas en primera
## persona del otro y su propio cuerpo (salvo en tercera persona).
static func cull_mask_for(index: int, third_person: bool) -> int:
	var mask := ALL_LAYERS & ~_bit(VIEW_LAYERS[1 - index])
	if not third_person:
		mask &= ~_bit(BODY_LAYERS[index])
	return mask


static func _bit(layer: int) -> int:
	return 1 << (layer - 1)


## Pone las armas y el cuerpo del jugador en sus capas.
func _tag_layers(player: Player) -> void:
	var index := players.find(player)
	for node in player.weapons.find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers = _bit(VIEW_LAYERS[index])
	for node in player.avatar.find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers = _bit(BODY_LAYERS[index])


## Las armas se cambian durante la partida: cada modelo nuevo toma su capa.
func _on_node_added(node: Node) -> void:
	if not node is VisualInstance3D:
		return
	for i in players.size():
		var player := players[i]
		if not is_instance_valid(player):
			continue
		if player.weapons.is_ancestor_of(node):
			(node as VisualInstance3D).layers = _bit(VIEW_LAYERS[i])
		elif player.avatar.is_ancestor_of(node):
			(node as VisualInstance3D).layers = _bit(BODY_LAYERS[i])


## Si se conecta un mando (o se desconecta el del jugador 2), el jugador 2
## pasa a usar el primero que haya conectado.
func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	var pad := Inputs.first_pad()
	if pad == pad_device:
		return
	pad_device = pad
	Inputs.setup_split(pad_device)
	if players.size() > 1 and is_instance_valid(players[1]):
		players[1].joy_device = pad_device
