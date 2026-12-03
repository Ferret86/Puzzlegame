extends Node3D
## Kuschelwiese – Tiere so auf die Decke legen, dass alle zufrieden sind.

const Levels = preload("res://scripts/levels.gd")
const Animals = preload("res://scripts/animals.gd")
const Piece = preload("res://scripts/piece.gd")

const TILT := 22.0          # Kameraneigung gegen die Senkrechte
const LIFT := 0.5           # Höhe beim Ziehen
const TILE_BG := {"s": Color("ffe98f"), "w": Color("cfeaff"), "k": Color("ffd9e8")}
const INK := Color("4a3b35")
const CREAM := Color("fff8ec")

var lvl := 0
var L: Dictionary
var cols := 3
var rows := 3
var pieces: Array = []
var won := false
var moves := 0
var solved := {}
var sound_on := true
var tray_scale := 0.55
var drag = null
var touch := false
var badges := {}
var ghosts: Array[MeshInstance3D] = []

var cam: Camera3D
var board_root: Node3D
var pieces_root: Node3D
var tray_mat: MeshInstance3D
var top_box: VBoxContainer
var lvl_label: Label
var chips: HFlowContainer
var hint: Label
var win_panel: Control
var win_text: Label
var next_btn: Button
var lvl_panel: Control
var lvl_grid: GridContainer
var sound_btn: Button
var sfx := {}


func _ready() -> void:
	_build_world()
	_build_ui()
	_build_sounds()
	_load_save()
	get_viewport().size_changed.connect(_layout)
	var solve := false
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			lvl = clamp(int(a.split("=")[1]) - 1, 0, Levels.LEVELS.size() - 1)
		elif a == "--solve":
			solve = true
		elif a.begins_with("--shot="):
			shot = a.split("=")[1]
	await load_level(lvl)
	if solve:
		_debug_solve()
	if "--selftest" in OS.get_cmdline_user_args():
		await _debug_selftest()
	if shot != "":
		await get_tree().create_timer(0.9).timeout
		get_viewport().get_texture().get_image().save_png(shot)
		print("STATE won=", won, " moods=", pieces.map(func(p): return p.sp + ":" + p.mood))
		get_tree().quit()


# ---------- Aufbau ----------

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("b4e096")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff6ea")
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -28, 0)
	sun.light_energy = 0.42
	sun.light_color = Color("fff4e0")
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.45
	sun.shadow_blur = 2.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees = Vector3(-90 + TILT, 0, 0)
	cam.near = 0.5
	cam.far = 80.0
	add_child(cam)

	# Wiese mit Blümchen
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	ground.material_override = Animals.mat(Color("b4e096"))
	ground.position.y = -0.08
	add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var petal := [Color("ffffff"), Color("ffd1e1"), Color("fff3a8"), Color("9fd484")]
	for i in 160:
		var p := Vector3(rng.randf_range(-9, 9), -0.07, rng.randf_range(-12, 14))
		var c: Color = petal[rng.randi() % petal.size()]
		var s := rng.randf_range(0.1, 0.2) if c != petal[3] else rng.randf_range(0.5, 1.4)
		var f := Animals.ball(self, p, Vector3(s, 0.04, s), c)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	tray_mat = MeshInstance3D.new()
	tray_mat.mesh = BoxMesh.new()
	tray_mat.material_override = Animals.mat(Color(1, 1, 1, 0.3))
	tray_mat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tray_mat)

	board_root = Node3D.new()
	add_child(board_root)
	pieces_root = Node3D.new()
	add_child(pieces_root)

	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.45, 0.85, 0.4, 0.6)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 8:
		var g := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.9, 0.03, 0.9)
		g.mesh = b
		g.material_override = gm
		g.visible = false
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
		ghosts.append(g)


func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = Animals.mat(color)
	parent.add_child(mi)
	return mi


func _style(color: Color, radius := 22, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.5
	s.content_margin_bottom = pad * 0.5
	s.shadow_color = Color(0, 0, 0, 0.14)
	s.shadow_size = 2
	s.shadow_offset = Vector2(0, 4)
	return s


func _button(text: String, color := CREAM, font_color := INK, size := 30) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, _style(color.darkened(0.08) if st == "pressed" else color, 22, 22))
	for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(fc, font_color)
	return b


func _label(text: String, size: int, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _overlay(title: String) -> Array:
	var dim := ColorRect.new()
	dim.color = Color(0.2, 0.33, 0.17, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(CREAM, 40, 44))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)
	var t := _label(title, 52, Color("3d7a3a"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	return [dim, box]


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	root.add_child(margin)
	top_box = VBoxContainer.new()
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_box.add_theme_constant_override("separation", 12)
	margin.add_child(top_box)

	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 12)
	top_box.add_child(bar)
	var titles := VBoxContainer.new()
	titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -6)
	bar.add_child(titles)
	titles.add_child(_label("Kuschelwiese", 46, Color("3d7a3a")))
	lvl_label = _label("", 24, Color("5d8f55"))
	titles.add_child(lvl_label)
	sound_btn = _button("Ton", CREAM, INK, 24)
	sound_btn.pressed.connect(func():
		sound_on = not sound_on
		sound_btn.modulate.a = 1.0 if sound_on else 0.5
		_play("tap"))
	bar.add_child(sound_btn)
	var reset := _button("Neu", CREAM, INK, 24)
	reset.pressed.connect(func(): load_level(lvl))
	bar.add_child(reset)
	var levels := _button("Level", CREAM, INK, 24)
	levels.pressed.connect(_show_levels)
	bar.add_child(levels)

	chips = HFlowContainer.new()
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.add_theme_constant_override("h_separation", 10)
	chips.add_theme_constant_override("v_separation", 8)
	top_box.add_child(chips)
	hint = _label("", 24, Color("4f7f49"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_box.add_child(hint)

	var w := _overlay("Alle kuscheln!")
	win_panel = w[0]
	root.add_child(win_panel)
	win_text = _label("", 28)
	win_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	win_text.custom_minimum_size.x = 440
	w[1].add_child(win_text)
	next_btn = _button("Nächstes Level", Color("ff8f7a"), Color.WHITE, 34)
	next_btn.pressed.connect(func(): load_level((lvl + 1) % Levels.LEVELS.size()))
	w[1].add_child(next_btn)

	var l := _overlay("Level")
	lvl_panel = l[0]
	root.add_child(lvl_panel)
	lvl_grid = GridContainer.new()
	lvl_grid.columns = 5
	lvl_grid.add_theme_constant_override("h_separation", 12)
	lvl_grid.add_theme_constant_override("v_separation", 12)
	l[1].add_child(lvl_grid)
	var close := _button("Schließen", CREAM.darkened(0.06), INK, 28)
	close.pressed.connect(func(): lvl_panel.visible = false)
	l[1].add_child(close)


func _show_levels() -> void:
	for c in lvl_grid.get_children():
		c.queue_free()
	for i in Levels.LEVELS.size():
		var b := _button(str(i + 1), Color("d9f5c6") if solved.has(i) else Color.WHITE, INK, 30)
		b.custom_minimum_size = Vector2(84, 84)
		if i == lvl:
			b.add_theme_color_override("font_color", Color("ff6f55"))
		b.pressed.connect(func(): load_level(i))
		lvl_grid.add_child(b)
	lvl_panel.visible = true


func _build_sounds() -> void:
	var defs := {
		"tap": [[520, 0.06]], "pick": [[440, 0.05]], "place": [[330, 0.07], [494, 0.11]],
		"back": [[220, 0.09]], "nope": [[180, 0.12]], "win": [[523, 0.12], [659, 0.12], [784, 0.12], [1047, 0.35]],
	}
	for key in defs:
		var rate := 22050
		var data := PackedByteArray()
		for note in defs[key]:
			var cnt := int(note[1] * rate)
			var start := data.size()
			data.resize(start + cnt * 2)
			for i in cnt:
				var t := float(i) / rate
				var f: float = note[0] * (1.0 + 0.25 * t / note[1])
				var v := sin(TAU * f * t) * exp(-4.0 * t / note[1]) * 0.35
				data.encode_s16(start + i * 2, int(v * 32767))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = rate
		wav.data = data
		var pl := AudioStreamPlayer.new()
		pl.stream = wav
		add_child(pl)
		sfx[key] = pl


func _play(key: String) -> void:
	if sound_on:
		sfx[key].play()


func _load_save() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://save.cfg") == OK:
		for i in cf.get_value("game", "solved", []):
			solved[int(i)] = true
		lvl = clamp(int(cf.get_value("game", "level", 0)), 0, Levels.LEVELS.size() - 1)


func _save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "solved", solved.keys())
	cf.set_value("game", "level", lvl)
	cf.save("user://save.cfg")


# ---------- Level ----------

func is_hole(x: int, y: int) -> bool:
	return L.grid[y][x] == "#"


func tile_at(x: int, y: int) -> String:
	return L.tiles[y][x]


func cell_pos(g: Vector2i) -> Vector3:
	return Vector3(g.x - cols / 2.0, 0, g.y - rows / 2.0)


func load_level(n: int) -> void:
	lvl = n
	L = Levels.LEVELS[n]
	rows = L.grid.size()
	cols = L.grid[0].length()
	won = false
	moves = 0
	drag = null
	_ghost(null, Vector2i.ZERO)
	_save()
	win_panel.visible = false
	lvl_panel.visible = false
	lvl_label.text = "Level %d / %d" % [n + 1, Levels.LEVELS.size()]
	hint.text = L.get("hint", "Alle Tiere müssen auf die Decke – und zufrieden sein.")
	for c in board_root.get_children():
		c.queue_free()
	for p in pieces:
		p.queue_free()
	pieces.clear()
	badges.clear()
	_build_board()

	var by := {}
	var order: Array = []
	for y in rows:
		for x in cols:
			var ch: String = L.grid[y][x]
			if ch == "#":
				continue
			var key := ch.to_lower()
			if not by.has(key):
				by[key] = []
				order.append(key)
			if ch != key:
				by[key].push_front(Vector2i(x, y))
			else:
				by[key].append(Vector2i(x, y))
	order.shuffle()
	for key in order:
		var p := Piece.new()
		p.key = key
		pieces_root.add_child(p)
		p.setup(Levels.LETTERS[key], by[key])
		for i in randi() % 4:
			p.turn(false)
		pieces.append(p)
	_refresh()
	await get_tree().process_frame
	await get_tree().process_frame
	_layout(false)


func _build_board() -> void:
	_box(board_root, Vector3(0, -0.06, 0), Vector3(cols + 0.5, 0.08, rows + 0.5), Color("ff8f7a"))
	_box(board_root, Vector3(0, -0.045, 0), Vector3(cols + 0.3, 0.08, rows + 0.3), Color("ffb3a3"))
	for y in rows:
		for x in cols:
			var c := cell_pos(Vector2i(x, y)) + Vector3(0.5, 0, 0.5)
			if is_hole(x, y):
				_box(board_root, c + Vector3(0, -0.02, 0), Vector3(1, 0.06, 1), Color("8fcf78"))
				Animals.ball(board_root, c + Vector3(-0.17, 0.12, 0.1), Vector3(0.5, 0.42, 0.5), Color("4f9d4a"))
				Animals.ball(board_root, c + Vector3(0.18, 0.1, 0.12), Vector3(0.46, 0.36, 0.46), Color("4f9d4a"))
				Animals.ball(board_root, c + Vector3(0, 0.2, -0.1), Vector3(0.6, 0.52, 0.6), Color("5fae57"))
				Animals.ball(board_root, c + Vector3(-0.1, 0.44, -0.05), Vector3(0.12, 0.08, 0.12), Color("ffd1e1"))
				Animals.ball(board_root, c + Vector3(0.2, 0.3, 0.14), Vector3(0.12, 0.08, 0.12), Color("fff3a8"))
				Animals.ball(board_root, c + Vector3(-0.24, 0.3, 0.2), Vector3(0.1, 0.07, 0.1), Color.WHITE)
				continue
			var t := tile_at(x, y)
			var col: Color = TILE_BG.get(t, Color("fff0d9") if (x + y) % 2 == 1 else Color("fff8ec"))
			_box(board_root, c + Vector3(0, -0.02, 0), Vector3(0.96, 0.06, 0.96), col)
			if TILE_BG.has(t):
				var icon := Animals.tile_icon(t)
				icon.position = c + Vector3(0, 0.02, 0)
				board_root.add_child(icon)
				var b := Node3D.new()
				b.position = c + Vector3(0.3, 0.78, -0.3)
				Animals.ball(b, Vector3.ZERO, Vector3(0.36, 0.03, 0.36), Color.WHITE)
				var bi := Animals.tile_icon(t)
				bi.scale = Vector3.ONE * 0.36
				bi.position.y = 0.02
				b.add_child(bi)
				b.visible = false
				board_root.add_child(b)
				badges[Vector2i(x, y)] = b


# ---------- Anordnung ----------

func _layout(animated := true) -> void:
	if pieces.is_empty():
		return
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / vp.y
	var c := cos(deg_to_rad(TILT))
	var f := (top_box.size.y + 34.0) / vp.y
	var wv: float = max(cols + 1.0, 5.2)
	var fixed := rows * c + 0.5 + (3.3 if pieces.size() > 6 else 2.8) + 0.3
	var size: float = max(wv / aspect, fixed / (1.0 - f))
	var top_u := f * size
	cam.size = size
	var zc := -rows / 2.0 - (-size / 2.0 + top_u + 0.35) / c
	var back := Vector3(0, cos(deg_to_rad(TILT)), sin(deg_to_rad(TILT)))
	cam.position = Vector3(0, 0, zc) + back * 30.0

	# Ablage unter der Decke
	var z0 := rows / 2.0 + 0.75
	var z1 := zc + (size / 2.0 - 0.2) / c
	var tw: float = min(size * aspect - 0.5, 9.0)
	tray_mat.mesh.size = Vector3(tw, 0.04, z1 - z0)
	tray_mat.position = Vector3(0, -0.06, (z0 + z1) / 2.0)
	var gap := 0.28
	var s := 0.66
	var rows_out: Array = []
	while s > 0.2:
		rows_out = [[]]
		var x := 0.0
		var total := 0.0
		var row_h := 0.0
		for p in pieces:
			if x > 0.0 and x + p.w * s > tw - 0.5:
				rows_out.append([])
				total += row_h + gap
				x = 0.0
				row_h = 0.0
			rows_out[-1].append(p)
			x += p.w * s + gap
			row_h = max(row_h, p.h * s)
		total += row_h
		if total <= z1 - z0 - 0.5:
			break
		s -= 0.03
	tray_scale = s
	var total_h := 0.0
	var heights: Array = []
	for r in rows_out:
		var mh := 0.0
		for p in r:
			mh = max(mh, p.h * s)
		heights.append(mh)
		total_h += mh
	total_h += gap * (rows_out.size() - 1)
	var z := (z0 + z1) / 2.0 - total_h / 2.0
	for i in rows_out.size():
		var rw := -gap
		for p in rows_out[i]:
			rw += p.w * s + gap
		var x := -rw / 2.0
		for p in rows_out[i]:
			p.home = Vector3(x, 0.02, z + (heights[i] - p.h * s) / 2.0)
			x += p.w * s + gap
		z += heights[i] + gap
	for p in pieces:
		if drag != null and drag.p == p:
			continue
		if p.placed:
			p.move_to(cell_pos(p.grid), 1.0, 0.16 if animated else 0.0)
		else:
			p.move_to(p.home, s, 0.16 if animated else 0.0)


# ---------- Regeln ----------

func occupancy(except = null) -> Dictionary:
	var m := {}
	for p in pieces:
		if p.placed and p != except:
			for c: Vector2i in p.cells:
				m[c + p.grid] = p
	return m


func fits(p, g: Vector2i) -> bool:
	var m := occupancy(p)
	for c: Vector2i in p.cells:
		var a := c + g
		if a.x < 0 or a.y < 0 or a.x >= cols or a.y >= rows or is_hole(a.x, a.y) or m.has(a):
			return false
	return true


func wish_of(p):
	var w = Animals.SPECIES[p.sp].get("wish")
	if w == null:
		return null
	if w.t in ["not_near", "near"]:
		if not pieces.any(func(o): return o.sp == w.v):
			return null
	elif not L.tiles.any(func(r): return w.v in r):
		return null
	return w


func wish_ok(p, m: Dictionary) -> bool:
	var w = wish_of(p)
	if w == null or not p.placed:
		return true
	var head: Vector2i = p.cells[0] + p.grid
	match w.t:
		"head_on":
			return tile_at(head.x, head.y) == w.v
		"avoid":
			for c: Vector2i in p.cells:
				if tile_at(c.x + p.grid.x, c.y + p.grid.y) == w.v:
					return false
			return true
	var near := false
	for c: Vector2i in p.cells:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var o = m.get(c + p.grid + d)
			if o != null and o != p and o.sp == w.v:
				near = true
	return near if w.t == "near" else not near


func _refresh() -> void:
	var m := occupancy()
	var all_ok := true
	for p in pieces:
		var ok := wish_ok(p, m)
		if not p.placed or not ok:
			all_ok = false
		p.set_mood("awake" if not p.placed else ("happy" if ok else "grumpy"))
	for g in badges:
		badges[g].visible = m.has(g)

	for c in chips.get_children():
		chips.remove_child(c)
		c.queue_free()
	var seen := {}
	for p in pieces:
		var w = wish_of(p)
		if w == null or seen.has(p.sp):
			continue
		seen[p.sp] = true
		var mine := pieces.filter(func(o): return o.sp == p.sp)
		var placed := mine.filter(func(o): return o.placed)
		var bad := placed.any(func(o): return not wish_ok(o, m))
		var color := CREAM
		if bad:
			color = Color("ffd0c8")
		elif placed.size() == mine.size():
			color = Color("d4f3bf")
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", _style(color, 24, 16))
		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 8)
		chip.add_child(hb)
		var dot := Panel.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.custom_minimum_size = Vector2(26, 26)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ds := StyleBoxFlat.new()
		ds.bg_color = Animals.SPECIES[p.sp].body
		ds.set_corner_radius_all(9)
		ds.set_border_width_all(3)
		ds.border_color = Animals.SPECIES[p.sp].body.darkened(0.3)
		dot.add_theme_stylebox_override("panel", ds)
		hb.add_child(dot)
		hb.add_child(_label("%s: %s" % [Animals.SPECIES[p.sp].name, w.text], 22))
		chips.add_child(chip)
	if all_ok and not won:
		_win()


func _win() -> void:
	won = true
	solved[lvl] = true
	_save()
	_play("win")
	var my_lvl := lvl
	for p in pieces:
		var z := Label3D.new()
		z.text = "z"
		z.font_size = 72
		z.modulate = Color.WHITE
		z.pixel_size = 0.005
		z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		z.no_depth_test = true
		z.outline_size = 14
		z.outline_modulate = Color(0, 0, 0, 0.25)
		z.position = cell_pos(p.grid + p.cells[0]) + Vector3(0.8, 0.9, 0.2)
		board_root.add_child(z)
		var tw := z.create_tween().set_parallel()
		tw.tween_property(z, "position", z.position + Vector3(0.3, 0.6, -0.9), 1.6)
		tw.tween_property(z, "modulate:a", 0.0, 1.6)
		p.pop()
	var last := lvl == Levels.LEVELS.size() - 1
	win_text.text = ("Geschafft – alle %d Wiesen sind voller glücklicher Tiere!" % Levels.LEVELS.size()) if last \
		else "Level %d gelöst in %d Zügen." % [lvl + 1, moves]
	next_btn.text = "Nochmal von vorn" if last else "Nächstes Level"
	await get_tree().create_timer(1.3).timeout
	if won and lvl == my_lvl:
		win_panel.visible = true


# ---------- Eingabe ----------

func _ground(screen: Vector2, y := 0.2) -> Vector3:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	return o + d * ((y - o.y) / d.y)


func _pick(screen: Vector2):
	var best = null
	for p in pieces:
		var pt := _ground(screen, 0.25 * p.scale.x)
		var loc: Vector3 = (pt - p.position) / p.scale.x
		var c := Vector2i(floori(loc.x), floori(loc.z))
		if c in p.cells:
			return {"p": p, "grab": Vector2(loc.x, loc.z)}
		# in der Ablage etwas grosszügiger greifen
		if not p.placed and best == null:
			for q: Vector2i in p.cells:
				if Vector2(loc.x, loc.z).distance_to(Vector2(q) + Vector2(0.5, 0.5)) < 0.75:
					best = {"p": p, "grab": Vector2(q) + Vector2(0.5, 0.5)}
	return best


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touch = true
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if won or drag != null:
				return
			var hit = _pick(e.position)
			if hit == null:
				return
			drag = {"p": hit.p, "grab": hit.grab, "start": e.position, "pos": e.position, "moved": false, "target": null}
			_play("pick")
		elif drag != null:
			_release()
	elif e is InputEventMouseMotion and drag != null:
		drag.pos = e.position
		if not drag.moved and e.position.distance_to(drag.start) > 14.0:
			drag.moved = true
			var p = drag.p
			p.placed = false
			p.stop_move()
			var tw: Tween = p.create_tween()
			tw.tween_property(p, "scale", Vector3.ONE, 0.12)
			_refresh()


func _process(_delta: float) -> void:
	if drag == null or not drag.moved:
		return
	var p = drag.p
	var pt := _ground(drag.pos, 0.0)
	if touch:
		pt.z -= 0.7
	var s: float = p.scale.x
	p.position = Vector3(pt.x - drag.grab.x * s, LIFT, pt.z - drag.grab.y * s)
	var g := Vector2i(roundi(p.position.x + cols / 2.0), roundi(p.position.z + rows / 2.0))
	drag.target = g if fits(p, g) else null
	_ghost(p if drag.target != null else null, g)


func _ghost(p, g: Vector2i) -> void:
	for i in ghosts.size():
		var on: bool = p != null and i < p.cells.size()
		ghosts[i].visible = on
		if on:
			ghosts[i].position = cell_pos(g + p.cells[i]) + Vector3(0.5, 0.03, 0.5)


func _release() -> void:
	var d = drag
	var p = d.p
	drag = null
	_ghost(null, Vector2i.ZERO)
	if not d.moved:
		_tap(p, d.grab)
		return
	if d.target != null:
		p.placed = true
		p.grid = d.target
		p.move_to(cell_pos(p.grid), 1.0, 0.1)
		p.pop()
		moves += 1
		_play("place")
	else:
		p.move_to(p.home, tray_scale, 0.22)
		_play("back")
	_refresh()


func _tap(p, grab: Vector2) -> void:
	if not p.placed:
		p.turn()
		_play("tap")
		_layout()
		return
	# auf der Decke: um das angetippte Feld drehen, wenn es passt
	var c := Vector2i(clampi(floori(grab.x), 0, p.w - 1), clampi(floori(grab.y), 0, p.h - 1))
	var o: Vector2i = p.grid
	var ow: int = p.w
	var oh: int = p.h
	p.turn()
	var nc := Vector2i(oh - 1 - c.y, c.x)
	for t: Vector2i in [o + c - nc, o, o + Vector2i(ow - p.w, 0), o + Vector2i(0, oh - p.h), o + Vector2i(ow - p.w, oh - p.h)]:
		if fits(p, t):
			p.grid = t
			p.move_to(cell_pos(t), 1.0, 0.2)
			moves += 1
			_play("tap")
			_refresh()
			return
	# passt nicht: Drehung zurücknehmen
	for i in 3:
		p.turn(false)
	p.shake()
	_play("nope")


func _debug_solve() -> void:
	for p in pieces:
		while p.k != 0:
			p.turn(false)
		p.placed = true
		p.grid = p.sol_pos
		p.move_to(cell_pos(p.grid), 1.0, 0.0)
	_refresh()


func _debug_mouse(pos: Vector2, pressed = null) -> void:
	var e: InputEventMouse
	if pressed == null:
		e = InputEventMouseMotion.new()
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
	e.position = get_viewport().get_final_transform() * pos
	e.global_position = e.position
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


## Simuliert Antippen (Drehen) und Ziehen auf die Decke.
func _debug_selftest() -> void:
	await get_tree().create_timer(0.3).timeout
	var p = pieces[0]
	var grab := func(): return cam.unproject_position(p.position + Vector3(p.cells[0].x + 0.5, 0.25, p.cells[0].y + 0.5) * p.scale.x)
	var k0: int = p.k
	var a: Vector2 = grab.call()
	await _debug_mouse(a, true)
	await _debug_mouse(a, false)
	await get_tree().create_timer(0.4).timeout
	print("TEST tap-rotate ", "ok" if p.k == (k0 + 1) % 4 else "FAILED")
	var target := Vector2i(-1, -1)
	for y in rows:
		for x in cols:
			if target.x < 0 and fits(p, Vector2i(x, y)):
				target = Vector2i(x, y)
	a = grab.call()
	var b := cam.unproject_position(cell_pos(target + p.cells[0]) + Vector3(0.5, 0, 0.5))
	await _debug_mouse(a, true)
	for i in 9:
		await _debug_mouse(a.lerp(b, i / 8.0))
	await _debug_mouse(b, false)
	await get_tree().create_timer(0.4).timeout
	print("TEST drag-place ", "ok" if p.placed and p.grid == target else "FAILED placed=%s grid=%s target=%s" % [p.placed, p.grid, target])
