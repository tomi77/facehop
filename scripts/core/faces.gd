class_name Faces
extends RefCounted
## Sześć ścian sześcianu. Indeks ściany to też kierunek „do kamery”, gdy na nią patrzymy.
## Pary (0,1), (2,3), (4,5) leżą naprzeciwko siebie na osiach X, Y, Z.

const COUNT := 6
const FRONT := 4
const DIRS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
	Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]
## Ściany sąsiadujące z daną: na nie można obrócić sześcian i w ich stronę chodzić.
const NEIGHBORS: Array[Array] = [
	[2, 3, 4, 5], [2, 3, 4, 5],
	[0, 1, 4, 5], [0, 1, 4, 5],
	[0, 1, 2, 3], [0, 1, 2, 3],
]


static func of(dir: Vector3i) -> int:
	return DIRS.find(dir)


## Współrzędna wzdłuż kierunku ściany, od 0; size - 1 leży na samej ścianie.
static func depth(pos: Vector3i, face: int, size: int) -> int:
	var coordinate := pos[face >> 1]
	return coordinate if face % 2 == 0 else size - 1 - coordinate
