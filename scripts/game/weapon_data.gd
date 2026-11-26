class_name WeaponData
extends Resource
## Datos de un arma. Cada arma es un archivo .tres en data/weapons/ que se
## puede editar desde el Inspector de Godot sin tocar código.

enum Kind { HITSCAN, MELEE }
## Categoría del arma. El Gun Game sortea el orden de cada ronda por categorías
## (ver GunGameLadder.category_order). Un arma cuerpo a cuerpo es MELEE.
enum Category { PISTOL, SMG, SHOTGUN, AUTOMATIC_RIFLE, RIFLE, MELEE }

## Nombres de las categorías, en el mismo orden que el enum.
const CATEGORY_NAMES: PackedStringArray = ["Pistol", "SMG", "Shotgun", "Automatic Rifle", "Rifle", "Melee"]

@export_group("General")
## Identificador corto y único (por ejemplo "akm"). Lo usa la lista del Gun Game.
@export var id: StringName = &""
## Nombre que se ve en el HUD y en el registro de bajas.
@export var display_name := ""
@export var kind: Kind = Kind.HITSCAN
@export var category: Category = Category.PISTOL
## Modelo del arma (vista en primera persona y en el mundo).
@export var model: PackedScene
## Largo real del arma en metros; el modelo se escala a este tamaño.
@export var length := 0.8

@export_group("Daño")
## Daño de cada bala (o de cada perdigón) en el cuerpo, a corta distancia.
@export var damage := 30.0
## Multiplicadores por zona golpeada.
@export var head_multiplier := 2.5
@export var body_multiplier := 1.0
@export var legs_multiplier := 0.75
## Perdigones por disparo (escopetas). 1 para el resto.
@export var pellets := 1
## Alcance máximo en metros.
@export var max_range := 150.0
## Cuánto daño queda cada 10 m (0,9 = pierde un 10 % cada 10 m).
@export_range(0.5, 1.0) var falloff_per_10m := 0.97

@export_group("Disparo")
## Disparos por minuto.
@export var fire_rate := 600.0
## Automática: mantener pulsado dispara sin parar.
@export var automatic := true
## Balas por cargador.
@export var magazine := 30
## Balas de reserva. -1 = infinitas (como en Gun Game).
@export var reserve := -1
## Segundos de recarga.
@export var reload_time := 2.5
## Segundos en sacar el arma.
@export var draw_time := 0.5

@export_group("Precisión y retroceso")
## Dispersión en grados quieto y de pie.
@export var spread := 0.4
## Dispersión extra en grados al moverse a velocidad de correr.
@export var move_spread := 3.0
## Dispersión extra en grados en el aire.
@export var air_spread := 6.0
## Dispersión extra en grados por cada disparo seguido (se recupera sola).
@export var bloom_per_shot := 0.35
## Golpe de cámara hacia arriba por disparo, en grados.
@export var recoil_pitch := 1.6
## Golpe de cámara lateral máximo por disparo, en grados (al azar).
@export var recoil_yaw := 0.5
## Multiplicador de velocidad del jugador con el arma en mano.
@export_range(0.5, 1.2) var move_speed_factor := 1.0

@export_group("Cuerpo a cuerpo")
## Modelo del arma cuerpo a cuerpo; se pone en la mano derecha de los brazos.
@export var melee_mesh: Mesh
@export var melee_material: Material
## Largo real del arma cuerpo a cuerpo en metros.
@export var melee_length := 0.3
## Alcance del golpe en metros.
@export var melee_range := 1.6
## Daño del ataque secundario (clic derecho), más lento y más fuerte.
@export var alt_damage := 65.0
## Ataques secundarios por minuto.
@export var alt_fire_rate := 60.0
@export var draw_animation: StringName = &"knife_draw"
@export var idle_animation: StringName = &"knife_idle"
@export var attack_animation: StringName = &"knife_hit_01"
@export var alt_attack_animation: StringName = &"knife_hit_02"

@export_group("Sonido")
## Sonido de cada disparo (o de cada golpe al aire, cuerpo a cuerpo).
@export var fire_sound: AudioStream
## Sonido de la recarga (o de acertar, cuerpo a cuerpo).
@export var reload_sound: AudioStream
## Volumen del disparo en dB.
@export_range(-20.0, 6.0) var fire_volume_db := 0.0

@export_group("Vista en primera persona")
## Posición del arma respecto a la cámara (metros: derecha, arriba, adelante = -Z).
@export var view_position := Vector3(0.16, -0.16, -0.36)
## Rotación extra del modelo en grados.
@export var view_rotation := Vector3.ZERO
## Distancia del retroceso visual hacia atrás, en metros.
@export var view_kick := 0.03


## Segundos entre disparos.
func get_fire_interval() -> float:
	return 60.0 / maxf(fire_rate, 1.0)


func get_zone_multiplier(zone: StringName) -> float:
	match zone:
		&"head":
			return head_multiplier
		&"legs":
			return legs_multiplier
	return body_multiplier


func get_category_name() -> String:
	return CATEGORY_NAMES[category] if category >= 0 and category < CATEGORY_NAMES.size() else "?"


func is_melee() -> bool:
	return kind == Kind.MELEE
