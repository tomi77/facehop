class_name BoardView
extends Node3D
## Rysuje GameState i zamienia klawisze, mysz i dotyk na ruchy. Nie zawiera reguł gry.

const LEVEL_COUNT := 12
const TURN_TIME := 0.6
const MOVE_TIME := 0.2
## Skok w głąb trwa dłużej o tyle na każdą pokonaną warstwę.
const DEPTH_TIME := 0.05
const HOP_HEIGHT := 0.6
const BOARD_PX := 360.0
const PREVIEW_DISTANCE_PX := 270.0
const DRAG_PX := 50.0
const BLOCKED_EDGE_PX := 6.0
const FLOOR_COLOR := Color("8fb8de")
const WALL_COLOR := Color("8a4b4b")
const GOAL_COLOR := Color("5fd068")
const PLAYER_COLOR := Color("ffd23f")
const FAR_BRIGHTNESS := 0.45
const MOVE_KEYS := {
	KEY_RIGHT: Vector2i(1, 0), KEY_LEFT: Vector2i(-1, 0),
	KEY_UP: Vector2i(0, 1), KEY_DOWN: Vector2i(0, -1),
}
## Kierunek = z której strony wchodzi nowa ściana.
const TURN_KEYS := {
	KEY_D: Vector2i(1, 0), KEY_A: Vector2i(-1, 0),
	KEY_W: Vector2i(0, 1), KEY_S: Vector2i(0, -1),
}

var level_index := 0
var state: GameState
var blocks: Dictionary = {}
var pivot := Node3D.new()
var cube_map := CubeMap.new(pivot)

var _min_turns := 0
var _board := Node3D.new()
var _camera := Camera3D.new()
var _player := MeshInstance3D.new()
var _title := Label.new()
var _status := Label.new()
var _message := Label.new()
var _tween: Tween
var _queued := Callable()
var _previews: Array[FacePreview] = []
var _preview_root := Control.new()
## Czerwone krawędzie planszy po stronach, w które nie można obrócić: Vector2i -> ColorRect.
var _blocked_edges := {}
var _edge_root := Control.new()
var _press_at := Vector2.INF


func _ready() -> void:
	_build_scene()
	_build_hud()
	get_viewport().size_changed.connect(_fit_camera)
	_load_level(0)


func _unhandled_input(event: InputEvent) -> void:
	if state == null:
		return
	if event is InputEventKey and event.physical_keycode == KEY_SPACE:
		_preview_root.visible = event.pressed
	elif event is InputEventKey and event.pressed:
		_on_key(event)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_at = event.position
		elif _press_at != Vector2.INF:
			_press_at = Vector2.INF
			_on_tap(event.position)
	elif event is InputEventMouseMotion and _press_at != Vector2.INF:
		var drag: Vector2 = event.position - _press_at
		if drag.length() >= DRAG_PX:
			_press_at = Vector2.INF
			_turn(turn_for_drag(drag))


## Puszczenie spacji poza oknem do gry nie dociera.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_preview_root.visible = false


## Przeciągnięcie w lewo odsłania prawą ścianę, w górę ekranu: dolną.
static func turn_for_drag(drag: Vector2) -> Vector2i:
	if absf(drag.x) >= absf(drag.y):
		return Vector2i(-int(signf(drag.x)), 0)
	return Vector2i(0, int(signf(drag.y)))


func _on_key(key: InputEventKey) -> void:
	var code := key.physical_keycode
	if key.echo and (_is_busy() or not MOVE_KEYS.has(code)):
		return
	if MOVE_KEYS.has(code):
		_move(MOVE_KEYS[code])
	elif TURN_KEYS.has(code):
		_turn(TURN_KEYS[code])
	elif code == KEY_ENTER:
		_next_level()
	elif code == KEY_Z:
		_undo()
	elif code == KEY_R:
		_restart()


func _on_tap(point: Vector2) -> void:
	if state.is_won():
		_next_level()
		return
	for preview in _previews:
		if _preview_root.visible and preview.get_global_rect().has_point(point):
			_turn(preview.side)
			return
	var size := state.level.grid.size
	var offset := point - get_viewport().get_visible_rect().get_center()
	var cell := Vector2i((Vector2(offset.x, -offset.y) / BOARD_PX * size + Vector2.ONE * size / 2.0).floor())
	var dir := cell - state.orientation.to_screen(state.pos, size)
	if absi(dir.x) + absi(dir.y) == 1:
		_move(dir)


func _is_busy() -> bool:
	return _tween != null and _tween.is_running()


## Polecenie wydane w trakcie animacji czeka na jej koniec; liczy się ostatnie.
func _postponed(action: Callable) -> bool:
	if _is_busy():
		_queued = action
		return true
	return false


func _start_tween() -> void:
	_tween = create_tween()
	_tween.finished.connect(_run_queued)


func _run_queued() -> void:
	var action := _queued
	_queued = Callable()
	if action.is_valid():
		action.call()


func _undo() -> void:
	if not _postponed(_undo) and state.undo():
		_animate()


func _restart() -> void:
	if not _postponed(_restart):
		state.restart()
		_animate()


func _move(dir: Vector2i) -> void:
	if not _postponed(_move.bind(dir)) and state.try_move(dir):
		_animate()


func _turn(dir: Vector2i) -> void:
	if _postponed(_turn.bind(dir)) or state.is_won():
		return
	if state.try_turn(dir):
		_animate()
		return
	_start_tween()
	for i in 2:
		_tween.tween_property(_player, "scale", Vector3.ONE * 0.3, 0.07)
		_tween.tween_property(_player, "scale", Vector3.ONE, 0.07)


func _next_level() -> void:
	if not _postponed(_next_level) and state.is_won() and level_index + 1 < LEVEL_COUNT:
		_load_level(level_index + 1)


func _load_level(index: int) -> void:
	level_index = index
	var level := LevelLoader.load_file("res://levels/%02d.txt" % (index + 1))
	if level.error != "":
		state = null
		_message.text = "Błąd poziomu %d: %s" % [index + 1, level.error]
		push_error(_message.text)
		return
	state = GameState.new(level)
	_min_turns = Solver.min_turns(level)
	_build_blocks(level)
	_fit_camera()
	pivot.position = Vector3.ONE * (level.grid.size - 1) / 2.0
	pivot.basis = state.orientation.basis()
	cube_map.set_grid_size(level.grid.size)
	_player.position = _player_position()
	for pos: Vector3i in blocks:
		_material(pos).albedo_color = _color(pos)
	_update_hud()


## Plansza ma zawsze BOARD_PX pikseli, żeby podglądy i kliknięcia do niej pasowały.
func _fit_camera() -> void:
	if state != null:
		_camera.size = state.level.grid.size * get_viewport().get_visible_rect().size.y / BOARD_PX


func _build_blocks(level: Level) -> void:
	for block: MeshInstance3D in blocks.values():
		block.queue_free()
	blocks.clear()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.94
	for pos: Vector3i in level.grid.occupied():
		var block := MeshInstance3D.new()
		var material := StandardMaterial3D.new()
		material.roughness = 1.0
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		block.mesh = mesh
		block.material_override = material
		block.position = pos
		_board.add_child(block)
		blocks[pos] = block


func _animate() -> void:
	var target := state.orientation.basis().get_rotation_quaternion()
	var turning := not pivot.quaternion.is_equal_approx(target)
	var from := _player.position
	var to := _player_position()
	var old_normal := pivot.basis.z
	var normal := Vector3(Faces.DIRS[state.orientation.face])
	var layers := absf((to - from).dot(normal))
	var duration := TURN_TIME if turning else MOVE_TIME + DEPTH_TIME * layers
	# Łuk wybrzusza się ku kamerze. Połowa różnicy głębokości podnosi go nad krawędź
	# wyższego klocka. Przy obrocie kulka omija krawędź, więc leci na zewnątrz obu ścian.
	var arc := normal * (HOP_HEIGHT + layers / 2.0)
	if turning and not old_normal.is_equal_approx(-normal):
		arc = (old_normal + normal) * HOP_HEIGHT
	_start_tween()
	_tween.set_parallel().set_trans(Tween.TRANS_SINE)
	var hop := _tween.tween_method(_hop.bind(from, to, arc), 0.0, 1.0, duration)
	if not turning:
		hop.set_trans(Tween.TRANS_LINEAR)
	if turning:
		_tween.tween_property(pivot, "quaternion", target, duration)
		for pos: Vector3i in blocks:
			_tween.tween_property(_material(pos), "albedo_color", _color(pos), duration)
		# Obracana bryła nachodzi na podglądy i krawędzie, więc wracają dopiero pod koniec.
		_preview_root.modulate.a = 0.0
		_edge_root.modulate.a = 0.0
		for root: Control in [_preview_root, _edge_root]:
			_tween.tween_property(root, "modulate:a", 1.0, duration * 0.3).set_delay(duration * 0.7)
	_update_hud()


## Kulka rośnie w locie, bo w płaskim rzucie samego zbliżenia do kamery nie widać.
func _hop(t: float, from: Vector3, to: Vector3, arc: Vector3) -> void:
	var height := 4.0 * t * (1.0 - t)
	_player.position = from.lerp(to, t) + arc * height
	_player.scale = Vector3.ONE * (1.0 + 0.4 * height)


## Postać leży na ścianie klocka zwróconej do kamery.
func _player_position() -> Vector3:
	return Vector3(state.pos) + Vector3(Faces.DIRS[state.orientation.face]) * 0.6


func _material(pos: Vector3i) -> StandardMaterial3D:
	return blocks[pos].material_override


func _color(pos: Vector3i) -> Color:
	return cell_color(state.level, pos, state.orientation.face)


static func cell_color(level: Level, pos: Vector3i, face: int) -> Color:
	var base := FLOOR_COLOR
	if pos == level.goal:
		base = GOAL_COLOR
	elif level.grid.get_cell(pos) == Grid.Cell.WALL:
		base = WALL_COLOR
	var size := level.grid.size
	var nearness := float(Faces.depth(pos, face, size)) / maxi(size - 1, 1)
	var brightness := lerpf(FAR_BRIGHTNESS, 1.0, nearness)
	return Color(base.r * brightness, base.g * brightness, base.b * brightness)


func _build_scene() -> void:
	add_child(_board)
	add_child(pivot)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.position = Vector3(0, 0, 20)
	_camera.set_cull_mask_value(CubeMap.LAYER, false)
	pivot.add_child(_camera)
	# Skośne światło obraca się z kamerą: w rzucie wszystkie ściany są równo jasne,
	# a w trakcie obrotu cieniowanie zdradza bryłę.
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-25, 35, 0)  # z prawej, bo miniatura pokazuje prawy bok
	_camera.add_child(light)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("14161c")
	# Skośne światło daje przedniej ścianie ok. 0,74 jasności, resztę dopełnia otoczenie.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.26
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = PLAYER_COLOR
	# Przezroczystość przesuwa rysowanie za klocki, więc no_depth_test działa.
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	_player.mesh = sphere
	_player.material_override = material
	_board.add_child(_player)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	for root: Control in [_edge_root, _preview_root]:
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(root)
		root.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_preview_root.visible = false
	for key: Key in TURN_KEYS:
		var preview := FacePreview.new(TURN_KEYS[key], OS.get_keycode_string(key))
		_previews.append(preview)
		_preview_root.add_child(preview)
		var center := Vector2(preview.side.x, -preview.side.y) * PREVIEW_DISTANCE_PX
		preview.position = center - Vector2.ONE * FacePreview.BOARD_PX / 2.0
		_add_blocked_edge(preview.side)

	layer.add_child(cube_map)
	# Bez marginesu, bo tło miniatury zasłoniłoby prawy podgląd.
	cube_map.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(24, 16)
	layer.add_child(box)
	_title.add_theme_font_size_override("font_size", 26)
	_status.add_theme_font_size_override("font_size", 20)
	_message.add_theme_font_size_override("font_size", 24)
	_message.modulate = GOAL_COLOR
	for label: Label in [_title, _status, _message]:
		box.add_child(label)

	var help := Label.new()
	help.text = "Ruch: strzałki lub kliknięcie sąsiedniego pola\nObrót: WASD, przeciągnięcie\nSpacja (przytrzymaj): podgląd sąsiednich ścian\nZ: cofnij   R: restart"
	help.modulate = Color(1, 1, 1, 0.6)
	help.add_theme_font_size_override("font_size", 15)
	layer.add_child(help)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)


func _add_blocked_edge(side: Vector2i) -> void:
	var edge := ColorRect.new()
	edge.color = FacePreview.BLOCKED_COLOR
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.size = Vector2(BLOCKED_EDGE_PX, BOARD_PX) if side.x != 0 else Vector2(BOARD_PX, BLOCKED_EDGE_PX)
	edge.position = Vector2(side.x, -side.y) * (BOARD_PX / 2.0 + BLOCKED_EDGE_PX) - edge.size / 2.0
	_edge_root.add_child(edge)
	_blocked_edges[side] = edge


func _update_hud() -> void:
	for preview in _previews:
		preview.show_state(state)
		_blocked_edges[preview.side].visible = not state.is_won() and not state.can_turn(preview.side)
	_title.text = "%d/%d  %s" % [level_index + 1, LEVEL_COUNT, state.level.name]
	_status.text = "Obroty: %d (minimum %d)   Kroki: %d" % [state.turns, _min_turns, state.steps]
	if not state.is_won():
		_message.text = ""
	elif level_index + 1 < LEVEL_COUNT:
		_message.text = "Cel osiągnięty!\nEnter lub kliknięcie: dalej"
	else:
		_message.text = "To był ostatni poziom!"
