extends GutTest

const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

const PROGRESS_PATH := "user://test_board_progress.cfg"

var board: BoardView


func before_each() -> void:
	DirAccess.remove_absolute(PROGRESS_PATH)
	board = _new_board()


func after_all() -> void:
	DirAccess.remove_absolute(PROGRESS_PATH)


func _new_board() -> BoardView:
	var view: BoardView = load("res://scenes/main.tscn").instantiate()
	view.progress_path = PROGRESS_PATH
	add_child_autofree(view)
	return view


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
	board._tween.pause()  # stałe kroki zamiast klatek, żeby wynik nie zależał od obciążenia
	while board._tween.custom_step(0.01):
		peak = maxf(peak, board._player.position.dot(normal))
	assert_gt(peak, top + 0.2)
	assert_true(board.pivot.basis.is_equal_approx(board.state.orientation.basis()), "przechył wraca")
	assert_true(board._player.position.is_equal_approx(to))
	assert_true(board._player.scale.is_equal_approx(board._ball_scale()))


func test_command_during_hop_waits_for_landing() -> void:
	var start := board.state.pos
	board._move(_free_move())
	board._undo_button.pressed.emit()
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


func _win_level(index: int) -> void:
	board._load_level(index)
	var keys: Array = LevelAnalyzer.shortest(board.state.level).path
	for i in range(1, keys.size()):
		for side in SIDES:
			var next: Vector4i = keys[i]
			var orientation := board.state.orientation
			if next.w != orientation.face:
				if orientation.turned(side).face == next.w:
					board._turn(side)
					break
			elif board.state.level.grid.step(board.state.pos, orientation.delta(side), orientation.face) == Vector3i(next.x, next.y, next.z):
				board._move(side)
				break
		if i + 1 < keys.size():
			while board._is_busy():
				await wait_process_frames(1)
	assert_true(board.state.is_won())


func test_win_loads_next_level_by_itself() -> void:
	await _win_level(0)
	board._undo()  # polecenie po wygranej nie może przejść do następnego poziomu
	await wait_seconds(4.0)
	assert_eq(board.level_index, 1)
	assert_false(board._is_busy())
	assert_eq(board.state.pos, board.state.level.start)
	assert_true(board.pivot.basis.is_equal_approx(board.state.orientation.basis()))
	assert_true(board._player.scale.is_equal_approx(board._ball_scale()))
	for block: MeshInstance3D in board.blocks.values():
		assert_true(block.scale.is_equal_approx(Vector3.ONE))


func test_last_level_stays_and_can_be_restarted() -> void:
	await _win_level(BoardView.LEVEL_COUNT - 1)
	await wait_seconds(2.0)
	assert_eq(board.level_index, BoardView.LEVEL_COUNT - 1)
	assert_false(board._restart_button.disabled)
	board._restart_button.pressed.emit()
	await wait_seconds(BoardView.TURN_TIME + 0.4)
	assert_false(board.state.is_won())


func test_buttons_are_disabled_until_there_is_something_to_undo() -> void:
	assert_true(board._undo_button.disabled)
	assert_true(board._restart_button.disabled)
	board._move(_free_move())
	assert_false(board._undo_button.disabled)
	assert_false(board._restart_button.disabled)


func test_reopened_game_continues_after_won_level() -> void:
	await _win_level(0)
	await wait_seconds(0.6)  # zamknięcie w trakcie animacji wygranej
	assert_eq(board.level_index, 0)
	assert_eq(_new_board().level_index, 1)


func test_arrows_browse_only_unlocked_levels() -> void:
	assert_true(board._previous_button.disabled)
	assert_true(board._next_button.disabled)
	board._browse(1)
	assert_eq(board.level_index, 0, "poziom 2 jest zablokowany")
	board._load_level(2)
	assert_true(board._next_button.disabled)
	board._previous_button.pressed.emit()
	assert_eq(board.level_index, 1)
	assert_false(board._next_button.disabled)
	assert_false(board._previous_button.disabled)
	await wait_seconds(1.5)
	assert_false(board._is_busy())


func test_results_describe_first_win_and_current_level() -> void:
	board._move(_free_move())
	await wait_seconds(0.6)
	board._undo()
	await wait_seconds(0.6)
	board._restart()
	await wait_seconds(0.6)
	var offset := _drag_toward(SIDES[0], 0.3)
	_mouse(_center(), true)
	_drag(offset)
	_mouse(_center() + offset, false)
	assert_string_contains(board._results_text(), "W TOKU")
	assert_string_contains(board._results_text(), "podglądy 1, cofnięcia 1, restarty 1, czas 0:0")
	await wait_seconds(0.6)
	await _win_level(0)
	await wait_seconds(0.6)
	var text := board._results_text()
	assert_string_contains(text, "1. Skrót: obroty 0 (min. 0)")
	assert_false("W TOKU" in text)


func test_shadow_lies_under_ball_after_hop_and_turn() -> void:
	board._move(_free_move())
	await wait_seconds(1.0)
	board._turn(_free_side())
	await wait_seconds(BoardView.TURN_TIME + 0.3)
	var front := board._front()
	var gap := board._player.position - board._shadow.position
	assert_almost_eq(gap.dot(front), BoardView.BALL_HEIGHT - BlockMeshes.HALF, 0.01)
	assert_lt((gap - front * gap.dot(front)).length(), 0.06)
	assert_gt(board._shadow.basis.z.normalized().dot(front), 0.99)
	assert_almost_eq(board._shadow_material.albedo_color.a, 1.0, 0.001)


func test_sound_button_mutes_and_is_remembered() -> void:
	board._sound_button.pressed.emit()
	assert_false(board._sounds.enabled)
	assert_false(_new_board()._sounds.enabled)
	board._sound_button.pressed.emit()
	assert_true(board._sounds.enabled)


func test_about_shows_license_and_pauses_clock() -> void:
	assert_false(board._about.visible)
	board._about_button.pressed.emit()
	assert_true(board._about.visible)
	assert_string_contains(board._about._text.text, "Juan Linietsky")
	assert_string_contains(board._about._text.text, "FreeType")
	var before := board._attempt.seconds
	await wait_seconds(0.3)
	assert_eq(board._attempt.seconds, before)
