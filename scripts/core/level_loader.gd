class_name LevelLoader
extends RefCounted
## Format poziomu opisuje docs/superpowers/plans/2026-12-29-rzut-prototyp.md.


static func load_file(path: String) -> Level:
	if not FileAccess.file_exists(path):
		return _fail("brak pliku %s" % path)
	return parse(FileAccess.get_file_as_string(path))


static func parse(text: String) -> Level:
	var level := Level.new()
	var header := {}
	var layers: Array[PackedStringArray] = []
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty():
			continue
		if line == "---":
			layers.append(PackedStringArray())
		elif layers.is_empty():
			header[line.get_slice(":", 0)] = line.get_slice(":", 1).strip_edges()
		else:
			layers[-1].append(line)

	var size := int(header.get("size", "0"))
	level.name = header.get("name", "")
	level.view = Views.NAMES.find(header.get("view", ""))
	if level.view == -1:
		return _fail("nieznany widok")
	if size < 1 or layers.size() != size:
		return _fail("liczba warstw różna od size")

	level.grid = Grid.new(size)
	for z in size:
		if layers[z].size() != size:
			return _fail("warstwa %d: zła liczba wierszy" % z)
		for row in size:
			var line := layers[z][row]
			if line.length() != size:
				return _fail("warstwa %d, wiersz %d: zła długość" % [z, row])
			for x in size:
				var problem := _put(level, Vector3i(x, size - 1 - row, z), line[x])
				if problem != "":
					return _fail(problem)

	if level.start == Grid.NONE or level.goal == Grid.NONE:
		return _fail("brak A lub B")
	if not level.grid.is_visible_in(level.start, level.view):
		return _fail("start zasłonięty w widoku początkowym")
	return level


static func _put(level: Level, pos: Vector3i, symbol: String) -> String:
	match symbol:
		".":
			return ""
		"#":
			level.grid.set_cell(pos, Grid.Cell.WALL)
			return ""
		"o":
			pass
		"A":
			if level.start != Grid.NONE:
				return "więcej niż jedno A"
			level.start = pos
		"B":
			if level.goal != Grid.NONE:
				return "więcej niż jedno B"
			level.goal = pos
		_:
			return "nieznany znak %s" % symbol
	level.grid.set_cell(pos, Grid.Cell.FLOOR)
	return ""


static func _fail(message: String) -> Level:
	var level := Level.new()
	level.error = message
	return level
