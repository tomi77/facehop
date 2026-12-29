class_name BlockMeshes
extends RefCounted
## Buduje zaokrąglone klocki. Rodzaj widać po kształcie, nie tylko po kolorze:
## pole jest gładkie, ściana ma na każdym boku krzyżyk, a cel pierścień.
## Kolor wierzchołka przyciemnia bryłę względem znaku, resztę koloru daje materiał.

const HALF := 0.47
const RADIUS := 0.09
const CORNER_STEPS := 3
## Znak leży tuż nad bokiem. Wyższy wystawałby w rzucie zza sąsiadów i zdradzał ukryte klocki.
const MARK_TOP := HALF + 0.001
const WALL_TINT := Color(0.55, 0.55, 0.55)
const GOAL_TINT := Color(0.28, 0.72, 0.46)
const RING_STEPS := 28


static func floor_block() -> ArrayMesh:
	var tool := _begin()
	_add_body(tool, Color.WHITE)
	return tool.commit()


static func wall_block() -> ArrayMesh:
	var tool := _begin()
	_add_body(tool, WALL_TINT)
	for face in _faces():
		for angle: float in [PI / 4.0, -PI / 4.0]:
			_add_bar(tool, face * Basis(Vector3.BACK, angle), 0.27, 0.055)
	return tool.commit()


static func goal_block() -> ArrayMesh:
	var tool := _begin()
	_add_body(tool, GOAL_TINT)
	for face in _faces():
		for i in RING_STEPS:
			var a := Vector2.from_angle(TAU * i / RING_STEPS)
			var b := Vector2.from_angle(TAU * (i + 1) / RING_STEPS)
			_add_quad(tool, face, [_at(a * 0.22), _at(a * 0.32), _at(b * 0.32), _at(b * 0.22)], Vector3.BACK)
	return tool.commit()


static func _begin() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


static func _at(point: Vector2) -> Vector3:
	return Vector3(point.x, point.y, MARK_TOP)


## Układy sześciu boków: oś Z każdego wskazuje na zewnątrz klocka.
static func _faces() -> Array[Basis]:
	var result: Array[Basis] = []
	for dir: Vector3i in Faces.DIRS:
		var out := Vector3(dir)
		var up := Vector3(out.y, out.z, out.x)
		result.append(Basis(up.cross(out), up, out))
	return result


static func _add_body(tool: SurfaceTool, tint: Color) -> void:
	var inner := HALF - RADIUS
	var lines: Array[float] = []
	for i in CORNER_STEPS + 1:
		lines.append(inner + RADIUS * tan(PI / 4.0 * i / CORNER_STEPS))
	var coords: Array[float] = []
	for i in range(CORNER_STEPS, -1, -1):
		coords.append(-lines[i])
	coords.append_array(lines)
	for face in _faces():
		for i in coords.size() - 1:
			for j in coords.size() - 1:
				var corners: Array[Vector3] = []
				var normals: Array[Vector3] = []
				for at: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var on_cube := Vector3(coords[i + at.x], coords[j + at.y], HALF)
					var core := on_cube.clamp(Vector3.ONE * -inner, Vector3.ONE * inner)
					var normal := (on_cube - core).normalized()
					corners.append(face * (core + normal * RADIUS))
					normals.append(face * normal)
				_add_triangle(tool, corners, normals, [0, 1, 2], tint)
				_add_triangle(tool, corners, normals, [0, 2, 3], tint)


static func _add_bar(tool: SurfaceTool, face: Basis, length: float, width: float) -> void:
	var top: Array[Vector3] = [
		_at(Vector2(-length, -width)), _at(Vector2(length, -width)),
		_at(Vector2(length, width)), _at(Vector2(-length, width)),
	]
	_add_quad(tool, face, top, Vector3.BACK)


static func _add_quad(tool: SurfaceTool, face: Basis, points: Array[Vector3], normal: Vector3) -> void:
	var corners: Array[Vector3] = []
	var normals: Array[Vector3] = []
	for point in points:
		corners.append(face * point)
		normals.append(face * normal)
	_add_triangle(tool, corners, normals, [0, 1, 2], Color.WHITE)
	_add_triangle(tool, corners, normals, [0, 2, 3], Color.WHITE)


## Godot rysuje trójkąty ułożone zgodnie z ruchem wskazówek zegara.
static func _add_triangle(tool: SurfaceTool, points: Array[Vector3], normals: Array[Vector3], order: Array, tint: Color) -> void:
	var a := points[order[0]]
	var turn := (points[order[1]] - a).cross(points[order[2]] - a)
	if turn.dot(normals[order[0]]) > 0.0:
		order = [order[0], order[2], order[1]]
	for i: int in order:
		tool.set_color(tint)
		tool.set_normal(normals[i])
		tool.add_vertex(points[i])
