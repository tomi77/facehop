class_name Progress
extends RefCounted
## Zapamiętuje między uruchomieniami bieżący i najdalszy odblokowany poziom (indeksy od 0)
## oraz opis pierwszej wygranej na każdym poziomie.

const DEFAULT_PATH := "user://progress.cfg"

var current := 0
var unlocked := 0
var results := {}

var _path: String
var _level_count: int


## Brak pliku lub uszkodzony zapis oznacza grę od początku.
func _init(level_count: int, path := DEFAULT_PATH) -> void:
	_level_count = level_count
	_path = path
	var file := ConfigFile.new()
	if file.load(_path) != OK:
		return
	unlocked = _index(file.get_value("progress", "unlocked", 0), level_count - 1)
	current = _index(file.get_value("progress", "current", 0), unlocked)
	for index in level_count:
		var result: Variant = file.get_value("results", str(index), "")
		if result is String and result != "":
			results[index] = result


func enter(index: int) -> void:
	current = index
	unlocked = maxi(unlocked, index)
	_save()


## Wygrana odblokowuje następny poziom od razu, więc zamknięcie gry w trakcie animacji nic nie gubi.
func complete(index: int) -> void:
	enter(mini(index + 1, _level_count - 1))


## Liczy się pierwsza wygrana; powtórki, już ze znanym rozwiązaniem, jej nie nadpisują.
func record(index: int, description: String) -> void:
	if not results.has(index):
		results[index] = description
		_save()


func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("progress", "unlocked", unlocked)
	file.set_value("progress", "current", current)
	for index: int in results:
		file.set_value("results", str(index), results[index])
	var error := file.save(_path)
	if error != OK:
		push_warning("Nie udało się zapisać postępu: %s" % error_string(error))


static func _index(value: Variant, highest: int) -> int:
	return clampi(value, 0, highest) if value is int else 0
