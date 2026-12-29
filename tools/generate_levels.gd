extends SceneTree
## Raport:             godot --headless --path . -s res://tools/generate_levels.gd
## Generuj poziom 5:   godot --headless --path . -s res://tools/generate_levels.gd -- 5
## Inny wariant:       godot --headless --path . -s res://tools/generate_levels.gd -- 5 1234
## Generowanie nadpisuje plik poziomu. Poziom 11 nie ma przepisu, bo pochodzi z prototypu.

const RECIPES := {
	1: { name = "Skrót", size = 3, switches = 0, steps = 3, decoys = [0, 9], jump = true, occlusion = false, keep = 0.0 },
	2: { name = "Drugi rzut", size = 3, switches = 1, steps = 3, decoys = [0, 1], jump = false, occlusion = false, keep = 0.0 },
	3: { name = "Zasłona", size = 3, switches = 2, steps = 3, decoys = [0, 2], jump = false, occlusion = true, keep = 0.0 },
	4: { name = "Zakręt", size = 4, switches = 2, steps = 6, decoys = [1, 3], jump = true, occlusion = false, keep = 0.1 },
	5: { name = "Okrążenie", size = 4, switches = 2, steps = 7, decoys = [2, 4], jump = true, occlusion = true, keep = 0.15 },
	6: { name = "Trzy strony", size = 4, switches = 3, steps = 7, decoys = [2, 5], jump = true, occlusion = true, keep = 0.15 },
	7: { name = "Rozdroże", size = 5, switches = 3, steps = 9, decoys = [4, 7], jump = true, occlusion = true, keep = 0.2 },
	8: { name = "Labirynt", size = 5, switches = 3, steps = 11, decoys = [6, 10], jump = true, occlusion = true, keep = 0.25 },
	9: { name = "Cztery ruchy", size = 5, switches = 4, steps = 10, decoys = [3, 6], jump = true, occlusion = true, keep = 0.25 },
	10: { name = "Gęstwina", size = 5, switches = 4, steps = 11, decoys = [5, 9], jump = true, occlusion = true, keep = 0.3 },
	12: { name = "Finał", seed = 13, size = 6, switches = 5, steps = 12, decoys = [6, 24], jump = true, occlusion = true, keep = 0.3 },
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		var index := 1
		while FileAccess.file_exists(_path(index)):
			_report(index)
			index += 1
		quit()
		return
	var number := int(args[0])
	if not RECIPES.has(number):
		push_error("Brak przepisu na poziom %s" % args[0])
		quit(1)
		return
	var random_seed := int(args[1]) if args.size() > 1 else int(RECIPES[number].get("seed", number))
	var level := LevelGenerator.generate(RECIPES[number], random_seed)
	if level == null:
		push_error("Nie znaleziono poziomu %d dla seeda %d" % [number, random_seed])
		quit(1)
		return
	var file := FileAccess.open(_path(number), FileAccess.WRITE)
	file.store_string(LevelGenerator.to_text(level))
	file.close()
	_report(number)
	quit()


func _path(number: int) -> String:
	return "res://levels/%02d.txt" % number


func _report(number: int) -> void:
	var level := LevelLoader.load_file(_path(number))
	if level.error != "":
		print("%02d BŁĄD: %s" % [number, level.error])
		return
	var solution := LevelAnalyzer.shortest(level)
	if solution.is_empty():
		print("%02d %s: NIEROZWIĄZYWALNY" % [number, level.name])
		return
	print("%02d %-13s siatka %d  klocki %2d  zmiany %d  kroki %2d  ślepe odnogi %2d  oddalenia %d  skok %s  zasłanianie %s" % [
		number, level.name, level.grid.size, level.grid.occupied().size(), solution.switches, solution.steps,
		LevelAnalyzer.decoys(level), LevelAnalyzer.detours(level, solution.path),
		"tak" if LevelAnalyzer.needs_jump(level, solution.switches) else "nie",
		"tak" if LevelAnalyzer.needs_occlusion(level, solution.switches) else "nie"])
