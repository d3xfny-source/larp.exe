class_name UiFonts
extends RefCounted
## Fuentes del juego, según docs/arte.md:
## Special Elite para títulos cortos, Oswald para HUD y menús,
## VT323 para consola y datos, Courier Prime para tarjetas tipo diccionario.

const DIR := "res://assets/fonts/"

const TITLE := DIR + "special_elite/SpecialElite-Regular.ttf"
const HUD := DIR + "oswald/Oswald-Medium.ttf"
const HUD_BOLD := DIR + "oswald/Oswald-Bold.ttf"
const MENU := DIR + "oswald/Oswald-Regular.ttf"
const CONSOLE := DIR + "vt323/VT323-Regular.ttf"
const CARD := DIR + "courier_prime/CourierPrime-Regular.ttf"
const CARD_BOLD := DIR + "courier_prime/CourierPrime-Bold.ttf"

const ALL := [TITLE, HUD, HUD_BOLD, MENU, CONSOLE, CARD, CARD_BOLD]


## Devuelve la fuente, o null si falta (el control se queda con la de Godot).
static func get_font(path: String) -> Font:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Font


static func apply(control: Control, path: String) -> void:
	var font := get_font(path)
	if font:
		control.add_theme_font_override("font", font)
