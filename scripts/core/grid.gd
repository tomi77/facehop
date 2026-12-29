class_name Grid
extends RefCounted
## Sześcienna siatka komórek i jej rzut na płaszczyznę widoku.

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
func nearest(pos: Vector3i, view: int) -> Vector3i:
	var toward := Views.TOWARD[view]
	var base := pos - toward * Views.depth(pos, view)
	for d in range(size - 1, -1, -1):
		var candidate := base + toward * d
		if get_cell(candidate) != Cell.EMPTY:
			return candidate
	return NONE


func is_visible_in(pos: Vector3i, view: int) -> bool:
	return nearest(pos, view) == pos


## Zbiór pól (klucze), na które można dojść z `pos` bez zmiany widoku, razem z `pos`.
func reachable(pos: Vector3i, view: int) -> Dictionary:
	var seen := { pos: true }
	var queue: Array[Vector3i] = [pos]
	while not queue.is_empty():
		var current: Vector3i = queue.pop_back()
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var target := step(current, dir, view)
			if target != NONE and not seen.has(target):
				seen[target] = true
				queue.append(target)
	return seen


## Wynik kroku w kierunku ekranu (`dir.y` = 1 to góra) albo NONE, gdy zablokowany.
func step(pos: Vector3i, dir: Vector2i, view: int) -> Vector3i:
	var target := pos + Views.RIGHT[view] * dir.x + Views.UP[view] * dir.y
	if not in_bounds(target):
		return NONE
	var landing := nearest(target, view)
	if landing == NONE or get_cell(landing) != Cell.FLOOR:
		return NONE
	return landing
