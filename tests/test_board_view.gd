extends GutTest

var board: BoardView


func before_each() -> void:
	board = load("res://scenes/main.tscn").instantiate()
	add_child_autofree(board)


func _press(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = true
	board._unhandled_key_input(event)


func test_builds_one_block_per_occupied_cell() -> void:
	assert_eq(board.blocks.size(), board.state.level.grid.occupied().size())


func test_camera_faces_start_view() -> void:
	assert_true(board.pivot.basis.is_equal_approx(Views.basis(board.state.view)))


func test_view_key_rotates_camera_to_new_view() -> void:
	board._load_level(10)
	var target := -1
	for view in Views.COUNT:
		if view != board.state.view and board.state.level.grid.is_visible_in(board.state.pos, view):
			target = view
	assert_ne(target, -1, "poziom 11 pozwala zmienić widok na starcie")
	_press([KEY_1, KEY_2, KEY_3][target])
	assert_eq(board.state.view, target)
	await wait_seconds(BoardView.TURN_TIME + 0.2)
	assert_true(board.pivot.basis.is_equal_approx(Views.basis(target)))


func test_enter_advances_only_after_win() -> void:
	_press(KEY_ENTER)
	assert_eq(board.level_index, 0)
	board.state.pos = board.state.level.goal
	_press(KEY_ENTER)
	assert_eq(board.level_index, 1)
