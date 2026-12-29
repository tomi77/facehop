class_name Views
extends RefCounted
## Osie ekranu dla trzech rzutów. RIGHT x UP = TOWARD (kierunek do kamery).

enum { XY, XZ, YZ }

const COUNT := 3
const NAMES: Array[String] = ["XY", "XZ", "YZ"]
const RIGHT: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 0, -1)]
const UP: Array[Vector3i] = [Vector3i(0, 1, 0), Vector3i(0, 0, -1), Vector3i(0, 1, 0)]
const TOWARD: Array[Vector3i] = [Vector3i(0, 0, 1), Vector3i(0, 1, 0), Vector3i(1, 0, 0)]


## Współrzędna głębokości: większa = bliżej kamery.
static func depth(pos: Vector3i, view: int) -> int:
	var t := TOWARD[view]
	return pos.x * t.x + pos.y * t.y + pos.z * t.z


## Komórka o głębokości 0 w danej kolumnie i wierszu ekranu (wiersz 0 na dole).
static func from_screen(col: int, row: int, view: int, size: int) -> Vector3i:
	var pos := RIGHT[view] * col + UP[view] * row
	# Oś skierowana ujemnie zaczyna się od przeciwnej krawędzi siatki.
	for axis in 3:
		if RIGHT[view][axis] + UP[view][axis] < 0:
			pos[axis] += size - 1
	return pos


static func basis(view: int) -> Basis:
	return Basis(Vector3(RIGHT[view]), Vector3(UP[view]), Vector3(TOWARD[view]))
