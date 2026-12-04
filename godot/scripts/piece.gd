class_name Piece
extends Node2D
## One animal: a polyomino with the head on cells[0]. Drawn from parts in 100-unit cells and scaled to `unit` px.

var key := ""
var sp := ""
var cells: Array = []        # Vector2i, head first, top-left of the bounding box is (0,0)
var w := 1
var h := 1
var pos = null               # Vector2i on the blanket, or null while in the tray / in the hand
var mood := ""
var unit := 50.0
var slot := Vector2.ZERO     # place in the tray
var sol_cells: Array = []
var sol_pos := Vector2i.ZERO

var _art := Node2D.new()
var _tween: Tween


func _init() -> void:
	add_child(_art)


func setup(k: String, species: String, solution: Array) -> void:
	key = k; sp = species
	var mn := Vector2i(99, 99)
	for c in solution:
		mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y))
	cells = solution.map(func(c): return c - mn)
	sol_cells = cells.duplicate(); sol_pos = mn
	_dims()


func _dims() -> void:
	w = 0; h = 0
	for c in cells:
		w = max(w, c.x + 1); h = max(h, c.y + 1)


## Quarter turn clockwise.
func rot() -> void:
	var hh := h
	cells = cells.map(func(c): return Vector2i(hh - 1 - c.y, c.x))
	_dims()


func set_unit(u: float) -> void:
	unit = u
	_art.scale = Vector2.ONE * (u / 100.0)


func hit(p: Vector2) -> bool:
	var c := ((p - position) / unit).floor()
	return cells.has(Vector2i(c))


func redraw() -> void:
	for n in _art.get_children():
		n.free()
	var S: Dictionary = Data.species[sp]
	var body := Sprite2D.new()
	body.texture = Data.body_texture(sp, cells); body.centered = false; body.scale = Vector2(.5, .5)
	_art.add_child(body)
	for i in cells.size():
		if S.deco and (i > 0 or sp == "hedgehog"):
			_part("deco", Vector2(cells[i]) * 100 + Vector2(50, 50))
	if S.tail and cells.size() > 1:
		var dist := Data._dist(cells)
		var tail := 0
		for i in dist.size():
			if dist[i] >= dist[tail]: tail = i
		var c: Vector2i = cells[tail]
		for o in cells:
			if absi(o.x - c.x) + absi(o.y - c.y) == 1:
				_part("tail", Vector2(c) * 100 + Vector2(50, 50) - Vector2(c - o) * 4)
				break
	var head := Vector2(cells[0]) * 100 + Vector2(50, 50)
	_part("face_" + (mood if mood != "" else "awake"), head)
	if mood == "happy":
		for i in 2:
			var z := Label.new()
			z.text = "z"; z.add_theme_font_override("font", Data.font); z.add_theme_font_size_override("font_size", 22 - i * 5)
			z.add_theme_color_override("font_color", Color("#7a6a9a"))
			z.position = head + Vector2(22 + i * 9, -52 - i * 9)
			_art.add_child(z)
			var tw := z.create_tween().set_loops()
			tw.tween_property(z, "modulate:a", 0.15, 1.2).set_delay(i * .5)
			tw.tween_property(z, "modulate:a", 1.0, 1.2)


func _part(what: String, at: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = Data.part(sp, what); s.position = at; s.scale = Vector2.ONE / 3.0
	_art.add_child(s)


## Little bounce when the animal lands (or a shake when a turn does not fit).
func pop(nope := false) -> void:
	if _tween: _tween.kill()
	var k := unit / 100.0
	var mid := Vector2(w, h) * 50
	_tween = create_tween()
	if nope:
		for dx in [-6.0, 6.0, -4.0, 4.0, 0.0]:
			_tween.tween_property(_art, "position:x", dx, .05)
	else:
		_tween.tween_method(func(s: float): _art.scale = Vector2.ONE * k * s; _art.position = mid * k * (1 - s), 1.12, 1.0, .22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
