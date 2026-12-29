extends GutTest

const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


func _all() -> Array[Orientation]:
	var found := {}
	var queue: Array[Orientation] = [Orientation.new()]
	var result: Array[Orientation] = []
	while not queue.is_empty():
		var current: Orientation = queue.pop_back()
		if found.has([current.right, current.up]):
			continue
		found[[current.right, current.up]] = true
		result.append(current)
		for side in SIDES:
			queue.append(current.turned(side))
	return result


func test_turns_reach_all_24_orientations_with_proper_bases() -> void:
	var all := _all()
	assert_eq(all.size(), 24)
	for orientation in all:
		assert_almost_eq(orientation.basis().determinant(), 1.0, 0.001)


func test_turn_brings_side_face_to_front_and_back() -> void:
	for orientation in _all():
		for side in SIDES:
			var next := orientation.turned(side)
			assert_eq(Faces.DIRS[next.face], orientation.delta(side))
			var back := next.turned(-side)
			assert_eq([back.right, back.up], [orientation.right, orientation.up])


func test_four_turns_make_full_circle() -> void:
	for side in SIDES:
		var orientation := Orientation.new()
		for i in 4:
			orientation = orientation.turned(side)
		assert_eq([orientation.right, orientation.up], [Vector3i(1, 0, 0), Vector3i(0, 1, 0)])


func test_screen_mapping_round_trip_and_steps() -> void:
	for orientation in _all():
		for col in 3:
			for row in 3:
				var screen := Vector2i(col, row)
				var pos := orientation.from_screen(screen, 3)
				assert_eq(pos, pos.clampi(0, 2))
				assert_eq(orientation.to_screen(pos, 3), screen)
		var center := Vector3i(1, 1, 1)
		for side in SIDES:
			assert_eq(orientation.to_screen(center + orientation.delta(side), 3), Vector2i(1, 1) + side)
