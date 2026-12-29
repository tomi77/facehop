extends GutTest

const VALID := "name: Próba\nsize: 2\nview: XY\n---\n#.\nA.\n---\n..\n.B\n"


func test_parses_header_and_cells() -> void:
	var level := LevelLoader.parse(VALID)
	assert_eq(level.error, "")
	assert_eq(level.name, "Próba")
	assert_eq(level.grid.size, 2)
	assert_eq(level.view, Views.XY)
	assert_eq(level.start, Vector3i(0, 0, 0))
	assert_eq(level.goal, Vector3i(1, 0, 1))
	assert_eq(level.grid.get_cell(Vector3i(0, 1, 0)), Grid.Cell.WALL)
	assert_eq(level.grid.get_cell(level.start), Grid.Cell.FLOOR)
	assert_eq(level.grid.get_cell(level.goal), Grid.Cell.FLOOR)


func test_rejects_invalid_levels() -> void:
	var cases := {
		"brak startu": VALID.replace("A", "o"),
		"dwa cele": VALID.replace("#", "B"),
		"nieznany znak": VALID.replace("#", "?"),
		"zły rozmiar": VALID.replace("size: 2", "size: 3"),
		"zły wiersz": VALID.replace("#.", "#.."),
		"zły widok": VALID.replace("XY", "AB"),
		"start zasłonięty": VALID.replace(".B", "#B"),
	}
	for label: String in cases:
		assert_ne(LevelLoader.parse(cases[label]).error, "", label)


func test_missing_file_reports_error() -> void:
	assert_ne(LevelLoader.load_file("res://levels/nie_ma.txt").error, "")
