class_name CubeMap
extends SubViewportContainer
## Miniatura całej bryły widziana pod kątem. Patrzy na ten sam świat co główna kamera
## i obraca się razem z nią. Biała ramka to ściana, na którą gracz właśnie patrzy.

const SIZE_PX := 240
## Warstwa widoczna tylko tutaj: krawędzie sześcianu i ramka przedniej ściany.
const LAYER := 2
const EDGE_COLOR := Color("4a5060")
const FRONT_COLOR := Color.WHITE
const TILT_DEGREES := Vector3(-28, 32, 0)

var camera := Camera3D.new()

var _pivot: Node3D
var _edges := Node3D.new()
var _front := Node3D.new()


func _init(pivot: Node3D) -> void:
	_pivot = pivot
	custom_minimum_size = Vector2.ONE * SIZE_PX
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	viewport.add_child(camera)
	viewport.add_child(_edges)
	viewport.add_child(_front)


func set_grid_size(grid_size: int) -> void:
	camera.size = grid_size * 1.75
	for child in _edges.get_children() + _front.get_children():
		child.queue_free()
	var half := grid_size / 2.0
	for axis in 3:
		for a: float in [-half, half]:
			for b: float in [-half, half]:
				var center := Vector3.ZERO
				center[(axis + 1) % 3] = a
				center[(axis + 2) % 3] = b
				_add_bar(_edges, axis, center, grid_size, 0.012, EDGE_COLOR)
				# Krawędzie X i Y leżące z przodu (z = half) tworzą ramkę.
				if axis != 2 and center.z > 0.0:
					_add_bar(_front, axis, center, grid_size, 0.025, FRONT_COLOR)
	_follow()


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	var tilt := Basis.from_euler(TILT_DEGREES * PI / 180.0)
	var view := _pivot.transform.basis * tilt
	camera.transform = Transform3D(view, _pivot.position + view.z * 20.0)
	_edges.position = _pivot.position
	_front.transform = _pivot.transform


func _add_bar(parent: Node3D, axis: int, center: Vector3, grid_size: int, thickness: float, color: Color) -> void:
	var mesh := BoxMesh.new()
	var extent := Vector3.ONE * thickness * grid_size
	extent[axis] += grid_size
	mesh.size = extent
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	var bar := MeshInstance3D.new()
	bar.mesh = mesh
	bar.material_override = material
	bar.position = center
	bar.layers = 1 << (LAYER - 1)
	parent.add_child(bar)
