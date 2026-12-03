extends Node2D
## Zeichenfläche: ruft beim Zeichnen die hinterlegte Funktion auf.

var painter: Callable


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
