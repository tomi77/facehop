class_name Orientation
extends RefCounted
## Ułożenie sześcianu względem ekranu: która ściana jest z przodu i jak jest przekręcona.
## Niezmienne; obrót zwraca nowy obiekt.

var right: Vector3i
var up: Vector3i
var face: int


func _init(p_right := Vector3i(1, 0, 0), p_up := Vector3i(0, 1, 0)) -> void:
	right = p_right
	up = p_up
	face = Faces.of(_cross(right, up))


## Kierunek na siatce odpowiadający kierunkowi ekranu (`dir.y` = 1 to góra).
func delta(dir: Vector2i) -> Vector3i:
	return right * dir.x + up * dir.y


## Ułożenie po obróceniu tak, że na przód wchodzi ściana leżąca z boku `dir`.
func turned(dir: Vector2i) -> Orientation:
	var toward := Faces.DIRS[face]
	if dir.x != 0:
		return Orientation.new(-toward * dir.x, up)
	return Orientation.new(right, -toward * dir.y)


func basis() -> Basis:
	return Basis(Vector3(right), Vector3(up), Vector3(Faces.DIRS[face]))


## Kolumna i wiersz na ekranie (wiersz 0 na dole).
func to_screen(pos: Vector3i, size: int) -> Vector2i:
	return Vector2i(Faces.depth(pos, Faces.of(right), size), Faces.depth(pos, Faces.of(up), size))


## Dowolna komórka z danej kolumny i wiersza ekranu.
func from_screen(screen: Vector2i, size: int) -> Vector3i:
	var pos := delta(screen)
	# Oś skierowana ujemnie zaczyna się od przeciwnej krawędzi siatki.
	for axis in 3:
		if right[axis] + up[axis] < 0:
			pos[axis] += size - 1
	return pos


static func _cross(a: Vector3i, b: Vector3i) -> Vector3i:
	return Vector3i(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
