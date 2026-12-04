extends Node2D
## The world around the blanket, seen from above: ground, drifting water light and decorations.
## What stands where comes from res://data/scenes.json (x / y in percent of the screen, w in px).

var _key := ""
var _size := Vector2.ZERO
var _scroll: Array = []      # [sprite, speed in texture px per second]


func build(key: String, size: Vector2) -> void:
	if key == _key and size == _size:
		return
	_key = key; _size = size
	for n in get_children():
		n.free()
	_scroll.clear()
	var S: Dictionary = Data.scenes[key]
	match S.base:
		"floor":
			_tiled("res://art/ground/planks.png", .5, 1.0)
		"water":
			_gradient(["#2a9be0", "#44b6ea", "#78d8f0", "#b4f0ee"], true)
			_tiled("res://art/water/caustics_a.webp", .94, .5, Vector2(-16, -16))
			_tiled("res://art/water/caustics_b.webp", 1.4, .3, Vector2(10, -10))
		_:
			var re := RegEx.new()
			re.compile("#[0-9a-fA-F]{6}")
			var hex := re.search_all(S.ground)
			_gradient([hex[-2].get_string(), hex[-1].get_string()], false)
			_tiled("res://art/ground/tufts_%s.png" % key, .5, 1.0)
	for i in S.deco.size():
		var d: Dictionary = S.deco[i]
		var s := Sprite2D.new()
		s.texture = load(d.tex)
		s.position = Vector2(d.x, d.y) / 100.0 * size
		s.scale = Vector2.ONE * (d.w * (1 + 2 * d.pad) / s.texture.get_width())
		s.rotation_degrees = d.r
		add_child(s)
		_animate(s, d.cls, i)


func _animate(s: Sprite2D, cls: String, i: int) -> void:
	var tw := s.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var r := s.rotation; var k := s.scale
	if cls.contains("sway") or cls.contains("breeze"):
		tw.tween_property(s, "rotation", r + deg_to_rad(3), 1.8 + (i % 4) * .3)
		tw.tween_property(s, "rotation", r - deg_to_rad(3), 1.8 + (i % 4) * .3)
	elif cls.contains("bob"):
		tw.tween_property(s, "scale", k * 1.06, 1.1 + (i % 3) * .2)
		tw.tween_property(s, "scale", k, 1.1 + (i % 3) * .2)
	else:
		tw.kill()


func _gradient(cols: Array, radial: bool) -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray(cols.map(func(c): return Color(c)))
	g.offsets = PackedFloat32Array(range(cols.size()).map(func(i): return float(i) / (cols.size() - 1)))
	var t := GradientTexture2D.new()
	t.gradient = g; t.width = 128; t.height = 128
	if radial:
		t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(.5, .45); t.fill_to = Vector2(1.1, .45)
	else:
		t.fill_from = Vector2(0, 0); t.fill_to = Vector2(.4, 1)
	var s := Sprite2D.new()
	s.texture = t; s.centered = false; s.scale = _size / 128.0
	add_child(s)


func _tiled(path: String, k: float, alpha: float, speed := Vector2.ZERO) -> void:
	var s := Sprite2D.new()
	s.texture = load(path); s.centered = false; s.scale = Vector2(k, k)
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true; s.region_rect = Rect2(Vector2.ZERO, _size / k)
	s.modulate.a = alpha
	add_child(s)
	if speed != Vector2.ZERO:
		_scroll.append([s, speed])


func _process(delta: float) -> void:
	for e in _scroll:
		var s: Sprite2D = e[0]
		var size := s.texture.get_size()
		var p: Vector2 = s.region_rect.position + e[1] * delta
		s.region_rect.position = Vector2(fposmod(p.x, size.x), fposmod(p.y, size.y))
