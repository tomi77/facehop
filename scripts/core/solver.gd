class_name Solver
extends RefCounted
## BFS po stanach (pozycja, ściana). Kroki są darmowe, obrót kosztuje 1.
## Przekręcenie planszy na ekranie nie wpływa na możliwe ruchy, więc go pomijamy.


## Minimalna liczba obrotów albo -1, gdy poziomu nie da się przejść.
static func min_turns(level: Level) -> int:
	var grid := level.grid
	var seen := {}
	var current: Array[Vector4i] = [_key(level.start, Faces.FRONT)]
	var turns := 0
	while not current.is_empty():
		var following: Array[Vector4i] = []
		while not current.is_empty():
			var key: Vector4i = current.pop_back()
			if seen.has(key):
				continue
			seen[key] = true
			var pos := Vector3i(key.x, key.y, key.z)
			if pos == level.goal:
				return turns
			for side: int in Faces.NEIGHBORS[key.w]:
				var target := grid.step(pos, Faces.DIRS[side], key.w)
				if target != Grid.NONE:
					current.append(_key(target, key.w))
				if grid.is_visible_from(pos, side):
					following.append(_key(pos, side))
		current = following
		turns += 1
	return -1


static func _key(pos: Vector3i, face: int) -> Vector4i:
	return Vector4i(pos.x, pos.y, pos.z, face)
