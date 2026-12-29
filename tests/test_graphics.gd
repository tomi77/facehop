extends GutTest


func test_every_block_fits_in_its_cell_and_faces_outward() -> void:
	for mesh: ArrayMesh in [BlockMeshes.floor_block(), BlockMeshes.wall_block(), BlockMeshes.goal_block()]:
		var box := mesh.get_aabb()
		assert_lt(box.size[box.size.max_axis_index()], 2.0 * BlockMeshes.HALF + 0.01, "znak nie może wystawać zza sąsiadów")
		assert_almost_eq(box.get_center().length(), 0.0, 0.001)
		var data := mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var inverted := 0
		for i in range(0, vertices.size(), 3):
			var turn := (vertices[i + 1] - vertices[i]).cross(vertices[i + 2] - vertices[i])
			inverted += int(turn.dot(normals[i]) > 0.0)
		assert_eq(inverted, 0)


func test_farther_blocks_fade_but_stay_visible() -> void:
	for index in [0, 4, 8]:
		var palette := Palette.for_level(index)
		var near := palette.fogged(palette.floor_color, 1.0)
		var far := palette.fogged(palette.floor_color, 0.0)
		assert_eq(near, palette.floor_color)
		var background := palette.background.get_luminance()
		assert_lt(absf(far.get_luminance() - background), absf(near.get_luminance() - background))
		assert_gt(absf(far.get_luminance() - background), 0.05)
