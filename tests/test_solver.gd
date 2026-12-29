extends GutTest


func _solve(text: String) -> int:
	return Solver.min_turns(LevelLoader.parse(text))


func test_zero_when_no_turn_needed() -> void:
	assert_eq(_solve("name: T\nsize: 2\n---\n..\nA.\n---\n..\n.B\n"), 0)


func test_one_when_goal_is_hidden_from_front() -> void:
	# B=(1,0,0) zasłania z przodu ściana (1,0,1), ale z góry B jest widoczne.
	assert_eq(_solve("name: T\nsize: 2\n---\n..\nAB\n---\n..\n.#\n"), 1)


func test_minus_one_when_unsolvable() -> void:
	assert_eq(_solve("name: T\nsize: 3\n---\n...\n...\nA..\n---\n...\n...\n...\n---\n..B\n...\n...\n"), -1)
