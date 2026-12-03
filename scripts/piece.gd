extends Node2D
## Ein Tier: Logik (belegte Felder, Drehung) plus Bild.

const Species = preload("res://scripts/species.gd")
const TEX_CELL := 256.0

var key := ""
var sp := ""
var base_cells: Array[Vector2i] = []   # Lage aus der Level-Lösung, Kopf zuerst
var cells: Array[Vector2i] = []        # aktuelle Lage
var canon: Array[Vector2i] = []        # Lage des Bildes
var w := 1
var h := 1
var k := 0
var placed := false
var grid := Vector2i.ZERO
var sol_pos := Vector2i.ZERO
var mood := ""
var home := Vector2.ZERO
var cell := 100.0
var dragging := false

var holder := Node2D.new()
var shadow := Sprite2D.new()
var spr := Sprite2D.new()
var bubble := Node2D.new()
var _flip := false
var _quarter := 0
var _angle := 0.0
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
	sol_pos = mn
	canon = Species.canonical(base_cells)
	var path := "res://assets/animals/%s_%s.png" % [sp, Species.key_of(canon)]
	add_child(holder)
	if ResourceLoader.exists(path):
		spr.texture = load(path)
		shadow.texture = spr.texture
		shadow.modulate = Color(0.25, 0.15, 0.1, 0.22)
		holder.add_child(shadow)
		holder.add_child(spr)
	bubble.set_script(preload("res://scripts/canvas.gd"))
	bubble.painter = _paint_bubble
	bubble.visible = false
	add_child(bubble)
	_t = randf() * TAU
	update_cells()
	_orient(false, false)
	set_mood("awake")


func update_cells() -> void:
	cells = Species.transform(base_cells, false, k)
	w = 1
	h = 1
	for c in cells:
		w = max(w, c.x + 1)
		h = max(h, c.y + 1)


## Sucht die Spiegelung/Drehung, die das Bild auf die aktuelle Lage bringt.
func _orient(animated: bool, prefer_next: bool) -> void:
	var tries: Array = []
	if prefer_next:
		tries.append([_flip, (_quarter + 1) % 4])
	for f in [false, true]:
		for q in 4:
			tries.append([f, q])
	for t in tries:
		var c := Species.transform(canon, t[0], t[1])
		if c[0] != cells[0]:
			continue
		var same := true
		for v in c:
			if not v in cells:
				same = false
		if same:
			_flip = t[0]
			_quarter = t[1]
			break
	var target := _quarter * PI / 2
	_angle += wrapf(target - _angle, -PI, PI) if not prefer_next else wrapf(target - _angle, 0.0, TAU)
	if _spin:
		_spin.kill()
	_apply_size()
	if animated:
		_spin = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_spin.tween_property(spr, "rotation", _angle, 0.24)
		_spin.tween_property(shadow, "rotation", _angle, 0.24)
		_spin.tween_property(holder, "position", Vector2(w, h) * cell / 2.0, 0.24)
	else:
		spr.rotation = _angle
		shadow.rotation = _angle
		holder.position = Vector2(w, h) * cell / 2.0
	queue_redraw()


func _apply_size() -> void:
	var s := cell / TEX_CELL
	spr.scale = Vector2(-s if _flip else s, s)
	shadow.scale = spr.scale
	shadow.position = Vector2(0, cell * (0.16 if dragging else 0.05))
	bubble.position = (Vector2(cells[0]) + Vector2(0.82, 0.2)) * cell
	bubble.scale = Vector2.ONE * cell / 100.0


func set_cell(px: float) -> void:
	cell = px
	_apply_size()
	holder.position = Vector2(w, h) * cell / 2.0
	queue_redraw()


func set_dragging(on: bool) -> void:
	dragging = on
	z_index = 20 if on else 0
	_apply_size()


func turn(animated := true) -> void:
	k = (k + 1) % 4
	update_cells()
	_orient(animated, true)


func set_mood(m: String) -> void:
	if m == mood:
		return
	mood = m
	bubble.visible = (m == "grumpy")


func move_to(pos: Vector2, s: float, time := 0.16) -> void:
	if _move:
		_move.kill()
	if time <= 0.0:
		position = pos
		scale = Vector2.ONE * s
		return
	_move = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_move.tween_property(self, "position", pos, time)
	_move.tween_property(self, "scale", Vector2.ONE * s, time)


func stop_move() -> void:
	if _move:
		_move.kill()


## Kleines "Plumps" beim Ablegen.
func pop() -> void:
	_busy = true
	holder.scale = Vector2(1.14, 0.84)
	var tw := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "scale", Vector2.ONE, 0.5)
	tw.tween_callback(func(): _busy = false)


func shake() -> void:
	var tw := create_tween()
	var p := position
	for dx in [-8.0, 8.0, -5.0, 5.0, 0.0]:
		tw.tween_property(self, "position", p + Vector2(dx, 0), 0.04)


func _process(delta: float) -> void:
	_t += delta
	if _busy:
		return
	if mood == "happy":            # schlafen: ruhig atmen
		var b := 0.018 * sin(_t * 1.8)
		holder.scale = Vector2(1.0 + b, 1.0 - b)
	elif mood == "grumpy":         # unzufrieden: zappeln
		holder.scale = Vector2.ONE
		holder.rotation = 0.03 * sin(_t * 14.0)
		return
	else:
		holder.scale = Vector2.ONE * (1.0 + 0.012 * sin(_t * 3.0))
	holder.rotation = 0.0


func _paint_bubble(c: Node2D) -> void:
	c.draw_circle(Vector2(0, 2), 17, Color(0, 0, 0, 0.15))
	c.draw_circle(Vector2.ZERO, 17, Color("ff6b5e"))
	c.draw_circle(Vector2.ZERO, 13.5, Color.WHITE)
	c.draw_line(Vector2(0, -8), Vector2(0, 2), Color("ff6b5e"), 4.5, true)
	c.draw_circle(Vector2(0, 8), 2.6, Color("ff6b5e"))


## Ersatzdarstellung, falls für eine Form noch kein Bild existiert.
func _draw() -> void:
	if spr.texture != null:
		return
	var col: Color = Species.SPECIES[sp].color
	for c in cells:
		draw_rect(Rect2(Vector2(c) * cell + Vector2(4, 4), Vector2(cell - 8, cell - 8)), col)
	draw_circle((Vector2(cells[0]) + Vector2(0.35, 0.45)) * cell, cell * 0.05, Color("2f2630"))
	draw_circle((Vector2(cells[0]) + Vector2(0.65, 0.45)) * cell, cell * 0.05, Color("2f2630"))
