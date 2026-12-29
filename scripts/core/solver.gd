class_name Solver
extends RefCounted
## BFS po stanach (pozycja, widok). Kroki są darmowe, zmiana widoku kosztuje 1.

const DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## Minimalna liczba zmian widoku albo -1, gdy poziomu nie da się przejść.
static func min_switches(level: Level) -> int:
	var grid := level.grid
	var seen := {}
	var current: Array[Vector4i] = [_key(level.start, level.view)]
	var switches := 0
	while not current.is_empty():
		var following: Array[Vector4i] = []
		while not current.is_empty():
			var key: Vector4i = current.pop_back()
			if seen.has(key):
				continue
			seen[key] = true
			var pos := Vector3i(key.x, key.y, key.z)
			if pos == level.goal:
				return switches
			for dir in DIRECTIONS:
				var target := grid.step(pos, dir, key.w)
				if target != Grid.NONE:
					current.append(_key(target, key.w))
			for view in Views.COUNT:
				if view != key.w and grid.is_visible_in(pos, view):
					following.append(_key(pos, view))
		current = following
		switches += 1
	return -1


static func _key(pos: Vector3i, view: int) -> Vector4i:
	return Vector4i(pos.x, pos.y, pos.z, view)
