class_name LevelGenerator
extends RefCounted
## Losuje siatki, odrzuca niespełniające wymagań i usuwa zbędne klocki.
## Ten sam przepis i seed zawsze dają ten sam poziom.

const MAX_SECONDS := 40.0
const PAIRS_PER_GRID := 6


## Przepis: name, size, turns (dokładnie), steps (co najmniej), decoys [min, max],
## jump, occlusion i walls (czy reguła musi być istotna), keep (szansa zostawienia zbędnego klocka).
static func generate(recipe: Dictionary, random_seed: int) -> Level:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var deadline := Time.get_ticks_msec() + int(MAX_SECONDS * 1000)
	while Time.get_ticks_msec() < deadline:
		var level := _random_level(recipe, rng)
		var floors: Array = level.grid.occupied().filter(
			func(pos: Vector3i) -> bool: return level.grid.get_cell(pos) == Grid.Cell.FLOOR)
		if floors.size() < 2:
			continue
		for pair in PAIRS_PER_GRID:
			level.start = floors[rng.randi_range(0, floors.size() - 1)]
			level.goal = floors[rng.randi_range(0, floors.size() - 1)]
			if accepts(level, recipe):
				_prune(level, recipe, rng)
				return level
	return null


static func accepts(level: Level, recipe: Dictionary) -> bool:
	if level.start == level.goal or not level.grid.is_visible_from(level.start, Faces.FRONT):
		return false
	var solution := LevelAnalyzer.shortest(level)
	if solution.is_empty() or solution.turns != recipe.turns or solution.steps < recipe.steps:
		return false
	if recipe.jump and not LevelAnalyzer.needs_jump(level, solution.turns):
		return false
	if recipe.occlusion and not LevelAnalyzer.needs_occlusion(level, solution.turns):
		return false
	if recipe.walls and not LevelAnalyzer.needs_walls(level, solution.turns):
		return false
	var decoys := LevelAnalyzer.decoys(level)
	return decoys >= recipe.decoys[0] and decoys <= recipe.decoys[1]


static func to_text(level: Level) -> String:
	var size := level.grid.size
	var lines: Array[String] = [
		"name: %s" % level.name, "size: %d" % size]
	for z in size:
		lines.append("---")
		for y in range(size - 1, -1, -1):
			var line := ""
			for x in size:
				line += _symbol(level, Vector3i(x, y, z))
			lines.append(line)
	return "\n".join(lines) + "\n"


static func _symbol(level: Level, pos: Vector3i) -> String:
	if pos == level.start:
		return "A"
	if pos == level.goal:
		return "B"
	return [".", "o", "#"][level.grid.get_cell(pos)]


static func _random_level(recipe: Dictionary, rng: RandomNumberGenerator) -> Level:
	var level := Level.new()
	level.name = recipe.name
	level.grid = Grid.new(recipe.size)
	var floor_chance := rng.randf_range(0.12, 0.4)
	var wall_chance := rng.randf_range(0.05, 0.3)
	for x in recipe.size:
		for y in recipe.size:
			for z in recipe.size:
				var roll := rng.randf()
				if roll < floor_chance:
					level.grid.set_cell(Vector3i(x, y, z), Grid.Cell.FLOOR)
				elif roll < floor_chance + wall_chance:
					level.grid.set_cell(Vector3i(x, y, z), Grid.Cell.WALL)
	return level


static func _prune(level: Level, recipe: Dictionary, rng: RandomNumberGenerator) -> void:
	var cells := level.grid.occupied()
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Vector3i = cells[i]
		cells[i] = cells[j]
		cells[j] = swap
	for pos: Vector3i in cells:
		if pos == level.start or pos == level.goal or rng.randf() < recipe.keep:
			continue
		var cell := level.grid.get_cell(pos)
		level.grid.set_cell(pos, Grid.Cell.EMPTY)
		if not accepts(level, recipe):
			level.grid.set_cell(pos, cell)
