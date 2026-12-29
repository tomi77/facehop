extends GutTest

const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var board: BoardView


func before_each() -> void:
	board = load("res://scenes/main.tscn").instantiate()
	add_child_autofree(board)


func _press(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = true
	board._unhandled_input(event)


func _mouse(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = pressed
	board._unhandled_input(event)


func _center() -> Vector2:
	return board.get_viewport().get_visible_rect().get_center()


func _free_side() -> Vector2i:
	for side in SIDES:
		if board.state.level.grid.is_visible_from(board.state.pos, board.state.orientation.turned(side).face):
			return side
	return Vector2i.ZERO


func test_builds_one_block_per_occupied_cell() -> void:
	assert_eq(board.blocks.size(), board.state.level.grid.occupied().size())


func test_drag_turns_cube_and_camera_follows() -> void:
	var side := _free_side()
	assert_ne(side, Vector2i.ZERO)
	var expected := board.state.orientation.turned(side)
	_mouse(_center(), true)
	var motion := InputEventMouseMotion.new()
	motion.position = _center() + Vector2(-side.x, side.y) * 80.0
	board._unhandled_input(motion)
	_mouse(motion.position, false)
	assert_eq(board.state.orientation.face, expected.face)
	assert_eq(board.state.turns, 1)
	assert_eq(board.state.steps, 0, "puszczenie po przeciągnięciu to nie kliknięcie")
	await wait_seconds(BoardView.TURN_TIME + 0.2)
	assert_true(board.pivot.basis.is_equal_approx(expected.basis()))


func test_tap_on_preview_turns_to_that_side() -> void:
	var side := _free_side()
	var expected := board.state.orientation.turned(side)
	var point := _center() + Vector2(side.x, -side.y) * BoardView.PREVIEW_DISTANCE_PX
	_mouse(point, true)
	_mouse(point, false)
	assert_eq(board.state.orientation.face, expected.face)


func test_tap_on_adjacent_field_moves_player() -> void:
	var size := board.state.level.grid.size
	var orientation := board.state.orientation
	for side in SIDES:
		var target := board.state.level.grid.step(board.state.pos, orientation.delta(side), orientation.face)
		if target == Grid.NONE:
			continue
		var cell := Vector2(orientation.to_screen(board.state.pos, size) + side) + Vector2.ONE * 0.5
		var offset := (cell - Vector2.ONE * size / 2.0) * BoardView.BOARD_PX / size
		var point := _center() + Vector2(offset.x, -offset.y)
		_mouse(point, true)
		_mouse(point, false)
		assert_eq(board.state.pos, target)
		return
	fail_test("poziom 1 powinien pozwalać na ruch")


func test_enter_advances_only_after_win() -> void:
	_press(KEY_ENTER)
	assert_eq(board.level_index, 0)
	board.state.pos = board.state.level.goal
	_press(KEY_ENTER)
	assert_eq(board.level_index, 1)
