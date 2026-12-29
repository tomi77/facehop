extends GutTest

const FRONT := Faces.FRONT
const RIGHT := Vector3i(1, 0, 0)
const UP := Vector3i(0, 1, 0)

var grid: Grid


func before_each() -> void:
	grid = Grid.new(3)


func test_neighbors_are_perpendicular_faces() -> void:
	for face in Faces.COUNT:
		assert_eq(Faces.of(Faces.DIRS[face]), face)
		for side in Faces.COUNT:
			var perpendicular := Vector3(Faces.DIRS[face]).dot(Vector3(Faces.DIRS[side])) == 0.0
			assert_eq(Faces.NEIGHBORS[face].has(side), perpendicular)


func test_nearest_picks_cell_closest_to_camera_from_each_face() -> void:
	var center := Vector3i(1, 1, 1)
	grid.set_cell(center, Grid.Cell.FLOOR)
	for face in Faces.COUNT:
		var front := center + Faces.DIRS[face]
		grid.set_cell(front, Grid.Cell.FLOOR)
		assert_eq(Faces.depth(front, face, 3), 2)
		assert_eq(grid.nearest(center, face), front)
		assert_false(grid.is_visible_from(center, face))
		assert_true(grid.is_visible_from(front, face))
		grid.set_cell(front, Grid.Cell.EMPTY)


func test_nearest_of_empty_column_is_none() -> void:
	assert_eq(grid.nearest(Vector3i.ZERO, FRONT), Grid.NONE)


func test_step_takes_over_depth_of_visible_floor() -> void:
	grid.set_cell(Vector3i(0, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 1), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 2), Grid.Cell.FLOOR)
	assert_eq(grid.step(Vector3i.ZERO, RIGHT, FRONT), Vector3i(1, 0, 2))
	assert_eq(grid.step(Vector3i.ZERO, RIGHT, FRONT + 1), Vector3i(1, 0, 1), "od tyłu bliżej jest z=1")


func test_step_is_blocked_by_wall_empty_column_and_edge() -> void:
	grid.set_cell(Vector3i(0, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 2), Grid.Cell.WALL)
	assert_eq(grid.step(Vector3i.ZERO, RIGHT, FRONT), Grid.NONE, "ściana")
	assert_eq(grid.step(Vector3i.ZERO, UP, FRONT), Grid.NONE, "pusto")
	assert_eq(grid.step(Vector3i.ZERO, -RIGHT, FRONT), Grid.NONE, "krawędź")


func test_reachable_follows_depth_jumps_and_stops_at_gaps() -> void:
	grid.set_cell(Vector3i(0, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 2), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(2, 2, 0), Grid.Cell.FLOOR)
	assert_eq(grid.reachable(Vector3i.ZERO, FRONT).keys(), [Vector3i(0, 0, 0), Vector3i(1, 0, 2)])


func test_wall_behind_floor_does_not_block() -> void:
	grid.set_cell(Vector3i(0, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 0), Grid.Cell.WALL)
	grid.set_cell(Vector3i(1, 0, 1), Grid.Cell.FLOOR)
	assert_eq(grid.step(Vector3i.ZERO, RIGHT, FRONT), Vector3i(1, 0, 1))
