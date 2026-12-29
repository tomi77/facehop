class_name Grid
extends RefCounted
## Sześcienna siatka komórek widziana jako płaski rzut od strony jednej ze ścian.

enum Cell { EMPTY, FLOOR, WALL }

const NONE := Vector3i(-1, -1, -1)

var size: int
var _cells: Dictionary = {}


func _init(p_size: int) -> void:
	size = p_size


func set_cell(pos: Vector3i, cell: Cell) -> void:
	if cell == Cell.EMPTY:
		_cells.erase(pos)
	else:
		_cells[pos] = cell


func get_cell(pos: Vector3i) -> Cell:
	return _cells.get(pos, Cell.EMPTY)


func occupied() -> Array:
	return _cells.keys()


func in_bounds(pos: Vector3i) -> bool:
	return pos == pos.clampi(0, size - 1)


## Najbliższa kamerze niepusta komórka w kolumnie zawierającej `pos` albo NONE.
func nearest(pos: Vector3i, face: int) -> Vector3i:
	var axis := face >> 1
	var candidate := pos
	for i in size:
		candidate[axis] = size - 1 - i if face % 2 == 0 else i
		if _cells.has(candidate):
			return candidate
	return NONE


func is_visible_from(pos: Vector3i, face: int) -> bool:
	return nearest(pos, face) == pos


## Zbiór pól (klucze), na które można dojść z `pos` bez obracania, razem z `pos`.
func reachable(pos: Vector3i, face: int) -> Dictionary:
	var seen := { pos: true }
	var queue: Array[Vector3i] = [pos]
	while not queue.is_empty():
		var current: Vector3i = queue.pop_back()
		for side: int in Faces.NEIGHBORS[face]:
			var target := step(current, Faces.DIRS[side], face)
			if target != NONE and not seen.has(target):
				seen[target] = true
				queue.append(target)
	return seen


## Wynik kroku o `delta` (prostopadłe do kierunku patrzenia) albo NONE, gdy zablokowany.
func step(pos: Vector3i, delta: Vector3i, face: int) -> Vector3i:
	var target := pos + delta
	if not in_bounds(target):
		return NONE
	var landing := nearest(target, face)
	if landing == NONE or get_cell(landing) != Cell.FLOOR:
		return NONE
	return landing
