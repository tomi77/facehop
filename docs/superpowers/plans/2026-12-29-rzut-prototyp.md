# Rzut: plan implementacji prototypu

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Grywalny prototyp gry logicznej: siatka 3D widziana jako płaski rzut, gracz porusza postacią i przełącza widok XY/XZ/YZ, żeby dojść z A do B.

**Architecture:** Reguły (`Grid`, `GameState`, `Solver`, `LevelLoader`) to czyste klasy `RefCounted` bez zależności od sceny. `BoardView` czyta ich stan, rysuje klocki w scenie 3D z kamerą ortogonalną i przekazuje wejście. Kamera obraca się przy zmianie widoku, więc na chwilę widać prawdziwą bryłę.

**Tech Stack:** Godot 4.8, GDScript, renderer `gl_compatibility`, GUT 9.6.0 (kopia z `church-manager/addons/gut`).

---

## Ustalenia projektowe

Osobnej specyfikacji nie ma, ta sekcja ją zastępuje.

- **Liczy się to, co widać.** W każdej kolumnie rzutu decyduje komórka najbliższa kamerze. Pole: postać na nie wchodzi i przejmuje jego głębokość. Ściana lub pusta kolumna: ruch zablokowany.
- Widoku nie można zmienić, jeśli w nowym widoku coś zasłaniałoby postać. Kamera wtedy stoi, a postać miga.
- Niezmiennik: postać zawsze stoi na komórce widocznej w bieżącym widoku. Wynika z niego odwracalność każdego ruchu, więc gracz nie może się zablokować.
- Są trzy widoki, każdy tylko z jednej strony (kamera po dodatniej stronie osi głębokości). Nie ma grawitacji.
- Wygrana: postać stoi na komórce B, a nie tylko przed nią w rzucie.
- Wynik to liczba zmian widoku wobec minimum z solvera. Kroki są informacyjne. Cofnięcie cofa też liczniki.
- Jasność klocka oznacza głębokość w bieżącym widoku: bliżej = jaśniej.
- Poza zakresem: menu, dźwięk, generator poziomów w grze, widoki od tyłu, eksport (pliki `.txt` wymagałyby wtedy filtra w presecie).

### Osie widoków

| Widok | w prawo | w górę | do kamery |
|---|---|---|---|
| XY | +X | +Y | +Z |
| XZ | +X | −Z | +Y |
| YZ | −Z | +Y | +X |

W każdym wierszu `prawo × góra = do kamery`, więc trójka jest poprawną bazą obrotu kamery.

### Format poziomu

Nagłówek `name`, `size`, `view`, potem `size` warstw poprzedzonych `---`, od `z=0`. W warstwie pierwszy wiersz to najwyższe `y`, a kolumny to rosnące `x`. Znaki: `.` pusto, `o` pole, `#` ściana, `A` start, `B` cel.

## Struktura plików

| Plik | Odpowiada za |
|---|---|
| `scripts/core/views.gd` | osie trzech widoków |
| `scripts/core/grid.gd` | komórki, rzut, krok |
| `scripts/core/level.gd` | dane poziomu |
| `scripts/core/level_loader.gd` | parsowanie i walidacja |
| `scripts/core/game_state.gd` | przebieg gry, liczniki, cofanie |
| `scripts/core/solver.gd` | minimalna liczba zmian widoku |
| `scripts/board_view.gd`, `scenes/main.tscn` | rysowanie, animacje, HUD, wejście |
| `levels/01.txt` … `05.txt` | poziomy |
| `tests/test_*.gd` | testy GUT |

Wszystkie polecenia uruchamiaj w `/Users/tomaszrup/Projects/github.com/tomi77/rzut`. Komunikaty commitów kończ linią `Co-Authored-By` wymaganą w sesji.

**Testy (dalej: „uruchom testy”):**

```bash
godot --headless --path . --import && godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
```

`--import` jest potrzebny po dodaniu każdego nowego `class_name`. Sprawdzaj podsumowanie GUT, a nie sam kod wyjścia: skrypt testowy z błędem parsowania może zostać pominięty.

## Chunk 1: Reguły gry

### Task 1: Szkielet projektu

**Files:** Create: `project.godot`, `.gitignore`, `addons/gut/`

- [ ] **Step 1: Repozytorium i GUT**

```bash
git init
mkdir -p addons scripts/core scenes levels tests
cp -R ../church-manager/addons/gut addons/gut
```

- [ ] **Step 2: Konfiguracja**

`project.godot`:

```ini
config_version=5

[application]

config/name="Rzut"
config/features=PackedStringArray("4.8", "GL Compatibility")
run/main_scene="res://scenes/main.tscn"

[display]

window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"

[editor_plugins]

enabled=PackedStringArray("res://addons/gut/plugin.cfg")

[rendering]

renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
anti_aliasing/quality/msaa_3d=2
```

`.gitignore`:

```text
.godot/
.superpowers/
addons/gut/**/*.uid
```

- [ ] **Step 3: Commit**

```bash
git add . && git commit -m "chore: scaffold Godot project with GUT"
```

### Task 2: Siatka i rzut

**Files:** Create: `scripts/core/views.gd`, `scripts/core/grid.gd`; Test: `tests/test_grid.gd`

- [ ] **Step 1: Test**

`tests/test_grid.gd`:

```gdscript
extends GutTest

var grid: Grid


func before_each() -> void:
	grid = Grid.new(3)


func test_view_axes_form_right_handed_bases() -> void:
	for view in Views.COUNT:
		var right := Vector3(Views.RIGHT[view])
		var up := Vector3(Views.UP[view])
		assert_eq(right.cross(up), Vector3(Views.TOWARD[view]), Views.NAMES[view])


func test_nearest_picks_cell_closest_to_camera_in_each_view() -> void:
	grid.set_cell(Vector3i.ZERO, Grid.Cell.FLOOR)
	for view in Views.COUNT:
		var front: Vector3i = Views.TOWARD[view] * 2
		grid.set_cell(front, Grid.Cell.FLOOR)
		assert_eq(grid.nearest(Vector3i.ZERO, view), front)
		assert_false(grid.is_visible_in(Vector3i.ZERO, view))
		assert_true(grid.is_visible_in(front, view))
		grid.set_cell(front, Grid.Cell.EMPTY)


func test_nearest_of_empty_column_is_none() -> void:
	assert_eq(grid.nearest(Vector3i.ZERO, Views.XY), Grid.NONE)


func test_step_takes_over_depth_of_visible_floor() -> void:
	grid.set_cell(Vector3i(0, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 2), Grid.Cell.FLOOR)
	assert_eq(grid.step(Vector3i(0, 0, 0), Vector2i.RIGHT, Views.XY), Vector3i(1, 0, 2))


func test_step_is_blocked_by_wall_empty_column_and_edge() -> void:
	grid.set_cell(Vector3i(0, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 2), Grid.Cell.WALL)
	assert_eq(grid.step(Vector3i.ZERO, Vector2i(1, 0), Views.XY), Grid.NONE, "ściana")
	assert_eq(grid.step(Vector3i.ZERO, Vector2i(0, 1), Views.XY), Grid.NONE, "pusto")
	assert_eq(grid.step(Vector3i.ZERO, Vector2i(-1, 0), Views.XY), Grid.NONE, "krawędź")


func test_wall_behind_floor_does_not_block() -> void:
	grid.set_cell(Vector3i(0, 0, 0), Grid.Cell.FLOOR)
	grid.set_cell(Vector3i(1, 0, 0), Grid.Cell.WALL)
	grid.set_cell(Vector3i(1, 0, 1), Grid.Cell.FLOOR)
	assert_eq(grid.step(Vector3i.ZERO, Vector2i(1, 0), Views.XY), Vector3i(1, 0, 1))
```

- [ ] **Step 2:** Uruchom testy. Oczekiwane: błąd, nieznane `Grid` i `Views`.

- [ ] **Step 3: Implementacja**

`scripts/core/views.gd`:

```gdscript
class_name Views
extends RefCounted
## Osie ekranu dla trzech rzutów. RIGHT x UP = TOWARD (kierunek do kamery).

enum { XY, XZ, YZ }

const COUNT := 3
const NAMES: Array[String] = ["XY", "XZ", "YZ"]
const RIGHT: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 0, -1)]
const UP: Array[Vector3i] = [Vector3i(0, 1, 0), Vector3i(0, 0, -1), Vector3i(0, 1, 0)]
const TOWARD: Array[Vector3i] = [Vector3i(0, 0, 1), Vector3i(0, 1, 0), Vector3i(1, 0, 0)]


## Współrzędna głębokości: większa = bliżej kamery.
static func depth(pos: Vector3i, view: int) -> int:
	var t := TOWARD[view]
	return pos.x * t.x + pos.y * t.y + pos.z * t.z


static func basis(view: int) -> Basis:
	return Basis(Vector3(RIGHT[view]), Vector3(UP[view]), Vector3(TOWARD[view]))
```

`scripts/core/grid.gd`:

```gdscript
class_name Grid
extends RefCounted
## Sześcienna siatka komórek i jej rzut na płaszczyznę widoku.

enum Cell { EMPTY, FLOOR, WALL }

const NONE := Vector3i(-1, -1, -1)

var size: int
var _cells: Dictionary = {}


func _init(p_size: int) -> void:
	size = p_size


func set_cell(pos: Vector3i, cell: Cell) -> void:
	if cell == Cell.EMPTY:
		_cells.erase(pos)
	else:
		_cells[pos] = cell


func get_cell(pos: Vector3i) -> Cell:
	return _cells.get(pos, Cell.EMPTY)


func occupied() -> Array:
	return _cells.keys()


func in_bounds(pos: Vector3i) -> bool:
	return pos == pos.clampi(0, size - 1)


## Najbliższa kamerze niepusta komórka w kolumnie zawierającej `pos` albo NONE.
func nearest(pos: Vector3i, view: int) -> Vector3i:
	var toward := Views.TOWARD[view]
	var base := pos - toward * Views.depth(pos, view)
	for d in range(size - 1, -1, -1):
		var candidate := base + toward * d
		if get_cell(candidate) != Cell.EMPTY:
			return candidate
	return NONE


func is_visible_in(pos: Vector3i, view: int) -> bool:
	return nearest(pos, view) == pos


## Wynik kroku w kierunku ekranu (`dir.y` = 1 to góra) albo NONE, gdy zablokowany.
func step(pos: Vector3i, dir: Vector2i, view: int) -> Vector3i:
	var target := pos + Views.RIGHT[view] * dir.x + Views.UP[view] * dir.y
	if not in_bounds(target):
		return NONE
	var landing := nearest(target, view)
	if landing == NONE or get_cell(landing) != Cell.FLOOR:
		return NONE
	return landing
```

- [ ] **Step 4:** Uruchom testy. Oczekiwane: 6 zaliczonych.
- [ ] **Step 5: Commit** `git add . && git commit -m "feat: add grid and view projection"`

### Task 3: Wczytywanie poziomów

**Files:** Create: `scripts/core/level.gd`, `scripts/core/level_loader.gd`; Test: `tests/test_level_loader.gd`

- [ ] **Step 1: Test**

`tests/test_level_loader.gd`:

```gdscript
extends GutTest

const VALID := "name: Próba\nsize: 2\nview: XY\n---\n#.\nA.\n---\n..\n.B\n"


func test_parses_header_and_cells() -> void:
	var level := LevelLoader.parse(VALID)
	assert_eq(level.error, "")
	assert_eq(level.name, "Próba")
	assert_eq(level.grid.size, 2)
	assert_eq(level.view, Views.XY)
	assert_eq(level.start, Vector3i(0, 0, 0))
	assert_eq(level.goal, Vector3i(1, 0, 1))
	assert_eq(level.grid.get_cell(Vector3i(0, 1, 0)), Grid.Cell.WALL)
	assert_eq(level.grid.get_cell(level.start), Grid.Cell.FLOOR)
	assert_eq(level.grid.get_cell(level.goal), Grid.Cell.FLOOR)


func test_rejects_invalid_levels() -> void:
	var cases := {
		"brak startu": VALID.replace("A", "o"),
		"dwa cele": VALID.replace("#", "B"),
		"nieznany znak": VALID.replace("#", "?"),
		"zły rozmiar": VALID.replace("size: 2", "size: 3"),
		"zły wiersz": VALID.replace("#.", "#.."),
		"zły widok": VALID.replace("XY", "AB"),
		"start zasłonięty": VALID.replace(".B", "#B"),
	}
	for label: String in cases:
		assert_ne(LevelLoader.parse(cases[label]).error, "", label)


func test_missing_file_reports_error() -> void:
	assert_ne(LevelLoader.load_file("res://levels/nie_ma.txt").error, "")
```

- [ ] **Step 2:** Uruchom testy. Oczekiwane: błąd, nieznane `LevelLoader`.

- [ ] **Step 3: Implementacja**

`scripts/core/level.gd`:

```gdscript
class_name Level
extends RefCounted
## Dane poziomu. Niepuste `error` oznacza, że reszta pól jest nieważna.

var error := ""
var name := ""
var grid: Grid
var start := Grid.NONE
var goal := Grid.NONE
var view := Views.XY
```

`scripts/core/level_loader.gd`:

```gdscript
class_name LevelLoader
extends RefCounted
## Format poziomu opisuje docs/superpowers/plans/2026-12-29-rzut-prototyp.md.


static func load_file(path: String) -> Level:
	if not FileAccess.file_exists(path):
		return _fail("brak pliku %s" % path)
	return parse(FileAccess.get_file_as_string(path))


static func parse(text: String) -> Level:
	var level := Level.new()
	var header := {}
	var layers: Array[PackedStringArray] = []
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty():
			continue
		if line == "---":
			layers.append(PackedStringArray())
		elif layers.is_empty():
			header[line.get_slice(":", 0)] = line.get_slice(":", 1).strip_edges()
		else:
			layers[-1].append(line)

	var size := int(header.get("size", "0"))
	level.name = header.get("name", "")
	level.view = Views.NAMES.find(header.get("view", ""))
	if level.view == -1:
		return _fail("nieznany widok")
	if size < 1 or layers.size() != size:
		return _fail("liczba warstw różna od size")

	level.grid = Grid.new(size)
	for z in size:
		if layers[z].size() != size:
			return _fail("warstwa %d: zła liczba wierszy" % z)
		for row in size:
			var line := layers[z][row]
			if line.length() != size:
				return _fail("warstwa %d, wiersz %d: zła długość" % [z, row])
			for x in size:
				var problem := _put(level, Vector3i(x, size - 1 - row, z), line[x])
				if problem != "":
					return _fail(problem)

	if level.start == Grid.NONE or level.goal == Grid.NONE:
		return _fail("brak A lub B")
	if not level.grid.is_visible_in(level.start, level.view):
		return _fail("start zasłonięty w widoku początkowym")
	return level


static func _put(level: Level, pos: Vector3i, symbol: String) -> String:
	match symbol:
		".":
			return ""
		"#":
			level.grid.set_cell(pos, Grid.Cell.WALL)
			return ""
		"o":
			pass
		"A":
			if level.start != Grid.NONE:
				return "więcej niż jedno A"
			level.start = pos
		"B":
			if level.goal != Grid.NONE:
				return "więcej niż jedno B"
			level.goal = pos
		_:
			return "nieznany znak %s" % symbol
	level.grid.set_cell(pos, Grid.Cell.FLOOR)
	return ""


static func _fail(message: String) -> Level:
	var level := Level.new()
	level.error = message
	return level
```

- [ ] **Step 4:** Uruchom testy. Oczekiwane: 9 zaliczonych.
- [ ] **Step 5: Commit** `git add . && git commit -m "feat: add level loader"`

### Task 4: Przebieg gry

**Files:** Create: `scripts/core/game_state.gd`; Test: `tests/test_game_state.gd`

- [ ] **Step 1: Test**

`tests/test_game_state.gd`:

```gdscript
extends GutTest

# A=(0,0,0), pole (1,0,1), B=(1,1,1). W XZ kolumnę pola (1,0,1) zasłania B.
const TEXT := "name: T\nsize: 2\nview: XY\n---\n..\nA.\n---\n.B\n.o\n"

var state: GameState


func before_each() -> void:
	state = GameState.new(LevelLoader.parse(TEXT))


func test_move_changes_depth_and_counts_step() -> void:
	assert_true(state.try_move(Vector2i(1, 0)))
	assert_eq(state.pos, Vector3i(1, 0, 1))
	assert_eq(state.steps, 1)


func test_blocked_move_changes_nothing() -> void:
	assert_false(state.try_move(Vector2i(0, 1)))
	assert_eq(state.pos, Vector3i.ZERO)
	assert_eq(state.steps, 0)


func test_every_move_is_reversible() -> void:
	state.try_move(Vector2i(1, 0))
	assert_true(state.try_move(Vector2i(-1, 0)))
	assert_eq(state.pos, Vector3i.ZERO)


func test_view_switch_requires_visible_player() -> void:
	assert_true(state.try_view(Views.XZ))
	assert_true(state.try_view(Views.XY))
	assert_eq(state.switches, 2)
	state.try_move(Vector2i(1, 0))
	assert_false(state.try_view(Views.XZ), "B zasłania postać")
	assert_eq(state.view, Views.XY)
	assert_eq(state.switches, 2)


func test_switch_to_current_view_is_ignored() -> void:
	assert_false(state.try_view(Views.XY))
	assert_eq(state.switches, 0)


func test_undo_restores_position_view_and_counters() -> void:
	assert_false(state.undo(), "pusta historia")
	state.try_view(Views.XZ)
	state.try_view(Views.XY)
	state.try_move(Vector2i(1, 0))
	assert_true(state.undo())
	assert_eq([state.pos, state.view, state.steps, state.switches], [Vector3i.ZERO, Views.XY, 0, 2])
	assert_true(state.undo())
	assert_eq([state.view, state.switches], [Views.XZ, 1])


func test_win_and_restart() -> void:
	state.try_move(Vector2i(1, 0))
	assert_false(state.is_won())
	state.try_move(Vector2i(0, 1))
	assert_true(state.is_won())
	assert_false(state.try_move(Vector2i(0, -1)), "po wygranej ruch zablokowany")
	state.restart()
	assert_eq([state.pos, state.steps, state.is_won()], [Vector3i.ZERO, 0, false])
	assert_false(state.undo(), "restart czyści historię")
```

- [ ] **Step 2:** Uruchom testy. Oczekiwane: błąd, nieznane `GameState`.

- [ ] **Step 3: Implementacja**

`scripts/core/game_state.gd`:

```gdscript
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
```

- [ ] **Step 4:** Uruchom testy. Oczekiwane: 16 zaliczonych.
- [ ] **Step 5: Commit** `git add . && git commit -m "feat: add game state with undo"`

### Task 5: Solver i poziomy

**Files:** Create: `scripts/core/solver.gd`, `levels/01.txt` … `levels/05.txt`; Test: `tests/test_solver.gd`, `tests/test_levels.gd`

- [ ] **Step 1: Testy**

`tests/test_solver.gd`:

```gdscript
extends GutTest


func _solve(text: String) -> int:
	return Solver.min_switches(LevelLoader.parse(text))


func test_zero_when_no_switch_needed() -> void:
	assert_eq(_solve("name: T\nsize: 2\nview: XY\n---\n..\nA.\n---\n..\n.B\n"), 0)


func test_one_when_goal_is_hidden_in_start_view() -> void:
	# B=(1,0,0) zasłania w XY ściana (1,0,1), ale w XZ B jest widoczne.
	assert_eq(_solve("name: T\nsize: 2\nview: XY\n---\n..\nAB\n---\n..\n.#\n"), 1)


func test_minus_one_when_unsolvable() -> void:
	assert_eq(_solve("name: T\nsize: 3\nview: XY\n---\n...\n...\nA..\n---\n...\n...\n...\n---\n..B\n...\n...\n"), -1)
```

`tests/test_levels.gd`:

```gdscript
extends GutTest

const EXPECTED := [1, 2, 2, 3, 4]


func test_levels_need_expected_number_of_view_switches() -> void:
	for i in EXPECTED.size():
		var path := "res://levels/%02d.txt" % (i + 1)
		var level := LevelLoader.load_file(path)
		assert_eq(level.error, "", path)
		if level.error == "":
			assert_eq(Solver.min_switches(level), EXPECTED[i], path)
```

- [ ] **Step 2:** Uruchom testy. Oczekiwane: błąd, nieznane `Solver`.

- [ ] **Step 3: Solver**

`scripts/core/solver.gd`:

```gdscript
class_name Solver
extends RefCounted
## BFS po stanach (pozycja, widok). Kroki są darmowe, zmiana widoku kosztuje 1.

const DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## Minimalna liczba zmian widoku albo -1, gdy poziomu nie da się przejść.
static func min_switches(level: Level) -> int:
	var grid := level.grid
	var seen := {}
	var current: Array[Vector4i] = [_key(level.start, level.view)]
	var switches := 0
	while not current.is_empty():
		var following: Array[Vector4i] = []
		while not current.is_empty():
			var key: Vector4i = current.pop_back()
			if seen.has(key):
				continue
			seen[key] = true
			var pos := Vector3i(key.x, key.y, key.z)
			if pos == level.goal:
				return switches
			for dir in DIRECTIONS:
				var target := grid.step(pos, dir, key.w)
				if target != Grid.NONE:
					current.append(_key(target, key.w))
			for view in Views.COUNT:
				if view != key.w and grid.is_visible_in(pos, view):
					following.append(_key(pos, view))
		current = following
		switches += 1
	return -1


static func _key(pos: Vector3i, view: int) -> Vector4i:
	return Vector4i(pos.x, pos.y, pos.z, view)
```

- [ ] **Step 4: Poziomy**

Wygenerowane losowo i przesiane: wszystkie wymagają skoku przez głębokość, a 3–5 mają mniejsze minimum po wyłączeniu reguły zasłaniania, więc zasłanianie jest w nich istotne.

`levels/01.txt`:

```text
name: Skrót
size: 4
view: XY
---
....
....
.o..
.B..
---
....
.A.o
..o.
....
---
..o.
....
..o.
.o..
---
....
....
.o..
....
```

`levels/02.txt`:

```text
name: Drugi rzut
size: 4
view: XY
---
....
....
....
....
---
oo..
..o.
...o
...o
---
A#.o
....
Boo.
....
---
....
#...
....
o...
```

`levels/03.txt`:

```text
name: Zasłona
size: 5
view: XY
---
.....
.....
.....
.....
.oo..
---
.....
.....
.....
....o
.A...
---
.....
.....
.....
...o.
.....
---
oB#..
.#...
.....
..o.#
.....
---
.....
....#
o....
....o
...#.
```

`levels/04.txt`:

```text
name: Trzy strony
size: 5
view: XY
---
.....
#....
.o...
...oo
.....
---
.oo..
.....
.....
.o...
o...#
---
.....
o..o.
..#.#
.oo..
...o.
---
o...o
#....
oo...
..#..
.o...
---
...o.
.....
.A..#
...#o
.o.Bo
```

`levels/05.txt`:

```text
name: Kostka
size: 6
view: XY
---
o.o#..
......
.....o
.....#
o..#.o
......
---
..o...
#o.o..
B.....
......
o.....
..#...
---
......
....oo
......
......
o#.#..
.o....
---
....oo
...##.
..#...
o.....
#.....
.....o
---
.....#
o.....
.#..o.
.o...#
.o...o
....A.
---
.o#...
......
o.....
......
......
......
```

- [ ] **Step 5:** Uruchom testy. Oczekiwane: 20 zaliczonych.
- [ ] **Step 6: Commit** `git add . && git commit -m "feat: add solver and five levels"`

## Chunk 2: Widok

### Task 6: Plansza, kamera, HUD, sterowanie

**Files:** Create: `scripts/board_view.gd`, `scenes/main.tscn`; Test: `tests/test_board_view.gd`

- [ ] **Step 1: Test**

`tests/test_board_view.gd`:

```gdscript
extends GutTest

var board: BoardView


func before_each() -> void:
	board = load("res://scenes/main.tscn").instantiate()
	add_child_autofree(board)


func _press(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = true
	board._unhandled_key_input(event)


func test_builds_one_block_per_occupied_cell() -> void:
	assert_eq(board.blocks.size(), board.state.level.grid.occupied().size())


func test_camera_faces_start_view() -> void:
	assert_true(board.pivot.basis.is_equal_approx(Views.basis(board.state.view)))


func test_view_key_rotates_camera_to_new_view() -> void:
	var target := -1
	for view in Views.COUNT:
		if view != board.state.view and board.state.level.grid.is_visible_in(board.state.pos, view):
			target = view
	assert_ne(target, -1, "poziom 1 pozwala zmienić widok na starcie")
	_press([KEY_1, KEY_2, KEY_3][target])
	assert_eq(board.state.view, target)
	await wait_seconds(BoardView.TURN_TIME + 0.2)
	assert_true(board.pivot.basis.is_equal_approx(Views.basis(target)))


func test_enter_advances_only_after_win() -> void:
	_press(KEY_ENTER)
	assert_eq(board.level_index, 0)
	board.state.pos = board.state.level.goal
	_press(KEY_ENTER)
	assert_eq(board.level_index, 1)
```

- [ ] **Step 2:** Uruchom testy. Oczekiwane: błąd, nieznane `BoardView`.

- [ ] **Step 3: Implementacja**

`scenes/main.tscn`:

```text
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/board_view.gd" id="1"]

[node name="Main" type="Node3D"]
script = ExtResource("1")
```

`scripts/board_view.gd`:

```gdscript
class_name BoardView
extends Node3D
## Rysuje GameState i zamienia klawisze na ruchy. Nie zawiera reguł gry.

const LEVEL_COUNT := 5
const TURN_TIME := 0.6
const MOVE_TIME := 0.12
const FLOOR_COLOR := Color("8fb8de")
const WALL_COLOR := Color("8a4b4b")
const GOAL_COLOR := Color("5fd068")
const PLAYER_COLOR := Color("ffd23f")
const FAR_BRIGHTNESS := 0.45
const MOVE_KEYS := {
	KEY_RIGHT: Vector2i(1, 0), KEY_D: Vector2i(1, 0),
	KEY_LEFT: Vector2i(-1, 0), KEY_A: Vector2i(-1, 0),
	KEY_UP: Vector2i(0, 1), KEY_W: Vector2i(0, 1),
	KEY_DOWN: Vector2i(0, -1), KEY_S: Vector2i(0, -1),
}
const VIEW_KEYS := { KEY_1: Views.XY, KEY_2: Views.XZ, KEY_3: Views.YZ }

var level_index := 0
var state: GameState
var blocks: Dictionary = {}
var pivot := Node3D.new()

var _min_switches := 0
var _board := Node3D.new()
var _camera := Camera3D.new()
var _player := MeshInstance3D.new()
var _status := Label.new()
var _message := Label.new()
var _tween: Tween


func _ready() -> void:
	_build_scene()
	_build_hud()
	_load_level(0)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or state == null:
		return
	if _tween != null and _tween.is_running():
		return
	var code := key.physical_keycode
	if MOVE_KEYS.has(code):
		if state.try_move(MOVE_KEYS[code]):
			_animate(MOVE_TIME)
	elif key.echo:
		return
	elif VIEW_KEYS.has(code):
		_switch_view(VIEW_KEYS[code])
	elif code == KEY_Z:
		var old_view := state.view
		if state.undo():
			_animate(MOVE_TIME if state.view == old_view else TURN_TIME)
	elif code == KEY_R:
		state.restart()
		_animate(TURN_TIME)
	elif code == KEY_ENTER and state.is_won() and level_index + 1 < LEVEL_COUNT:
		_load_level(level_index + 1)


func _switch_view(view: int) -> void:
	if state.try_view(view):
		_animate(TURN_TIME)
	elif view != state.view and not state.is_won():
		_tween = create_tween()
		for i in 2:
			_tween.tween_property(_player, "scale", Vector3.ONE * 0.3, 0.07)
			_tween.tween_property(_player, "scale", Vector3.ONE, 0.07)


func _load_level(index: int) -> void:
	level_index = index
	var level := LevelLoader.load_file("res://levels/%02d.txt" % (index + 1))
	if level.error != "":
		state = null
		_message.text = "Błąd poziomu %d: %s" % [index + 1, level.error]
		push_error(_message.text)
		return
	state = GameState.new(level)
	_min_switches = Solver.min_switches(level)
	_build_blocks(level)
	# Zapas mieści bryłę obróconą w trakcie zmiany widoku.
	_camera.size = level.grid.size * 1.6
	pivot.position = Vector3.ONE * (level.grid.size - 1) / 2.0
	pivot.basis = Views.basis(state.view)
	_player.position = _player_position()
	for pos: Vector3i in blocks:
		_material(pos).albedo_color = _color(pos)
	_update_hud()


func _build_blocks(level: Level) -> void:
	for block: MeshInstance3D in blocks.values():
		block.queue_free()
	blocks.clear()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.94
	for pos: Vector3i in level.grid.occupied():
		var block := MeshInstance3D.new()
		var material := StandardMaterial3D.new()
		material.roughness = 1.0
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		block.mesh = mesh
		block.material_override = material
		block.position = pos
		_board.add_child(block)
		blocks[pos] = block


func _animate(duration: float) -> void:
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_player, "position", _player_position(), duration)
	var target := Views.basis(state.view).get_rotation_quaternion()
	if not pivot.quaternion.is_equal_approx(target):
		_tween.tween_property(pivot, "quaternion", target, duration)
		for pos: Vector3i in blocks:
			_tween.tween_property(_material(pos), "albedo_color", _color(pos), duration)
	_update_hud()


## Postać leży na ścianie klocka zwróconej do kamery.
func _player_position() -> Vector3:
	return Vector3(state.pos) + Vector3(Views.TOWARD[state.view]) * 0.6


func _material(pos: Vector3i) -> StandardMaterial3D:
	return blocks[pos].material_override


func _color(pos: Vector3i) -> Color:
	var base := FLOOR_COLOR
	if pos == state.level.goal:
		base = GOAL_COLOR
	elif state.level.grid.get_cell(pos) == Grid.Cell.WALL:
		base = WALL_COLOR
	var nearness := float(Views.depth(pos, state.view)) / maxi(state.level.grid.size - 1, 1)
	var brightness := lerpf(FAR_BRIGHTNESS, 1.0, nearness)
	return Color(base.r * brightness, base.g * brightness, base.b * brightness)


func _build_scene() -> void:
	add_child(_board)
	add_child(pivot)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.position = Vector3(0, 0, 20)
	pivot.add_child(_camera)
	# Skośne światło obraca się z kamerą: w rzucie wszystkie ściany są równo jasne,
	# a w trakcie obrotu cieniowanie zdradza bryłę.
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-25, -35, 0)
	light.light_energy = 1.35  # wyrównuje stratę od skosu
	_camera.add_child(light)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("14161c")
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = PLAYER_COLOR
	# Przezroczystość przesuwa rysowanie za klocki, więc no_depth_test działa.
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	_player.mesh = sphere
	_player.material_override = material
	_board.add_child(_player)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(24, 20)
	layer.add_child(box)
	var help := Label.new()
	help.text = "Strzałki/WASD: ruch   1/2/3: widok XY/XZ/YZ   Z: cofnij   R: restart"
	help.modulate = Color(1, 1, 1, 0.6)
	_status.add_theme_font_size_override("font_size", 22)
	_message.add_theme_font_size_override("font_size", 26)
	_message.modulate = GOAL_COLOR
	for label: Label in [_status, help, _message]:
		box.add_child(label)


func _update_hud() -> void:
	_status.text = "%d/%d %s   Widok: %s   Zmiany widoku: %d (minimum %d)   Kroki: %d" % [
		level_index + 1, LEVEL_COUNT, state.level.name, Views.NAMES[state.view],
		state.switches, _min_switches, state.steps,
	]
	if not state.is_won():
		_message.text = ""
	elif level_index + 1 < LEVEL_COUNT:
		_message.text = "Cel osiągnięty! Enter: następny poziom"
	else:
		_message.text = "To był ostatni poziom!"
```

- [ ] **Step 4:** Uruchom testy. Oczekiwane: 24 zaliczone.
- [ ] **Step 5: Commit** `git add . && git commit -m "feat: add playable board view"`

### Task 7: Sprawdzenie w oknie i README

**Files:** Create: `README.md`

- [ ] **Step 1:** Uruchom `godot --path .` i sprawdź: klocki wyglądają płasko, bliższe są jaśniejsze, obrót pokazuje bryłę mieszczącą się w oknie, postać jest zawsze widoczna, miga przy niedozwolonym widoku, HUD nie zasłania planszy, polskie znaki są poprawne.
- [ ] **Step 2:** Przejdź poziom 1 i potwierdź komunikat oraz przejście Enterem.
- [ ] **Step 3: README**

`README.md`:

```text
# Rzut

Prototyp gry logicznej w Godot 4.8. Plansza jest trójwymiarowa, ale widać tylko jej
rzut na XY, XZ albo YZ. Liczy się to, co widać: wchodząc na pole, postać przejmuje
jego głębokość. Dojdź do zielonego pola, zmieniając widok jak najmniej razy.

Uruchomienie: `godot --path .`

Sterowanie: strzałki/WASD ruch, 1/2/3 widok, Z cofnij, R restart, Enter następny poziom.

Testy:

    godot --headless --path . --import
    godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -gexit

Zasady i format poziomów: `docs/superpowers/plans/2026-12-29-rzut-prototyp.md`.
```

- [ ] **Step 4: Commit** `git add . && git commit -m "docs: add README"`
- [ ] **Step 5:** Oddaj grę do przetestowania. Pytanie, na które prototyp ma odpowiedzieć: czy gracz planuje zmianę widoku, czy klika losowo?
