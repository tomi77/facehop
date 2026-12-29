class_name BoardView
extends Node3D
## Rysuje GameState i zamienia klawisze na ruchy. Nie zawiera reguł gry.

const LEVEL_COUNT := 12
const TURN_TIME := 0.6
const MOVE_TIME := 0.12
const FLOOR_COLOR := Color("8fb8de")
const WALL_COLOR := Color("8a4b4b")
const GOAL_COLOR := Color("5fd068")
const PLAYER_COLOR := Color("ffd23f")
const FAR_BRIGHTNESS := 0.45
const MOVE_KEYS := {
	KEY_RIGHT: Vector2i(1, 0), KEY_D: Vector2i(1, 0),
	KEY_LEFT: Vector2i(-1, 0), KEY_A: Vector2i(-1, 0),
	KEY_UP: Vector2i(0, 1), KEY_W: Vector2i(0, 1),
	KEY_DOWN: Vector2i(0, -1), KEY_S: Vector2i(0, -1),
}
const VIEW_KEYS := { KEY_1: Views.XY, KEY_2: Views.XZ, KEY_3: Views.YZ }

var level_index := 0
var state: GameState
var blocks: Dictionary = {}
var pivot := Node3D.new()

var _min_switches := 0
var _board := Node3D.new()
var _camera := Camera3D.new()
var _player := MeshInstance3D.new()
var _status := Label.new()
var _message := Label.new()
var _tween: Tween
var _previews: Array[ProjectionPreview] = []


func _ready() -> void:
	_build_scene()
	_build_hud()
	_load_level(0)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or state == null:
		return
	if _tween != null and _tween.is_running():
		return
	var code := key.physical_keycode
	if MOVE_KEYS.has(code):
		if state.try_move(MOVE_KEYS[code]):
			_animate(MOVE_TIME)
	elif key.echo:
		return
	elif VIEW_KEYS.has(code):
		_switch_view(VIEW_KEYS[code])
	elif code == KEY_Z:
		var old_view := state.view
		if state.undo():
			_animate(MOVE_TIME if state.view == old_view else TURN_TIME)
	elif code == KEY_R:
		state.restart()
		_animate(TURN_TIME)
	elif code == KEY_ENTER and state.is_won() and level_index + 1 < LEVEL_COUNT:
		_load_level(level_index + 1)


func _switch_view(view: int) -> void:
	if state.try_view(view):
		_animate(TURN_TIME)
	elif view != state.view and not state.is_won():
		_tween = create_tween()
		for i in 2:
			_tween.tween_property(_player, "scale", Vector3.ONE * 0.3, 0.07)
			_tween.tween_property(_player, "scale", Vector3.ONE, 0.07)


func _load_level(index: int) -> void:
	level_index = index
	var level := LevelLoader.load_file("res://levels/%02d.txt" % (index + 1))
	if level.error != "":
		state = null
		_message.text = "Błąd poziomu %d: %s" % [index + 1, level.error]
		push_error(_message.text)
		return
	state = GameState.new(level)
	_min_switches = Solver.min_switches(level)
	_build_blocks(level)
	# Zapas mieści bryłę obróconą w trakcie zmiany widoku.
	_camera.size = level.grid.size * 1.6
	pivot.position = Vector3.ONE * (level.grid.size - 1) / 2.0
	pivot.basis = Views.basis(state.view)
	_player.position = _player_position()
	for pos: Vector3i in blocks:
		_material(pos).albedo_color = _color(pos)
	_update_hud()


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


func _animate(duration: float) -> void:
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_player, "position", _player_position(), duration)
	var target := Views.basis(state.view).get_rotation_quaternion()
	if not pivot.quaternion.is_equal_approx(target):
		_tween.tween_property(pivot, "quaternion", target, duration)
		for pos: Vector3i in blocks:
			_tween.tween_property(_material(pos), "albedo_color", _color(pos), duration)
	_update_hud()


## Postać leży na ścianie klocka zwróconej do kamery.
func _player_position() -> Vector3:
	return Vector3(state.pos) + Vector3(Views.TOWARD[state.view]) * 0.6


func _material(pos: Vector3i) -> StandardMaterial3D:
	return blocks[pos].material_override


func _color(pos: Vector3i) -> Color:
	return cell_color(state.level, pos, state.view)


static func cell_color(level: Level, pos: Vector3i, view: int) -> Color:
	var base := FLOOR_COLOR
	if pos == level.goal:
		base = GOAL_COLOR
	elif level.grid.get_cell(pos) == Grid.Cell.WALL:
		base = WALL_COLOR
	var nearness := float(Views.depth(pos, view)) / maxi(level.grid.size - 1, 1)
	var brightness := lerpf(FAR_BRIGHTNESS, 1.0, nearness)
	return Color(base.r * brightness, base.g * brightness, base.b * brightness)


func _build_scene() -> void:
	add_child(_board)
	add_child(pivot)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.position = Vector3(0, 0, 20)
	pivot.add_child(_camera)
	# Skośne światło obraca się z kamerą: w rzucie wszystkie ściany są równo jasne,
	# a w trakcie obrotu cieniowanie zdradza bryłę.
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-25, -35, 0)
	light.light_energy = 1.35  # wyrównuje stratę od skosu
	_camera.add_child(light)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("14161c")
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
	var box := VBoxContainer.new()
	box.position = Vector2(24, 20)
	layer.add_child(box)
	var help := Label.new()
	help.text = "Strzałki/WASD: ruch   1/2/3: widok XY/XZ/YZ   Z: cofnij   R: restart"
	help.modulate = Color(1, 1, 1, 0.6)
	_status.add_theme_font_size_override("font_size", 22)
	_message.add_theme_font_size_override("font_size", 26)
	_message.modulate = GOAL_COLOR
	for label: Label in [_status, help, _message]:
		box.add_child(label)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	for view in Views.COUNT:
		var preview := ProjectionPreview.new(view)
		_previews.append(preview)
		column.add_child(preview)
	layer.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 24)


func _update_hud() -> void:
	var reachable := state.level.grid.reachable(state.pos, state.view)
	for preview in _previews:
		preview.show_state(state, reachable)
	_status.text = "%d/%d %s   Widok: %s   Zmiany widoku: %d (minimum %d)   Kroki: %d" % [
		level_index + 1, LEVEL_COUNT, state.level.name, Views.NAMES[state.view],
		state.switches, _min_switches, state.steps,
	]
	if not state.is_won():
		_message.text = ""
	elif level_index + 1 < LEVEL_COUNT:
		_message.text = "Cel osiągnięty! Enter: następny poziom"
	else:
		_message.text = "To był ostatni poziom!"
