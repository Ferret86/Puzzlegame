extends Node3D
## Ein Tier: Logik (belegte Felder, Drehung) plus 3D-Modell.

const Animals = preload("res://scripts/animals.gd")

var key := ""
var sp := ""
var base_cells: Array[Vector2i] = []   # Grundausrichtung, Kopf zuerst
var cells: Array[Vector2i] = []        # aktuelle Ausrichtung
var w0 := 1
var h0 := 1
var w := 1
var h := 1
var k := 0                # Vierteldrehungen (0..3)
var turns := 0            # ungekürzt, für die Animation
var placed := false
var grid := Vector2i.ZERO
var sol_pos := Vector2i.ZERO
var mood := ""
var home := Vector3.ZERO
var model: Node3D
var head: Node3D
var _t := 0.0
var _busy := false
var _move: Tween
var _spin: Tween


func setup(species: String, abs_cells: Array) -> void:
	sp = species
	var mn := Vector2i(99, 99)
	for c: Vector2i in abs_cells:
		mn = Vector2i(min(mn.x, c.x), min(mn.y, c.y))
	for c: Vector2i in abs_cells:
		base_cells.append(c - mn)
		w0 = max(w0, c.x - mn.x + 1)
		h0 = max(h0, c.y - mn.y + 1)
	sol_pos = mn
	var built := Animals.build(sp, base_cells)
	model = built.model
	head = built.head
	add_child(model)
	_t = randf() * TAU
	update_cells()
	set_mood("awake")


func update_cells() -> void:
	cells = base_cells.duplicate()
	w = w0
	h = h0
	for i in k:
		for j in cells.size():
			cells[j] = Vector2i(h - 1 - cells[j].y, cells[j].x)
		var tmp := w
		w = h
		h = tmp


func _offset() -> Vector3:
	match k:
		1: return Vector3(h0, 0, 0)
		2: return Vector3(w0, 0, h0)
		3: return Vector3(0, 0, w0)
	return Vector3.ZERO


## Dreht eine Vierteldrehung weiter (Logik sofort, Modell animiert oder direkt).
func turn(animated := true) -> void:
	k = (k + 1) % 4
	turns += 1
	update_cells()
	var ang := -PI / 2 * turns
	if _spin:
		_spin.kill()
	if animated:
		_spin = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_spin.tween_property(model, "rotation:y", ang, 0.22)
		_spin.tween_property(model, "position", _offset(), 0.22)
		_spin.tween_property(head, "rotation:y", -ang, 0.22)
	else:
		model.rotation.y = ang
		model.position = _offset()
		head.rotation.y = -ang


func unturn() -> void:
	k = (k + 3) % 4
	turns -= 1
	update_cells()


func set_mood(m: String) -> void:
	if m == mood:
		return
	mood = m
	Animals.set_mood(head, m)


func move_to(pos: Vector3, s: float, time := 0.16) -> void:
	if _move:
		_move.kill()
	_move = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_move.tween_property(self, "position", pos, time)
	_move.tween_property(self, "scale", Vector3.ONE * s, time)


func stop_move() -> void:
	if _move:
		_move.kill()


## Kleines "Plumps" beim Ablegen.
func pop() -> void:
	_busy = true
	model.scale = Vector3(1.1, 0.7, 1.1)
	var tw := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "scale", Vector3.ONE, 0.5)
	tw.tween_callback(func(): _busy = false)


func shake() -> void:
	var tw := create_tween()
	var p := position
	for dx in [-0.08, 0.08, -0.05, 0.05, 0.0]:
		tw.tween_property(self, "position", p + Vector3(dx, 0, 0), 0.04)


func _process(delta: float) -> void:
	_t += delta
	if _busy:
		return
	# schlafende Tiere atmen ruhig, wache wippen leicht
	var amp := 0.05 if mood == "happy" else 0.02
	var speed := 1.8 if mood == "happy" else 3.0
	model.scale.y = 1.0 + amp * sin(_t * speed)
	head.position.y = Animals.HEAD_Y + (0.012 * sin(_t * speed) if mood == "happy" else 0.0)
