extends GutTest

# A=(0,0,0), pole (1,0,1), B=(1,1,1). W XZ kolumnę pola (1,0,1) zasłania B.
const TEXT := "name: T\nsize: 2\nview: XY\n---\n..\nA.\n---\n.B\n.o\n"

var state: GameState


func before_each() -> void:
	state = GameState.new(LevelLoader.parse(TEXT))


func test_move_changes_depth_and_counts_step() -> void:
	assert_true(state.try_move(Vector2i(1, 0)))
	assert_eq(state.pos, Vector3i(1, 0, 1))
	assert_eq(state.steps, 1)


func test_blocked_move_changes_nothing() -> void:
	assert_false(state.try_move(Vector2i(0, 1)))
	assert_eq(state.pos, Vector3i.ZERO)
	assert_eq(state.steps, 0)


func test_every_move_is_reversible() -> void:
	state.try_move(Vector2i(1, 0))
	assert_true(state.try_move(Vector2i(-1, 0)))
	assert_eq(state.pos, Vector3i.ZERO)


func test_view_switch_requires_visible_player() -> void:
	assert_true(state.try_view(Views.XZ))
	assert_true(state.try_view(Views.XY))
	assert_eq(state.switches, 2)
	state.try_move(Vector2i(1, 0))
	assert_false(state.try_view(Views.XZ), "B zasłania postać")
	assert_eq(state.view, Views.XY)
	assert_eq(state.switches, 2)


func test_switch_to_current_view_is_ignored() -> void:
	assert_false(state.try_view(Views.XY))
	assert_eq(state.switches, 0)


func test_undo_restores_position_view_and_counters() -> void:
	assert_false(state.undo(), "pusta historia")
	state.try_view(Views.XZ)
	state.try_view(Views.XY)
	state.try_move(Vector2i(1, 0))
	assert_true(state.undo())
	assert_eq([state.pos, state.view, state.steps, state.switches], [Vector3i.ZERO, Views.XY, 0, 2])
	assert_true(state.undo())
	assert_eq([state.view, state.switches], [Views.XZ, 1])


func test_win_and_restart() -> void:
	state.try_move(Vector2i(1, 0))
	assert_false(state.is_won())
	state.try_move(Vector2i(0, 1))
	assert_true(state.is_won())
	assert_false(state.try_move(Vector2i(0, -1)), "po wygranej ruch zablokowany")
	state.restart()
	assert_eq([state.pos, state.steps, state.is_won()], [Vector3i.ZERO, 0, false])
	assert_false(state.undo(), "restart czyści historię")
