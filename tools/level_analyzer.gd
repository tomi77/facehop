class_name LevelAnalyzer
extends RefCounted
## Miary trudności poziomu. Używane przez generator i testy, nie przez grę.


## Rozwiązanie o najmniejszej liczbie zmian widoku, a przy remisie kroków.
## Zwraca { switches, steps, path } albo pusty słownik. Flagi osłabiają reguły,
## żeby sprawdzić, czy dana reguła jest w poziomie istotna.
static func shortest(level: Level, allow_jump := true, need_visible := true) -> Dictionary:
	var grid := level.grid
	var previous := {}
	# buckets[k] = stany osiągnięte w k krokach przy bieżącej liczbie zmian widoku.
	var buckets: Array = [[[Vector4i(level.start.x, level.start.y, level.start.z, level.view), null]]]
	var switches := 0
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
					return { switches = switches, steps = steps, path = _path(previous, key) }
				for dir in Solver.DIRECTIONS:
					var target := grid.step(pos, dir, key.w)
					if target == Grid.NONE:
						continue
					if allow_jump or Views.depth(target, key.w) == Views.depth(pos, key.w):
						_put(buckets, steps + 1, Vector4i(target.x, target.y, target.z, key.w), key, previous)
				for view in Views.COUNT:
					if view != key.w and (not need_visible or grid.is_visible_in(pos, view)):
						_put(following, steps, Vector4i(pos.x, pos.y, pos.z, view), key, previous)
			steps += 1
		buckets = following
		switches += 1
	return {}


## Czy bez przejmowania głębokości poziom byłby trudniejszy lub niemożliwy.
static func needs_jump(level: Level, switches: int) -> bool:
	var relaxed := shortest(level, false)
	return relaxed.is_empty() or relaxed.switches > switches


## Czy zakaz przełączania na widok, w którym postać jest zasłonięta, utrudnia poziom.
static func needs_occlusion(level: Level, switches: int) -> bool:
	return shortest(level, true, false).switches < switches


## Ruchy najkrótszego rozwiązania, które oddalają od celu (odległość miejska w 3D).
static func detours(level: Level, path: Array) -> int:
	var count := 0
	for i in range(1, path.size()):
		if _distance(path[i], level.goal) > _distance(path[i - 1], level.goal):
			count += 1
	return count


## Ślepe odnogi: obszary osiągalne w limicie minimalnej liczby zmian widoku,
## które nie leżą na żadnym optymalnym rozwiązaniu. Obszar = pola połączone
## chodzeniem w jednym widoku.
static func decoys(level: Level) -> int:
	var grid := level.grid
	var region_of := {}
	var views: Array[int] = []
	var cells: Array[Dictionary] = []
	var edges: Array[Dictionary] = []
	var add_region := func(pos: Vector3i, view: int) -> void:
		var reachable := grid.reachable(pos, view)
		for cell: Vector3i in reachable:
			region_of[Vector4i(cell.x, cell.y, cell.z, view)] = cells.size()
		views.append(view)
		cells.append(reachable)
		edges.append({})
	add_region.call(level.start, level.view)
	var index := 0
	while index < cells.size():
		for pos: Vector3i in cells[index]:
			for view in Views.COUNT:
				if view == views[index] or not grid.is_visible_in(pos, view):
					continue
				var key := Vector4i(pos.x, pos.y, pos.z, view)
				if not region_of.has(key):
					add_region.call(pos, view)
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
