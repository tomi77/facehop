extends GutTest

# A=(0,0,0), pole (1,0,1), B=(1,1,1). Pole (1,0,1) z góry zasłania B.
const TEXT := "name: T\nsize: 2\n---\n..\nA.\n---\n.B\n.o\n"
const RIGHT := Vector2i(1, 0)
const LEFT := Vector2i(-1, 0)
const UP := Vector2i(0, 1)
const DOWN := Vector2i(0, -1)

var state: GameState


func before_each() -> void:
	state = GameState.new(LevelLoader.parse(TEXT))


func test_move_changes_depth_and_counts_step() -> void:
	assert_true(state.try_move(RIGHT))
	assert_eq(state.pos, Vector3i(1, 0, 1))
	assert_eq(state.steps, 1)


func test_blocked_move_changes_nothing() -> void:
	assert_false(state.try_move(UP))
	assert_eq(state.pos, Vector3i.ZERO)
	assert_eq(state.steps, 0)


func test_every_move_is_reversible() -> void:
	state.try_move(RIGHT)
	assert_true(state.try_move(LEFT))
	assert_eq(state.pos, Vector3i.ZERO)


func test_turn_requires_visible_player() -> void:
	assert_true(state.try_turn(UP))
	assert_true(state.try_turn(DOWN))
	assert_eq(state.turns, 2)
	state.try_move(RIGHT)
	assert_false(state.try_turn(UP), "B zasłania postać")
	assert_eq(state.orientation.face, Faces.FRONT)
	assert_eq(state.turns, 2)


func test_undo_restores_position_orientation_and_counters() -> void:
	assert_false(state.undo(), "pusta historia")
	state.try_turn(UP)
	state.try_turn(DOWN)
	state.try_move(RIGHT)
	assert_true(state.undo())
	assert_eq([state.pos, state.orientation.face, state.steps, state.turns], [Vector3i.ZERO, Faces.FRONT, 0, 2])
	assert_true(state.undo())
	assert_eq([Faces.DIRS[state.orientation.face], state.turns], [Vector3i(0, 1, 0), 1])


func test_win_and_restart() -> void:
	state.try_move(RIGHT)
	assert_false(state.is_won())
	state.try_move(UP)
	assert_true(state.is_won())
	assert_false(state.try_move(DOWN), "po wygranej ruch zablokowany")
	assert_false(state.try_turn(RIGHT), "po wygranej obrót zablokowany")
	state.restart()
	assert_eq([state.pos, state.steps, state.is_won()], [Vector3i.ZERO, 0, false])
	assert_false(state.undo(), "restart czyści historię")
