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


func _free_move() -> Vector2i:
	for side in SIDES:
		if board.state.level.grid.step(board.state.pos, board.state.orientation.delta(side), board.state.orientation.face) != Grid.NONE:
			return side
	return Vector2i.ZERO


func test_ball_hops_over_blocks_and_lands() -> void:
	var from := board._player.position
	board._move(_free_move())
	var to := board._player_position()
	var normal := board._front()
	var top := maxf(from.dot(normal), to.dot(normal))
	var peak := -INF
	while board._is_busy():
		peak = maxf(peak, board._player.position.dot(normal))
		await wait_process_frames(1)
	assert_gt(peak, top + 0.2)
	assert_true(board.pivot.basis.is_equal_approx(board.state.orientation.basis()), "przechył wraca")
	assert_true(board._player.position.is_equal_approx(to))
	assert_true(board._player.scale.is_equal_approx(board._ball_scale()))


func test_command_during_hop_waits_for_landing() -> void:
	var start := board.state.pos
	board._move(_free_move())
	_press(KEY_Z)
	assert_ne(board.state.pos, start, "cofnięcie czeka na lądowanie")
	await wait_seconds(1.2)
	assert_eq(board.state.pos, start)
	assert_true(board._player.position.is_equal_approx(board._player_position()))


func test_red_edges_mark_exactly_blocked_turns() -> void:
	var blocked := 0
	for index in BoardView.LEVEL_COUNT:
		board._load_level(index)
		for side in SIDES:
			var face := board.state.orientation.turned(side).face
			var free := board.state.level.grid.is_visible_from(board.state.pos, face)
			assert_eq(board._blocked_edges[side].visible, not free)
			blocked += int(not free)
	assert_gt(blocked, 0)


func _drag(offset: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = _center() + offset
	board._unhandled_input(motion)


func _drag_toward(side: Vector2i, part: float) -> Vector2:
	return Vector2(-side.x, side.y) * BoardView.BOARD_PX * part


func test_long_drag_turns_only_after_release() -> void:
	var side := _free_side()
	assert_ne(side, Vector2i.ZERO)
	var expected := board.state.orientation.turned(side)
	var offset := _drag_toward(side, 0.7)
	_mouse(_center(), true)
	_drag(offset)
	assert_eq(board.state.turns, 0, "samo przechylenie nie liczy się jako obrót")
	assert_gt(board.pivot.basis.z.dot(expected.basis().z), 0.7, "kostka przechyla się we właściwą stronę")
	_mouse(_center() + offset, false)
	assert_eq(board.state.turns, 1)
	assert_eq(board.state.steps, 0, "puszczenie po przeciągnięciu to nie kliknięcie")
	assert_eq(board.state.orientation.face, expected.face)
	await wait_seconds(BoardView.TURN_TIME + 0.2)
	assert_true(board.pivot.basis.is_equal_approx(expected.basis()))
	assert_true(board._player.position.is_equal_approx(board._player_position()))


func test_short_drag_is_free_peek() -> void:
	var before := board.pivot.basis
	var offset := _drag_toward(_free_side(), 0.4)
	_mouse(_center(), true)
	_drag(offset)
	assert_false(board.pivot.basis.is_equal_approx(before))
	_mouse(_center() + offset, false)
	await wait_seconds(BoardView.SPRING_TIME + 0.2)
	assert_eq(board.state.turns, 0)
	assert_eq(board.state.steps, 0)
	assert_true(board.pivot.basis.is_equal_approx(before))
	assert_almost_eq(board._edge_root.modulate.a, 1.0, 0.001)


func test_drag_to_blocked_side_springs_back() -> void:
	for index in BoardView.LEVEL_COUNT:
		board._load_level(index)
		for side in SIDES:
			if board.state.can_turn(side):
				continue
			var before := board.pivot.basis
			var offset := _drag_toward(side, 0.9)
			_mouse(_center(), true)
			_drag(offset)
			_mouse(_center() + offset, false)
			await wait_seconds(BoardView.SPRING_TIME + 0.6)
			assert_eq(board.state.turns, 0)
			assert_true(board.pivot.basis.is_equal_approx(before))
			assert_true(board._player.scale.is_equal_approx(board._ball_scale()))
			return
	fail_test("w poziomach powinien być zablokowany obrót")


func test_ball_is_bigger_closer_to_camera() -> void:
	board.state.pos = Vector3i(0, 0, 0)
	var far := board._ball_scale().x
	board.state.pos = Vector3i(0, 0, board.state.level.grid.size - 1)
	assert_gt(board._ball_scale().x, far)
