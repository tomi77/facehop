extends GutTest

const EXPECTED := [0, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4, 5]


func test_expected_covers_every_level_in_game() -> void:
	assert_eq(EXPECTED.size(), BoardView.LEVEL_COUNT)


func test_levels_need_expected_number_of_view_switches() -> void:
	for i in EXPECTED.size():
		var path := "res://levels/%02d.txt" % (i + 1)
		var level := LevelLoader.load_file(path)
		assert_eq(level.error, "", path)
		if level.error == "":
			assert_eq(Solver.min_switches(level), EXPECTED[i], path)
