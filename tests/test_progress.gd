extends GutTest

const PATH := "user://test_progress.cfg"


func before_each() -> void:
	DirAccess.remove_absolute(PATH)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


func _write(text: String) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_starts_from_first_level_without_save() -> void:
	var progress := Progress.new(12, PATH)
	assert_eq([progress.current, progress.unlocked], [0, 0])


func test_remembers_completed_level() -> void:
	Progress.new(12, PATH).complete(3)
	var progress := Progress.new(12, PATH)
	assert_eq([progress.current, progress.unlocked], [4, 4])


func test_going_back_keeps_unlocked_levels() -> void:
	Progress.new(12, PATH).complete(6)
	Progress.new(12, PATH).enter(2)
	var progress := Progress.new(12, PATH)
	assert_eq([progress.current, progress.unlocked], [2, 7])


func test_completing_last_level_stays_in_range() -> void:
	Progress.new(12, PATH).complete(11)
	assert_eq(Progress.new(12, PATH).current, 11)


func test_out_of_range_or_wrong_type_is_safe() -> void:
	_write("[progress]\nunlocked=99\ncurrent=-5\n")
	var progress := Progress.new(12, PATH)
	assert_eq([progress.current, progress.unlocked], [0, 11])
	_write("[progress]\nunlocked=\"x\"\ncurrent=3\n")
	progress = Progress.new(12, PATH)
	assert_eq([progress.current, progress.unlocked], [0, 0])


func test_remembers_only_first_result() -> void:
	var progress := Progress.new(12, PATH)
	progress.record(2, "pierwszy")
	progress.record(2, "drugi")
	progress.enter(1)
	assert_eq(Progress.new(12, PATH).results, { 2: "pierwszy" })


func test_remembers_muted_sound() -> void:
	var progress := Progress.new(12, PATH)
	assert_true(progress.sound)
	progress.set_sound(false)
	assert_false(Progress.new(12, PATH).sound)
