class_name GameState
extends RefCounted
## Stan rozgrywki. Postać zawsze stoi na komórce widocznej z bieżącej ściany.

var level: Level
var pos: Vector3i
var orientation: Orientation
var steps: int
var turns: int
var _history: Array[Array] = []


func _init(p_level: Level) -> void:
	level = p_level
	restart()


func restart() -> void:
	pos = level.start
	orientation = Orientation.new()
	steps = 0
	turns = 0
	_history.clear()


func is_won() -> bool:
	return pos == level.goal


func try_move(dir: Vector2i) -> bool:
	if is_won():
		return false
	var target := level.grid.step(pos, orientation.delta(dir), orientation.face)
	if target == Grid.NONE:
		return false
	_remember()
	pos = target
	steps += 1
	return true


## Czy po obrocie w stronę `dir` postać byłaby widoczna.
func can_turn(dir: Vector2i) -> bool:
	return level.grid.is_visible_from(pos, orientation.turned(dir).face)


## Obraca sześcian tak, że na przód wchodzi ściana leżąca z boku `dir`.
func try_turn(dir: Vector2i) -> bool:
	if is_won() or not can_turn(dir):
		return false
	_remember()
	orientation = orientation.turned(dir)
	turns += 1
	return true


func can_undo() -> bool:
	return not _history.is_empty()


func undo() -> bool:
	if _history.is_empty():
		return false
	var previous: Array = _history.pop_back()
	pos = previous[0]
	orientation = previous[1]
	steps = previous[2]
	turns = previous[3]
	return true


func _remember() -> void:
	_history.append([pos, orientation, steps, turns])
