class_name Level
extends RefCounted
## Dane poziomu. Niepuste `error` oznacza, że reszta pól jest nieważna.

var error := ""
var name := ""
var grid: Grid
var start := Grid.NONE
var goal := Grid.NONE
var view := Views.XY
