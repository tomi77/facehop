class_name Attempt
extends RefCounted
## Przebieg gry na jednym poziomie, od wejścia do wygranej, razem z restartami.
## Służy do podsumowania, które tester może odesłać autorowi.

var level_name: String
var min_turns: int
var turns := 0
var peeks := 0
var undos := 0
var restarts := 0
var seconds := 0.0


func _init(p_level_name: String, p_min_turns: int) -> void:
	level_name = p_level_name
	min_turns = p_min_turns


func describe() -> String:
	var whole := int(seconds)
	return "obroty %d (min. %d), podglądy %d, cofnięcia %d, restarty %d, czas %d:%02d" % [
		turns, min_turns, peeks, undos, restarts, whole / 60, whole % 60]


## `results`: indeks poziomu -> opis wygranej. `current`: poziom w toku albo null.
static func summary(results: Dictionary, current_index: int, current: Attempt) -> String:
	var lines: Array[String] = ["Facehop: wyniki"]
	var indexes := results.keys()
	indexes.sort()
	for index: int in indexes:
		lines.append("%d. %s" % [index + 1, results[index]])
	if current != null and not results.has(current_index):
		lines.append("%d. %s: W TOKU, %s" % [current_index + 1, current.level_name, current.describe()])
	return "\n".join(lines)
