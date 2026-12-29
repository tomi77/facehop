extends GutTest

const HIDDEN_GOAL := "name: T\nsize: 2\nview: XY\n---\n..\nAB\n---\n..\n.#\n"
const JUMP := "name: T\nsize: 2\nview: XY\n---\n..\nA.\n---\n..\n.B\n"
const RECIPE := {
	name = "Test", size = 3, switches = 1, steps = 3, decoys = [0, 5],
	jump = true, occlusion = false, keep = 0.0,
}


func test_shortest_agrees_with_solver_on_every_level() -> void:
	for i in BoardView.LEVEL_COUNT:
		var level := LevelLoader.load_file("res://levels/%02d.txt" % (i + 1))
		assert_eq(LevelAnalyzer.shortest(level).switches, Solver.min_switches(level), level.name)


func test_shortest_reports_steps_and_path() -> void:
	var solution := LevelAnalyzer.shortest(LevelLoader.parse(HIDDEN_GOAL))
	assert_eq([solution.switches, solution.steps], [1, 1])
	assert_eq(solution.path[0], Vector4i(0, 0, 0, Views.XY))
	assert_eq(solution.path.size(), 3)


func test_needs_jump() -> void:
	assert_true(LevelAnalyzer.needs_jump(LevelLoader.parse(JUMP), 0))
	assert_false(LevelAnalyzer.needs_jump(LevelLoader.parse(HIDDEN_GOAL), 1))


func test_same_seed_gives_same_valid_level() -> void:
	var first := LevelGenerator.generate(RECIPE, 7)
	assert_not_null(first)
	var text := LevelGenerator.to_text(first)
	assert_eq(LevelGenerator.to_text(LevelGenerator.generate(RECIPE, 7)), text)
	var loaded := LevelLoader.parse(text)
	assert_eq(loaded.error, "")
	assert_true(LevelGenerator.accepts(loaded, RECIPE))
	assert_eq(LevelGenerator.to_text(loaded), text)
