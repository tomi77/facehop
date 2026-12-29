extends GutTest

var grid: Grid


func before_each() -> void:
	grid = Grid.new(3)


func test_view_axes_form_right_handed_bases() -> void:
	for view in Views.COUNT:
		var right := Vector3(Views.RIGHT[view])
		var up := Vector3(Views.UP[view])
		assert_eq(right.cross(up), Vector3(Views.TOWARD[view]), Views.NAMES[view])


func test_nearest_picks_cell_closest_to_camera_in_each_view() -> void:
	grid.set_cell(Vector3i.ZERO, Grid.Cell.FLOOR)
	for view in Views.COUNT:
		var front: Vector3i = Views.TOWARD[view] * 2
		grid.set_cell(front, Grid.Cell.FLOOR)
		assert_eq(grid.nearest(Vector3i.ZERO, view), front)
		assert_false(grid.is_visible_in(Vector3i.ZERO, view))
		assert_true(grid.is_visible_in(front, view))
		grid.set_cell(front, Grid.Cell.EMPTY)


func test_nearest_of_empty_column_is_none() -> void:
	assert_eq(grid.nearest(Vector3i.ZERO, Views.XY), Grid.NONE)


func test_step_takes_over_depth_of_visible_floor() -> void:
	grid.set_cell(Vector3i(0, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 2), Grid.Cell.FLOOR)
	assert_eq(grid.step(Vector3i(0, 0, 0), Vector2i.RIGHT, Views.XY), Vector3i(1, 0, 2))


func test_step_is_blocked_by_wall_empty_column_and_edge() -> void:
	grid.set_cell(Vector3i(0, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 2), Grid.Cell.WALL)
	assert_eq(grid.step(Vector3i.ZERO, Vector2i(1, 0), Views.XY), Grid.NONE, "ściana")
	assert_eq(grid.step(Vector3i.ZERO, Vector2i(0, 1), Views.XY), Grid.NONE, "pusto")
	assert_eq(grid.step(Vector3i.ZERO, Vector2i(-1, 0), Views.XY), Grid.NONE, "krawędź")


func test_wall_behind_floor_does_not_block() -> void:
	grid.set_cell(Vector3i(0, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 0), Grid.Cell.WALL)
	grid.set_cell(Vector3i(1, 0, 1), Grid.Cell.FLOOR)
	assert_eq(grid.step(Vector3i.ZERO, Vector2i(1, 0), Views.XY), Vector3i(1, 0, 1))
