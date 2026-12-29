extends SceneTree
## Raport:             godot --headless --path . -s res://tools/generate_levels.gd
## Generuj poziom 5:   godot --headless --path . -s res://tools/generate_levels.gd -- 5
## Inny wariant:       godot --headless --path . -s res://tools/generate_levels.gd -- 5 1234
## Generowanie nadpisuje plik poziomu.

const RECIPES := {
	1: { name = "Skrót", size = 3, turns = 0, steps = 3, decoys = [0, 9], jump = true, occlusion = false, walls = false, keep = 0.0 },
	2: { name = "Bok", size = 3, turns = 1, steps = 3, decoys = [0, 2], jump = false, occlusion = false, walls = false, keep = 0.0 },
	3: { name = "Zasłona", size = 3, turns = 2, steps = 3, decoys = [0, 4], jump = false, occlusion = true, walls = false, keep = 0.0 },
	4: { name = "Zakręt", size = 4, turns = 2, steps = 5, decoys = [1, 5], jump = true, occlusion = false, walls = false, keep = 0.1 },
	5: { name = "Okrążenie", size = 4, turns = 2, steps = 6, decoys = [2, 7], jump = true, occlusion = true, walls = true, keep = 0.1 },
	6: { name = "Trzy obroty", size = 4, turns = 3, steps = 5, decoys = [3, 9], jump = true, occlusion = true, walls = true, keep = 0.1 },
	7: { name = "Rozdroże", size = 4, turns = 3, steps = 7, decoys = [4, 10], jump = true, occlusion = true, walls = true, keep = 0.15 },
	8: { name = "Labirynt", size = 5, turns = 3, steps = 8, decoys = [5, 14], jump = true, occlusion = true, walls = true, keep = 0.2 },
	9: { name = "Druga strona", size = 5, turns = 4, steps = 7, decoys = [5, 16], jump = true, occlusion = true, walls = true, keep = 0.2 },
	10: { name = "Gęstwina", size = 5, turns = 4, steps = 9, decoys = [8, 20], jump = true, occlusion = true, walls = true, keep = 0.25 },
	11: { name = "Kostka", size = 5, turns = 5, steps = 8, decoys = [8, 24], jump = true, occlusion = true, walls = true, keep = 0.2 },
	12: { name = "Finał", size = 6, turns = 5, steps = 11, decoys = [10, 30], jump = true, occlusion = true, walls = true, keep = 0.25 },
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
	print("%02d %-13s siatka %d  klocki %2d  obroty %d  kroki %2d  ślepe odnogi %2d  oddalenia %d  skok %s  zasłanianie %s  ściany %s" % [
		number, level.name, level.grid.size, level.grid.occupied().size(), solution.turns, solution.steps,
		LevelAnalyzer.decoys(level), LevelAnalyzer.detours(level, solution.path),
		"tak" if LevelAnalyzer.needs_jump(level, solution.turns) else "nie",
		"tak" if LevelAnalyzer.needs_occlusion(level, solution.turns) else "nie",
		"tak" if LevelAnalyzer.needs_walls(level, solution.turns) else "nie"])
