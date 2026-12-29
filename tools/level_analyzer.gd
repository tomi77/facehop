class_name LevelAnalyzer
extends RefCounted
## Miary trudności poziomu. Używane przez generator i testy, nie przez grę.


## Rozwiązanie o najmniejszej liczbie obrotów, a przy remisie kroków.
## Zwraca { turns, steps, path } albo pusty słownik. Flagi osłabiają reguły,
## żeby sprawdzić, czy dana reguła jest w poziomie istotna.
static func shortest(level: Level, allow_jump := true, need_visible := true) -> Dictionary:
	var grid := level.grid
	var previous := {}
	# buckets[k] = stany osiągnięte w k krokach przy bieżącej liczbie obrotów.
	var buckets: Array = [[[Vector4i(level.start.x, level.start.y, level.start.z, Faces.FRONT), null]]]
	var turns := 0
	while not buckets.is_empty():
		var following: Array = []
		var steps := 0
		while steps < buckets.size():
			for entry: Array in buckets[steps]:
				var key: Vector4i = entry[0]
				if previous.has(key):
					continue
				previous[key] = entry[1]
				var pos := Vector3i(key.x, key.y, key.z)
				if pos == level.goal:
					return { turns = turns, steps = steps, path = _path(previous, key) }
				for side: int in Faces.NEIGHBORS[key.w]:
					if not need_visible or grid.is_visible_from(pos, side):
						_put(following, steps, Vector4i(pos.x, pos.y, pos.z, side), key, previous)
					var target := grid.step(pos, Faces.DIRS[side], key.w)
					if target == Grid.NONE:
						continue
					if allow_jump or Faces.depth(target, key.w, grid.size) == Faces.depth(pos, key.w, grid.size):
						_put(buckets, steps + 1, Vector4i(target.x, target.y, target.z, key.w), key, previous)
			steps += 1
		buckets = following
		turns += 1
	return {}


## Czy bez przejmowania głębokości poziom byłby trudniejszy lub niemożliwy.
static func needs_jump(level: Level, turns: int) -> bool:
	var relaxed := shortest(level, false)
	return relaxed.is_empty() or relaxed.turns > turns


## Czy zakaz obrotu na ścianę, z której postać jest zasłonięta, utrudnia poziom.
static func needs_occlusion(level: Level, turns: int) -> bool:
	return shortest(level, true, false).turns < turns


## Czy po usunięciu wszystkich ścian (czerwonych klocków) wystarczyłoby mniej obrotów.
static func needs_walls(level: Level, turns: int) -> bool:
	var open := Level.new()
	open.start = level.start
	open.goal = level.goal
	open.grid = Grid.new(level.grid.size)
	for pos: Vector3i in level.grid.occupied():
		if level.grid.get_cell(pos) == Grid.Cell.FLOOR:
			open.grid.set_cell(pos, Grid.Cell.FLOOR)
	var solution := shortest(open)
	return not solution.is_empty() and solution.turns < turns


## Ruchy najkrótszego rozwiązania, które oddalają od celu (odległość miejska w 3D).
static func detours(level: Level, path: Array) -> int:
	var count := 0
	for i in range(1, path.size()):
		if _distance(path[i], level.goal) > _distance(path[i - 1], level.goal):
			count += 1
	return count


## Ślepe odnogi: obszary osiągalne w limicie minimalnej liczby obrotów,
## które nie leżą na żadnym optymalnym rozwiązaniu. Obszar = pola połączone
## chodzeniem bez obracania.
static func decoys(level: Level) -> int:
	var grid := level.grid
	var region_of := {}
	var faces: Array[int] = []
	var cells: Array[Dictionary] = []
	var edges: Array[Dictionary] = []
	var add_region := func(pos: Vector3i, face: int) -> void:
		var reachable := grid.reachable(pos, face)
		for cell: Vector3i in reachable:
			region_of[Vector4i(cell.x, cell.y, cell.z, face)] = cells.size()
		faces.append(face)
		cells.append(reachable)
		edges.append({})
	add_region.call(level.start, Faces.FRONT)
	var index := 0
	while index < cells.size():
		for pos: Vector3i in cells[index]:
			for side: int in Faces.NEIGHBORS[faces[index]]:
				if not grid.is_visible_from(pos, side):
					continue
				var key := Vector4i(pos.x, pos.y, pos.z, side)
				if not region_of.has(key):
					add_region.call(pos, side)
				edges[index][region_of[key]] = true
		index += 1

	var goals: Array[int] = []
	for i in cells.size():
		if cells[i].has(level.goal):
			goals.append(i)
	if goals.is_empty():
		return 0
	var from_start := _distances(edges, [0])
	var to_goal := _distances(edges, goals)
	var count := 0
	for i in cells.size():
		if from_start[i] <= to_goal[0] and from_start[i] + to_goal[i] > to_goal[0]:
			count += 1
	return count


static func _distances(edges: Array[Dictionary], sources: Array) -> Dictionary:
	var distance := {}
	var queue := sources.duplicate()
	for source: int in sources:
		distance[source] = 0
	var head := 0
	while head < queue.size():
		var region: int = queue[head]
		head += 1
		for next: int in edges[region]:
			if not distance.has(next):
				distance[next] = distance[region] + 1
				queue.append(next)
	return distance


static func _put(buckets: Array, index: int, key: Vector4i, from: Vector4i, seen: Dictionary) -> void:
	if seen.has(key):
		return
	while buckets.size() <= index:
		buckets.append([])
	buckets[index].append([key, from])


static func _path(previous: Dictionary, last: Vector4i) -> Array:
	var path: Array = [last]
	while previous[path[-1]] != null:
		path.append(previous[path[-1]])
	path.reverse()
	return path


static func _distance(key: Vector4i, goal: Vector3i) -> int:
	return absi(key.x - goal.x) + absi(key.y - goal.y) + absi(key.z - goal.z)
