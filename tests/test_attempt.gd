extends GutTest


func _attempt() -> Attempt:
	var attempt := Attempt.new("Bok", 1)
	attempt.turns = 3
	attempt.undos = 2
	attempt.seconds = 65.9
	return attempt


func test_describes_attempt() -> void:
	assert_eq(_attempt().describe(), "obroty 3 (min. 1), podglądy 0, cofnięcia 2, restarty 0, czas 1:05")


func test_summary_sorts_levels_and_marks_unfinished_one() -> void:
	var lines := Attempt.summary({ 1: "b", 0: "a" }, 2, _attempt()).split("\n")
	assert_eq(lines[1], "1. a")
	assert_eq(lines[2], "2. b")
	assert_true(lines[3].begins_with("3. Bok: W TOKU"))


func test_summary_skips_replay_of_finished_level() -> void:
	assert_eq(Attempt.summary({ 0: "a" }, 0, _attempt()), "Facehop: wyniki\n1. a")
