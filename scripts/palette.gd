class_name Palette
extends RefCounted
## Kolory rozdziału. Dalekie klocki rozpływają się w tle jak we mgle.

const LEVELS_PER_PALETTE := 4
const MAX_FOG := 0.62
const BALL := Color("e23d3d")
## Kolor pierścienia; bryłę zazielenia BlockMeshes.GOAL_TINT.
const GOAL := Color("e2f8ea")

var background: Color
var floor_color: Color
var wall: Color
## Napisy, przyciski i krawędzie zablokowanych obrotów.
var ink: Color


func _init(p_background: String, p_floor: String, p_wall: String, p_ink: String) -> void:
	background = Color(p_background)
	floor_color = Color(p_floor)
	wall = Color(p_wall)
	ink = Color(p_ink)


static func for_level(index: int) -> Palette:
	match index / LEVELS_PER_PALETTE % 3:
		0: return Palette.new("f4ead9", "e6b062", "8d7260", "4e3b30")
		1: return Palette.new("e6eef5", "79aee0", "55719a", "2b3d58")
		_: return Palette.new("f3e9f1", "bb9ddd", "7d5c92", "46305a")


## `nearness`: 0 = najdalsza warstwa, 1 = najbliższa kamerze.
func fogged(color: Color, nearness: float) -> Color:
	return color.lerp(background, MAX_FOG * (1.0 - nearness))
