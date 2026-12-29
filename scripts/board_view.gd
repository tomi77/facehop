class_name BoardView
extends Node3D
## Rysuje GameState i zamienia dotyk i mysz na ruchy. Nie zawiera reguł gry.

const LEVEL_COUNT := 12
const TURN_TIME := 0.6
const MOVE_TIME := 0.26
## Część skoku od tego momentu to lądowanie: kulka się spłaszcza i wraca do kształtu.
const LANDING := 0.75
## Skok w głąb trwa dłużej o tyle na każdą pokonaną warstwę.
const DEPTH_TIME := 0.05
const HOP_HEIGHT := 0.6
## Odległość środka leżącej kulki od środka klocka.
const BALL_HEIGHT := 0.6
const BOARD_PX := 450.0
## Krótszy ruch wskaźnika to kliknięcie, dłuższy przechyla kostkę.
const DRAG_PX := 12.0
## Lekki przechył przy skoku w głąb, żeby było widać różnicę głębokości.
const SWAY_ANGLE := deg_to_rad(18.0)
const DEEP_HOP_EXTRA_TIME := 0.2
const SPRING_TIME := 0.25
const BALL_FAR_SCALE := 0.65
const BALL_NEAR_SCALE := 1.2
const BLOCKED_EDGE_PX := 6.0
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const CHEER_TIME := 0.6
## Czas, w którym klocki znikają po wygranej, a potem pojawiają się w nowym poziomie.
const WAVE_TIME := 0.7
const WAVE_TILT := deg_to_rad(40.0)
const HIDDEN_SCALE := Vector3.ONE * 0.001

var level_index := 0
var state: GameState
var blocks: Dictionary = {}
var pivot := Node3D.new()

## Testy podmieniają ścieżkę, żeby nie nadpisać zapisu gracza.
var progress_path := Progress.DEFAULT_PATH

var _progress: Progress
var _palette: Palette
var _environment := Environment.new()
var _theme := Theme.new()
var _floor_mesh := BlockMeshes.floor_block()
var _wall_mesh := BlockMeshes.wall_block()
var _goal_mesh := BlockMeshes.goal_block()
var _attempt: Attempt
var _min_turns := 0
var _board := Node3D.new()
var _camera := Camera3D.new()
var _player := MeshInstance3D.new()
## Miękki cień na klocku, na którym leży kulka. Znika w locie.
var _shadow := MeshInstance3D.new()
var _shadow_material := StandardMaterial3D.new()
var _title := Label.new()
var _status := Label.new()
var _message := Label.new()
var _undo_button := Button.new()
var _restart_button := Button.new()
var _previous_button := Button.new()
var _next_button := Button.new()
var _results_button := Button.new()
var _sound_button := Button.new()
var _sounds := Sounds.new()
var _about_button := Button.new()
var _about := AboutPanel.new()
var _tween: Tween
var _queued := Callable()
## Ciemne krawędzie planszy po stronach, w które nie można obrócić: Vector2i -> ColorRect.
var _blocked_edges := {}
var _edge_root := Control.new()
var _press_at := Vector2.INF
var _can_tap := false
var _dragging := false
## Ściana, na której leży narysowana kulka (kierunek od klocka).
var _ball_normal := Vector3.BACK


func _ready() -> void:
	_build_scene()
	_build_hud()
	add_child(_sounds)
	get_viewport().size_changed.connect(_fit_camera)
	_progress = Progress.new(LEVEL_COUNT, progress_path)
	_set_sound(_progress.sound)
	_load_level(_progress.current)


## Limit pomija czas, gdy gra leżała w tle.
func _process(delta: float) -> void:
	if _attempt != null and not state.is_won() and not _about.visible:
		_attempt.seconds += minf(delta, 0.25)


func _unhandled_input(event: InputEvent) -> void:
	if state == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_at = event.position
			_can_tap = true
		elif _press_at != Vector2.INF:
			_on_release(event.position)
	elif event is InputEventMouseMotion and _press_at != Vector2.INF:
		_on_drag(event.position)


## Puszczenie przycisku poza oknem może do gry nie dotrzeć.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_press_at = Vector2.INF
		if _dragging:
			_dragging = false
			_spring_back(false)


func _on_drag(point: Vector2) -> void:
	if not _dragging:
		if point.distance_to(_press_at) < DRAG_PX:
			return
		_can_tap = false
		if _is_busy():
			_press_at = point  # przechylanie zacznie się po animacji, bez przeskoku
			return
		_dragging = true
		_edge_root.modulate.a = 0.0
	var drag := point - _press_at
	pivot.basis = state.orientation.basis() * _tilt(_camera_shift(drag), drag_angle(drag))


func _on_release(point: Vector2) -> void:
	var drag := point - _press_at
	_press_at = Vector2.INF
	if not _dragging:
		if _can_tap:
			_on_tap(point)
		return
	_dragging = false
	var dir := turn_for_drag(drag)
	if dir == Vector2i.ZERO or state.is_won():
		_attempt.peeks += 1
		_spring_back(false)
	else:
		_turn(dir)


## Przeciągnięcie przez całą planszę to 90°, więcej się nie da.
static func drag_angle(drag: Vector2) -> float:
	return minf(drag.length() / BOARD_PX, 1.0) * PI / 2.0


## Ściana, która po puszczeniu jest najbliżej kamery; ZERO oznacza obecną.
## Przeciągnięcie w lewo odsłania prawą ścianę, w górę ekranu: dolną.
static func turn_for_drag(drag: Vector2) -> Vector2i:
	var shift := _camera_shift(drag)
	var angle := drag_angle(drag)
	if maxf(absf(shift.x), absf(shift.y)) * sin(angle) <= cos(angle):
		return Vector2i.ZERO
	if absf(shift.x) >= absf(shift.y):
		return Vector2i(int(signf(shift.x)), 0)
	return Vector2i(0, int(signf(shift.y)))


## Kierunek ruchu kamery wokół kostki (y w górę): przeciwny do ruchu wskaźnika.
static func _camera_shift(drag: Vector2) -> Vector2:
	return Vector2(-drag.x, drag.y).normalized()


static func _tilt(shift: Vector2, angle: float) -> Basis:
	return Basis(Vector3(-shift.y, shift.x, 0), angle)


func _on_tap(point: Vector2) -> void:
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
	if state.is_won():
		_celebrate()
	elif action.is_valid():
		action.call()


func _undo() -> void:
	if not _postponed(_undo) and state.undo():
		_attempt.undos += 1
		_animate()


func _restart() -> void:
	if not _postponed(_restart):
		state.restart()
		_attempt.restarts += 1
		_animate()


func _toggle_sound() -> void:
	_set_sound(not _sounds.enabled)
	_progress.set_sound(_sounds.enabled)


func _set_sound(on: bool) -> void:
	_sounds.enabled = on
	_sound_button.icon = preload("res://icons/sound_on.svg") if on else preload("res://icons/sound_off.svg")


func _results_text() -> String:
	_attempt.turns = state.turns
	return Attempt.summary(_progress.results, level_index, _attempt)


## Na telefonie otwiera systemowe udostępnianie, a gdy go nie ma, okienko z tekstem do skopiowania.
func _share_results() -> void:
	var text := _results_text()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""(() => {
			const text = %s;
			const show = () => window.prompt("Skopiuj wyniki:", text);
			if (!navigator.share) return show();
			navigator.share({ text }).catch(error => { if (error.name !== "AbortError") show(); });
		})()""" % JSON.stringify(text), true)
	else:
		DisplayServer.clipboard_set(text)
		_results_button.text = "Skopiowano"


## Przejście do sąsiedniego poziomu, o ile jest odblokowany.
func _browse(offset: int) -> void:
	var index := level_index + offset
	if not _postponed(_browse.bind(offset)) and index >= 0 and index <= _progress.unlocked:
		_load_level(index, true)


func _move(dir: Vector2i) -> void:
	if not _postponed(_move.bind(dir)) and state.try_move(dir):
		_animate()


func _turn(dir: Vector2i) -> void:
	if _postponed(_turn.bind(dir)) or state.is_won():
		return
	if state.try_turn(dir):
		_animate()
	else:
		_spring_back(true)


## Kostka wraca na miejsce. `blocked`: obrót był niedozwolony, więc kulka miga.
func _spring_back(blocked: bool) -> void:
	_start_tween()
	if not pivot.basis.is_equal_approx(state.orientation.basis()):
		_tween.tween_property(pivot, "quaternion", _target_rotation(), SPRING_TIME).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_edge_root, "modulate:a", 1.0, 0.05)
	if blocked:
		_sounds.play(&"blocked")
		var normal_scale := _ball_scale()
		for i in 2:
			_tween.tween_property(_player, "scale", normal_scale * 0.3, 0.07)
			_tween.tween_property(_player, "scale", normal_scale, 0.07)


## Kulka podskakuje, a klocki znikają falą, kończąc na celu. Potem wchodzi następny poziom.
func _celebrate() -> void:
	_attempt.turns = state.turns
	_progress.record(level_index, "%s: %s" % [_attempt.level_name, _attempt.describe()])
	_progress.complete(level_index)
	_sounds.play(&"win")
	_update_hud()
	var ball := _ball_scale()
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	for i in 2:
		_tween.tween_property(_player, "scale", ball * 1.6, CHEER_TIME / 4.0)
		_tween.tween_property(_player, "scale", ball, CHEER_TIME / 4.0)
	if level_index + 1 == LEVEL_COUNT:
		return
	_tween.tween_interval(0.3)
	var tilted := state.orientation.basis() * _tilt(Vector2.ONE.normalized(), WAVE_TILT)
	_tween.tween_property(pivot, "quaternion", tilted.get_rotation_quaternion(), WAVE_TIME)
	_wave(ball, HIDDEN_SCALE)
	_tween.finished.connect(func() -> void: _load_level(level_index + 1, true))


## Dokłada do _tween falę zmiany wielkości klocków: znikanie idzie ku kulce, pojawianie od niej.
func _wave(ball: Vector3, to: Vector3) -> void:
	var hiding := to == HIDDEN_SCALE
	var farthest := state.level.grid.size * sqrt(3.0)
	for pos: Vector3i in blocks:
		var part := Vector3(pos).distance_to(Vector3(state.pos)) / farthest
		var delay := (1.0 - part if hiding else part) * WAVE_TIME * 0.6
		_tween.parallel().tween_property(blocks[pos], "scale", to, WAVE_TIME * 0.4).set_delay(delay)
	var ball_to := HIDDEN_SCALE if hiding else ball
	for part: Node3D in [_player, _shadow]:
		_tween.parallel().tween_property(part, "scale", ball_to, WAVE_TIME * 0.4).set_delay(WAVE_TIME * 0.6)


func _load_level(index: int, animated := false) -> void:
	level_index = index
	_queued = Callable()
	var level := LevelLoader.load_file("res://levels/%02d.txt" % (index + 1))
	if level.error != "":
		state = null
		_attempt = null
		_message.text = "Błąd poziomu %d: %s" % [index + 1, level.error]
		push_error(_message.text)
		return
	state = GameState.new(level)
	_min_turns = Solver.min_turns(level)
	_attempt = Attempt.new(level.name, _min_turns)
	_progress.enter(index)
	_apply_palette(Palette.for_level(index))
	_build_blocks(level)
	_fit_camera()
	pivot.position = Vector3.ONE * (level.grid.size - 1) / 2.0
	pivot.basis = state.orientation.basis()
	_player.position = _player_position()
	_player.scale = _ball_scale()
	_ball_normal = _front()
	_place_shadow(_player.position, state.orientation.basis())
	_shadow.scale = _player.scale
	for pos: Vector3i in blocks:
		_material(pos).albedo_color = _color(pos)
	_update_hud()
	if animated:
		for block: MeshInstance3D in blocks.values():
			block.scale = HIDDEN_SCALE
		_player.scale = HIDDEN_SCALE
		_shadow.scale = HIDDEN_SCALE
		_start_tween()
		_tween.set_trans(Tween.TRANS_SINE).tween_interval(0.05)
		_wave(_ball_scale(), Vector3.ONE)


## Plansza ma zawsze BOARD_PX pikseli, żeby krawędzie i kliknięcia do niej pasowały.
func _fit_camera() -> void:
	if state != null:
		_camera.size = state.level.grid.size * get_viewport().get_visible_rect().size.y / BOARD_PX


func _build_blocks(level: Level) -> void:
	for block: MeshInstance3D in blocks.values():
		block.queue_free()
	blocks.clear()
	for pos: Vector3i in level.grid.occupied():
		var block := MeshInstance3D.new()
		var material := StandardMaterial3D.new()
		material.roughness = 1.0
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		material.vertex_color_use_as_albedo = true
		block.mesh = _mesh_for(level, pos)
		block.material_override = material
		block.position = pos
		_board.add_child(block)
		blocks[pos] = block


func _animate() -> void:
	var from := _player.position
	var to := _player_position()
	var old_normal := _ball_normal
	var normal := _front()
	_ball_normal = normal
	var layers := absf((to - from).dot(normal))
	var turning := not pivot.basis.is_equal_approx(state.orientation.basis())
	var deep := not turning and layers > 0.5
	var duration := MOVE_TIME + DEPTH_TIME * layers + (DEEP_HOP_EXTRA_TIME if deep else 0.0)
	# Łuk wybrzusza się ku kamerze. Połowa różnicy głębokości podnosi go nad krawędź
	# wyższego klocka. Przy obrocie kulka omija krawędź, więc leci na zewnątrz obu ścian.
	var arc := normal * (HOP_HEIGHT + layers / 2.0)
	if turning:
		# Po przeciągnięciu zostaje tylko reszta kąta.
		var left := pivot.quaternion.angle_to(_target_rotation()) / (PI / 2.0)
		duration = TURN_TIME * clampf(left, 0.4, 1.0)
		if not old_normal.is_equal_approx(-normal):
			arc = (old_normal + normal) * HOP_HEIGHT
	_start_tween()
	_tween.set_parallel().set_trans(Tween.TRANS_SINE)
	var land := _place_shadow.bind(to, state.orientation.basis())
	_tween.tween_callback(land).set_delay(duration * LANDING / 2.0)
	var hop := _tween.tween_method(_hop.bind(from, to, arc, _player.scale, _ball_scale()), 0.0, 1.0, duration)
	if not turning:
		hop.set_trans(Tween.TRANS_LINEAR)
	_tween.tween_callback(_sounds.land.bind(_nearness(state.pos))).set_delay(duration * LANDING)
	if turning:
		_sounds.play(&"turn")
		_tween.tween_property(pivot, "quaternion", _target_rotation(), duration)
		for pos: Vector3i in blocks:
			_tween.tween_property(_material(pos), "albedo_color", _color(pos), duration)
	elif deep:
		_tween.tween_method(_sway.bind(state.orientation.basis()), 0.0, 1.0, duration).set_trans(Tween.TRANS_LINEAR)
	if turning or deep:
		# Przechylona bryła nachodzi na krawędzie, więc wracają dopiero pod koniec.
		_edge_root.modulate.a = 0.0
		_tween.tween_property(_edge_root, "modulate:a", 1.0, duration * 0.3).set_delay(duration * 0.7)
	_update_hud()


## Kulka rośnie w locie, bo w płaskim rzucie samego zbliżenia do kamery nie widać.
func _hop(t: float, from: Vector3, to: Vector3, arc: Vector3, from_scale: Vector3, to_scale: Vector3) -> void:
	var flight := minf(t / LANDING, 1.0)
	var height := 4.0 * flight * (1.0 - flight)
	var squash := sin(PI * maxf(t - LANDING, 0.0) / (1.0 - LANDING))
	var size := from_scale.lerp(to_scale, flight) * (1.0 + 0.4 * height)
	_player.position = from.lerp(to, flight) + arc * height - _ball_normal * 0.06 * squash
	_player.scale = size * (Vector3.ONE * (1.0 + 0.2 * squash) - _ball_normal.abs() * 0.5 * squash)
	_shadow.scale = size
	_shadow_material.albedo_color.a = 1.0 - height


## `ball` to środek leżącej kulki, a `facing` układ ściany, na której leży.
func _place_shadow(ball: Vector3, facing: Basis) -> void:
	var on_surface := ball - facing.z * (BALL_HEIGHT - BlockMeshes.HALF - 0.004)
	# Światło pada z prawej z góry, więc cień ucieka w lewo i w dół.
	_shadow.transform = Transform3D(facing, on_surface - (facing.x + facing.y) * 0.035).scaled_local(_shadow.scale)


func _sway(t: float, base: Basis) -> void:
	pivot.basis = base * _tilt(Vector2.ONE.normalized(), SWAY_ANGLE * sin(PI * t))


func _target_rotation() -> Quaternion:
	return state.orientation.basis().get_rotation_quaternion()


func _front() -> Vector3:
	return Vector3(Faces.DIRS[state.orientation.face])


## Im bliżej kamery, tym większa kulka.
func _ball_scale() -> Vector3:
	return Vector3.ONE * lerpf(BALL_FAR_SCALE, BALL_NEAR_SCALE, _nearness(state.pos))


## Postać leży na ścianie klocka zwróconej do kamery.
func _player_position() -> Vector3:
	return Vector3(state.pos) + _front() * BALL_HEIGHT


func _material(pos: Vector3i) -> StandardMaterial3D:
	return blocks[pos].material_override


func _mesh_for(level: Level, pos: Vector3i) -> ArrayMesh:
	if pos == level.goal:
		return _goal_mesh
	return _wall_mesh if level.grid.get_cell(pos) == Grid.Cell.WALL else _floor_mesh


func _color(pos: Vector3i) -> Color:
	var base := _palette.floor_color
	if pos == state.level.goal:
		base = Palette.GOAL
	elif state.level.grid.get_cell(pos) == Grid.Cell.WALL:
		base = _palette.wall
	return _palette.fogged(base, _nearness(pos))


func _apply_palette(palette: Palette) -> void:
	_palette = palette
	_environment.background_color = palette.background
	_shadow_material.albedo_color = palette.ink
	_theme.set_color("font_color", "Label", palette.ink)
	for state_name: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		_theme.set_color(state_name, "Button", palette.ink)
		_theme.set_color(state_name.replace("font_color", "icon_normal_color").replace("font_", "icon_"), "Button", palette.ink)
	for state_name: String in ["font_disabled_color", "icon_disabled_color"]:
		_theme.set_color(state_name, "Button", Color(palette.ink, 0.3))
	var strengths := { normal = 0.12, hover = 0.18, pressed = 0.28, disabled = 0.05 }
	for style_name: String in strengths:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(palette.ink, strengths[style_name])
		style.set_corner_radius_all(18)
		style.set_content_margin_all(12)
		_theme.set_stylebox(style_name, "Button", style)
	var panel := StyleBoxFlat.new()
	panel.bg_color = palette.background
	panel.set_corner_radius_all(24)
	panel.set_content_margin_all(28)
	_theme.set_stylebox("panel", "PanelContainer", panel)
	for edge: ColorRect in _blocked_edges.values():
		edge.color = palette.ink


## 0 = najdalsza warstwa, 1 = najbliższa kamerze.
func _nearness(pos: Vector3i) -> float:
	var size := state.level.grid.size
	return float(Faces.depth(pos, state.orientation.face, size)) / maxi(size - 1, 1)


func _build_scene() -> void:
	add_child(_board)
	add_child(pivot)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.position = Vector3(0, 0, 20)
	_camera.far = 40.0  # krótki zakres = dokładna głębia dla znaków na klockach
	pivot.add_child(_camera)
	# Skośne światło obraca się z kamerą: w rzucie wszystkie ściany są równo jasne,
	# a w trakcie obrotu cieniowanie zdradza bryłę.
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-25, 35, 0)
	_camera.add_child(light)

	_environment.background_mode = Environment.BG_COLOR
	# Przednia ściana dostaje razem ok. 1,0 jasności, więc kolory w rzucie są takie jak w palecie.
	light.light_energy = 0.62
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color.WHITE
	_environment.ambient_light_energy = 0.54
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)

	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	var material := StandardMaterial3D.new()
	material.albedo_color = Palette.BALL
	material.roughness = 0.3  # gładka, z odblaskiem, w odróżnieniu od matowych klocków
	material.metallic_specular = 0.6
	_player.mesh = sphere
	_player.material_override = material
	_board.add_child(_player)

	var fade := Gradient.new()
	fade.offsets = [0.45, 1.0]
	fade.colors = [Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)]
	var blob := GradientTexture2D.new()
	blob.gradient = fade
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(1.0, 0.5)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.76
	_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_material.albedo_texture = blob
	_shadow.mesh = quad
	_shadow.material_override = _shadow_material
	_board.add_child(_shadow)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var layer := Control.new()
	layer.theme = _theme
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_edge_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_edge_root)
	_edge_root.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	for side in SIDES:
		_add_blocked_edge(side)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(24, 16)
	layer.add_child(box)
	_title.add_theme_font_size_override("font_size", 26)
	_status.add_theme_font_size_override("font_size", 20)
	_message.add_theme_font_size_override("font_size", 24)
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 12)
	_setup_button(header, _previous_button, "", preload("res://icons/previous.svg"), _browse.bind(-1), Vector2(64, 64))
	_setup_button(header, _next_button, "", preload("res://icons/next.svg"), _browse.bind(1), Vector2(64, 64))
	header.add_child(_title)
	box.add_child(header)
	for label: Label in [_status, _message]:
		box.add_child(label)

	var corner := HBoxContainer.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.add_theme_constant_override("separation", 8)
	_setup_button(corner, _about_button, "", preload("res://icons/about.svg"), _about.open, Vector2(64, 64))
	_setup_button(corner, _sound_button, "", preload("res://icons/sound_on.svg"), _toggle_sound, Vector2(64, 64))
	_setup_button(corner, _results_button, "Wyniki", preload("res://icons/share.svg"), _share_results, Vector2(130, 64))
	layer.add_child(corner)
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)

	var help := Label.new()
	help.text = "Ruch: dotknij sąsiedniego pola\nObrót: przeciągnij kostkę\nPodgląd: przeciągnij trochę i puść"
	help.modulate.a = 0.7
	help.add_theme_font_size_override("font_size", 19)
	layer.add_child(help)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)

	var buttons := HBoxContainer.new()
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.add_theme_constant_override("separation", 16)
	buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_setup_button(buttons, _undo_button, "Cofnij", preload("res://icons/undo.svg"), _undo)
	_setup_button(buttons, _restart_button, "Restart", preload("res://icons/restart.svg"), _restart)
	layer.add_child(buttons)
	buttons.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)

	layer.add_child(_about)
	_about.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _setup_button(parent: Control, button: Button, text: String, icon: Texture2D, action: Callable, min_size := Vector2(130, 76)) -> void:
	button.text = text
	button.icon = icon
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if text == "" else HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", 24)
	button.pressed.connect(action)
	parent.add_child(button)


func _add_blocked_edge(side: Vector2i) -> void:
	var edge := ColorRect.new()
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.size = Vector2(BLOCKED_EDGE_PX, BOARD_PX) if side.x != 0 else Vector2(BOARD_PX, BLOCKED_EDGE_PX)
	edge.position = Vector2(side.x, -side.y) * (BOARD_PX / 2.0 + BLOCKED_EDGE_PX) - edge.size / 2.0
	_edge_root.add_child(edge)
	_blocked_edges[side] = edge


func _update_hud() -> void:
	for side: Vector2i in _blocked_edges:
		_blocked_edges[side].visible = not state.is_won() and not state.can_turn(side)
	_results_button.text = "Wyniki"
	_title.text = "%d/%d  %s" % [level_index + 1, LEVEL_COUNT, state.level.name]
	_status.text = "Obroty: %d (minimum %d)   Kroki: %d" % [state.turns, _min_turns, state.steps]
	var last := level_index + 1 == LEVEL_COUNT
	var leaving := state.is_won() and not last
	_previous_button.disabled = level_index == 0 or leaving
	_next_button.disabled = level_index >= _progress.unlocked or leaving
	_undo_button.disabled = state.is_won() or not state.can_undo()
	# Po ostatnim poziomie nic się samo nie wczytuje, więc można go powtórzyć.
	_restart_button.disabled = not state.can_undo() or leaving
	if not state.is_won():
		_message.text = ""
	elif not last:
		_message.text = "Idealnie!" if state.turns == _min_turns else "Udało się!"
	else:
		_message.text = "To był ostatni poziom!"
