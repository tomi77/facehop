class_name GameState
extends RefCounted
## Stan rozgrywki. Postać zawsze stoi na komórce widocznej w bieżącym widoku.

var level: Level
var pos: Vector3i
var view: int
var steps: int
var switches: int
var _history: Array[Array] = []


func _init(p_level: Level) -> void:
	level = p_level
	restart()


func restart() -> void:
	pos = level.start
	view = level.view
	steps = 0
	switches = 0
	_history.clear()


func is_won() -> bool:
	return pos == level.goal


func try_move(dir: Vector2i) -> bool:
	if is_won():
		return false
	var target := level.grid.step(pos, dir, view)
	if target == Grid.NONE:
		return false
	_remember()
	pos = target
	steps += 1
	return true


func try_view(new_view: int) -> bool:
	if is_won() or new_view == view or not level.grid.is_visible_in(pos, new_view):
		return false
	_remember()
	view = new_view
	switches += 1
	return true


func undo() -> bool:
	if _history.is_empty():
		return false
	var previous: Array = _history.pop_back()
	pos = previous[0]
	view = previous[1]
	steps = previous[2]
	switches = previous[3]
	return true


func _remember() -> void:
	_history.append([pos, view, steps, switches])
