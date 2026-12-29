class_name ProjectionPreview
extends Control
## Miniatura jednego rzutu: klocki, postać i pola osiągalne bez zmiany widoku.

const BOARD_PX := 168.0
const LABEL_PX := 24.0
const ACTIVE_COLOR := Color.WHITE
const FREE_COLOR := Color(1, 1, 1, 0.25)
const BLOCKED_COLOR := Color("d9534f")

var view: int
var _state: GameState
var _reachable: Dictionary = {}


func _init(p_view: int) -> void:
	view = p_view
	custom_minimum_size = Vector2(BOARD_PX, BOARD_PX + LABEL_PX)


func show_state(state: GameState, reachable: Dictionary) -> void:
	_state = state
	_reachable = reachable
	queue_redraw()


func is_blocked() -> bool:
	return not _state.level.grid.is_visible_in(_state.pos, view)


func _draw() -> void:
	if _state == null:
		return
	var frame := FREE_COLOR
	var caption := "%d: %s" % [view + 1, Views.NAMES[view]]
	if view == _state.view:
		frame = ACTIVE_COLOR
	elif is_blocked():
		frame = BLOCKED_COLOR
		caption += "  zasłonięty"
	draw_string(get_theme_default_font(), Vector2(0, 16), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, frame.lightened(0.3))

	var grid := _state.level.grid
	var cell_px := BOARD_PX / grid.size
	for col in grid.size:
		for row in grid.size:
			var pos := grid.nearest(Views.from_screen(col, row, view, grid.size), view)
			if pos == Grid.NONE:
				continue
			var corner := Vector2(col * cell_px, LABEL_PX + (grid.size - 1 - row) * cell_px)
			draw_rect(Rect2(corner, Vector2.ONE * cell_px).grow(-1.5), BoardView.cell_color(_state.level, pos, view))
			var center := corner + Vector2.ONE * cell_px / 2.0
			if pos == _state.pos:
				draw_circle(center, cell_px * 0.3, BoardView.PLAYER_COLOR)
			elif _reachable.has(pos):
				draw_circle(center, cell_px * 0.13, BoardView.PLAYER_COLOR)
	draw_rect(Rect2(0, LABEL_PX, BOARD_PX, BOARD_PX), frame, false, 2.0)
