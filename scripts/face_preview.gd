class_name FacePreview
extends Control
## Miniatura sąsiedniej ściany, ułożona tak, jak pojawi się po obrocie w jej stronę.

const BOARD_PX := 132.0
const FREE_COLOR := Color(1, 1, 1, 0.35)
const BLOCKED_COLOR := Color("d9534f")

var side: Vector2i
var _key_name: String
var _state: GameState


func _init(p_side: Vector2i, key_name: String) -> void:
	side = p_side
	_key_name = key_name
	size = Vector2.ONE * BOARD_PX
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_state(state: GameState) -> void:
	_state = state
	queue_redraw()


func _draw() -> void:
	if _state == null:
		return
	var grid := _state.level.grid
	var orientation := _state.orientation.turned(side)
	var blocked := not _state.can_turn(side)
	var frame := BLOCKED_COLOR if blocked else FREE_COLOR
	var caption := _key_name + ("  zasłonięta" if blocked else "")
	# Dolny podgląd ma podpis pod spodem, żeby nie nachodził na krawędź planszy.
	var caption_y := BOARD_PX + 16.0 if side.y < 0 else -6.0
	draw_string(get_theme_default_font(), Vector2(0, caption_y), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, frame.lightened(0.3))

	var cell_px := BOARD_PX / grid.size
	for col in grid.size:
		for row in grid.size:
			var pos := grid.nearest(orientation.from_screen(Vector2i(col, row), grid.size), orientation.face)
			if pos == Grid.NONE:
				continue
			var corner := Vector2(col, grid.size - 1 - row) * cell_px
			draw_rect(Rect2(corner, Vector2.ONE * cell_px).grow(-1.5), BoardView.cell_color(_state.level, pos, orientation.face))
			var center := corner + Vector2.ONE * cell_px / 2.0
			if pos == _state.pos:
				draw_circle(center, cell_px * 0.3, BoardView.PLAYER_COLOR)
	draw_rect(Rect2(Vector2.ZERO, size), frame, false, 2.0)
