extends GutTest


func _solve(text: String) -> int:
	return Solver.min_switches(LevelLoader.parse(text))


func test_zero_when_no_switch_needed() -> void:
	assert_eq(_solve("name: T\nsize: 2\nview: XY\n---\n..\nA.\n---\n..\n.B\n"), 0)


func test_one_when_goal_is_hidden_in_start_view() -> void:
	# B=(1,0,0) zasłania w XY ściana (1,0,1), ale w XZ B jest widoczne.
	assert_eq(_solve("name: T\nsize: 2\nview: XY\n---\n..\nAB\n---\n..\n.#\n"), 1)


func test_minus_one_when_unsolvable() -> void:
	assert_eq(_solve("name: T\nsize: 3\nview: XY\n---\n...\n...\nA..\n---\n...\n...\n...\n---\n..B\n...\n...\n"), -1)
