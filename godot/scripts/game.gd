extends Node2D
## Snuggle Meadow – the whole game screen: blanket, tray, animals, wishes, win and level picker.
## Rules: every animal must lie on the blanket, and every wish must be met (see wish_ok).

const INK := Color("#4a3b35")
const CREAM := Color("#fff8ec")
const HEADER_H := 58.0

var lvl := 0
var L := {}                  # current level
var cols := 1
var rows := 1
var pieces: Array[Piece] = []
var won := false
var moves := 0
var cell := 60.0             # px per blanket cell
var tcell := 30.0            # px per cell in the tray
var board_pos := Vector2.ZERO
var tray_rect := Rect2()
var vp := Vector2.ZERO
var colw := 560.0
var drag = null              # { p, start, f, lift, moved, target }
var touch := false
var ghost = null             # Vector2i where the dragged animal would land

var scenery := Node2D.new()
var board := Node2D.new()
var piece_layer := Node2D.new()
var over := Node2D.new()     # badges, hearts
var ui := Control.new()
var header: PanelContainer
var lvl_label: Label
var hint: Label
var chips: Array = []
var chips_bottom := 0.0
var win_ov: Control
var menu: Control
var title_label: Label
var lvl_ov: Control


func _ready() -> void:
	scenery.set_script(load("res://scripts/scenery.gd"))
	for n in [scenery, board, piece_layer, over]:
		add_child(n)
	board.draw.connect(_draw_board)
	over.draw.connect(_draw_over)
	var layer := CanvasLayer.new()
	add_child(layer); layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = Data.font; th.default_font_size = 15
	th.set_color("font_color", "Label", INK)
	ui.theme = th
	_on_resize()
	_build_header()
	hint = Label.new()
	hint.add_theme_font_size_override("font_size", 14); hint.add_theme_color_override("font_color", Color("#3f7339"))
	hint.add_theme_stylebox_override("normal", _sb(Color(1, 1, 1, .55), 99, 14, 3))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_constant_override("line_spacing", -4)
	ui.add_child(hint)
	get_viewport().size_changed.connect(_on_resize)
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("selftest"):
		_selftest(); return
	if not args.has("level"):
		show_menu()
		if args.has("shot"):
			await get_tree().create_timer(1.5).timeout
			get_viewport().get_texture().get_image().save_png(args.shot)
			get_tree().quit()
		return
	load_level(int(args.level) % Data.levels.size())
	if args.has("solve"): solve()
	if args.has("playtest"):   # drags the first animal to its home, taps it, drags it back out
		var p := pieces[0]
		for i in 4:
			if p.cells == p.sol_cells: break
			_down(p.position + Vector2(.5, .5) * p.unit + Vector2(p.cells[0]) * p.unit); _up()
		var grab := p.position + (Vector2(p.cells[0]) + Vector2(.5, .5)) * p.unit
		_down(grab); _move(grab + Vector2(20, 0)); _move(board_pos + (Vector2(p.sol_pos) + Vector2(p.cells[0]) + Vector2(.5, .5)) * cell); _up()
		print("playtest placed ", p.pos, " want ", p.sol_pos, " mood ", p.mood, " moves ", moves)
		_down(p.position + (Vector2(p.cells[0]) + Vector2(.5, .5)) * cell); _up()
		print("after tap pos ", p.pos, " cells ", p.cells)
	if args.has("levels"): _show_levels()
	if args.has("shot"):
		await get_tree().create_timer(float(args.get("wait", "1.5"))).timeout
		get_viewport().get_texture().get_image().save_png(args.shot)
		get_tree().quit()


func _narrow() -> bool:
	return get_window().size.x / get_window().content_scale_factor <= 600


func _on_resize() -> void:
	var win := get_window()
	var s := 1.0
	if OS.has_feature("mobile"):
		s = clampf(DisplayServer.screen_get_dpi() / 160.0, 1.0, 4.0)
	if win.content_scale_size != win.size or win.content_scale_factor != s:
		win.content_scale_size = win.size; win.content_scale_factor = s
	if menu: show_menu()
	elif L.size(): layout()


# ---------------------------------------------------------------- level

func load_level(n: int) -> void:
	vp = get_viewport_rect().size; colw = minf(vp.x, 560.0)
	lvl = n; L = Data.levels[n]; won = false; moves = 0; drag = null; ghost = null
	if menu: menu.queue_free(); menu = null
	for node in [board, piece_layer, over, header, hint]: node.visible = true
	Platform.save_data.lvl = n; Platform.save()
	rows = L.grid.size(); cols = L.grid[0].length()
	if win_ov: win_ov.queue_free(); win_ov = null
	if lvl_ov: lvl_ov.queue_free(); lvl_ov = null
	var W: Dictionary = Data.worlds[L.world]
	lvl_label.text = Data.t("level", { "world": Data.t("world_" + W.key), "n": L.no + 1, "total": W.levels.size() })
	hint.text = Data.t(L.get("hint", "hintDefault"))
	for p in pieces: p.queue_free()
	pieces.clear()
	for n2 in over.get_children(): n2.queue_free()
	var by := {}
	for y in rows:
		for x in cols:
			var ch: String = L.grid[y][x]
			if ch == "#": continue
			var k := ch.to_lower()
			if not by.has(k): by[k] = { "cells": [], "head": null }
			if ch != k: by[k].head = Vector2i(x, y)
			else: by[k].cells.append(Vector2i(x, y))
	var keys := by.keys()
	keys.shuffle()
	for k in keys:
		var p := Piece.new()
		p.setup(k, L.get("map", {}).get(k, Data.letters.get(k, "")), [by[k].head] + by[k].cells)
		for i in randi() % 4: p.rot()
		pieces.append(p); piece_layer.add_child(p)
	refresh(); layout()


func is_hole(x: int, y: int) -> bool: return L.grid[y][x] == "#"
func tile_at(c: Vector2i) -> String: return L.tiles[c.y][c.x]


func occ(except: Piece = null) -> Dictionary:
	var m := {}
	for p in pieces:
		if p.pos != null and p != except:
			for c in p.cells: m[c + p.pos] = p
	return m


func fits(p: Piece, o: Vector2i) -> bool:
	var m := occ(p)
	for c in p.cells:
		var a: Vector2i = c + o
		if a.x < 0 or a.y < 0 or a.x >= cols or a.y >= rows or is_hole(a.x, a.y) or m.has(a): return false
	return true


## The wish of this animal in this level, or null if what it wishes for is not around.
func wish_of(p: Piece):
	var w = Data.species[p.sp].get("wish")
	if w == null: return null
	if w.t in ["near", "notNear"] and not pieces.any(func(o): return o.sp == w.v): return null
	if w.t in ["headOn", "avoid"] and not L.tiles.any(func(r): return w.v in r): return null
	return w


func wish_ok(p: Piece, m: Dictionary) -> bool:
	var w = wish_of(p)
	if w == null or p.pos == null: return true
	var cs: Array = p.cells.map(func(c): return c + p.pos)
	if w.t == "headOn": return tile_at(cs[0]) == w.v
	if w.t == "avoid": return cs.all(func(c): return tile_at(c) != w.v)
	var near := false
	for c in cs:
		for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var o = m.get(c + d)
			if o != null and o != p and o.sp == w.v: near = true
	return near if w.t == "near" else not near


func refresh() -> void:
	var m := occ()
	var all_ok := true
	for p in pieces:
		var ok := wish_ok(p, m)
		var mood := "awake" if p.pos == null else ("happy" if ok else "grumpy")
		if p.pos == null or not ok: all_ok = false
		if mood != p.mood:
			p.mood = mood; p.redraw()
	_build_chips(m)
	board.queue_redraw(); over.queue_redraw()
	if all_ok and not won: win()


func solve() -> void:
	for p in pieces:
		for i in 4:
			if p.cells == p.sol_cells: break
			p.rot()
		p.pos = p.sol_pos; p.mood = ""
	refresh(); _place_pieces()


func _selftest() -> void:
	Platform.read_only = true
	var bad := 0
	for i in Data.levels.size():
		load_level(i)
		var free := pieces.all(func(p): return p.sp != "" and Data.species.has(p.sp))
		solve()
		if not won or not free: bad += 1
		print(i + 1, " ", "ok" if won and free else "FAILED", " ", pieces.size())
	print("selftest: ", Data.levels.size() - bad, "/", Data.levels.size())
	get_tree().quit(1 if bad else 0)


func win() -> void:
	won = true
	if not lvl in Platform.save_data.solved: Platform.save_data.solved.append(lvl)
	Platform.save()
	await get_tree().create_timer(1.3).timeout
	if won and win_ov == null: _show_win()


# ---------------------------------------------------------------- layout

func layout() -> void:
	vp = get_viewport_rect().size
	colw = minf(vp.x, 560.0)
	var x0 := (vp.x - colw) / 2 + 8
	header.position = Vector2(x0, 8); header.size = Vector2(colw - 16, HEADER_H)
	_place_chips()
	var tray_h := maxf(120.0, vp.y * .27)
	tray_rect = Rect2(x0, vp.y - tray_h - 10, colw - 16, tray_h)
	var top := chips_bottom + 8; var bottom := tray_rect.position.y - 44      # room for the hint
	cell = clampf(floorf(minf((colw - 46) / cols, minf((bottom - top - 34) / rows, 92.0))), 24.0, 92.0)
	var size := Vector2(cols, rows) * cell
	board_pos = Vector2((vp.x - size.x) / 2, top + 12 + maxf(0.0, (bottom - top - 34 - size.y) / 2))
	# break the hint into lines by hand, so the pill is exactly as big as its text
	var lines := [""]
	for word in Data.t(L.get("hint", "hintDefault")).split(" "):
		var longer: String = (lines[-1] + " " + word).strip_edges()
		if lines[-1] != "" and Data.font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > colw - 70: lines.append(word)
		else: lines[-1] = longer
	hint.text = "\n".join(lines)
	hint.reset_size()
	hint.position = Vector2((vp.x - hint.size.x) / 2, minf(board_pos.y + size.y + 22, tray_rect.position.y - hint.size.y - 6))
	tcell = roundf(cell * .6)
	while tcell > 14 and not _tray_flow(true): tcell -= 1
	scenery.call("build", Data.worlds[L.world].key, vp)
	_place_pieces()
	board.queue_redraw(); over.queue_redraw()


## Lines the waiting animals up in the tray. Returns false if they do not fit at the current size.
func _tray_flow(everyone := false) -> bool:
	var items := pieces.filter(func(p): return everyone or p.pos == null)
	var maxw := tray_rect.size.x - 20
	var lines := [[]]; var x := 0.0
	for p in items:
		var pw: float = p.w * tcell + 16
		if x + pw > maxw and lines[-1].size(): lines.append([]); x = 0.0
		lines[-1].append(p); x += pw
	var hs: Array = lines.map(func(l): return l.reduce(func(a, p): return maxf(a, p.h * tcell + 14), 0.0))
	var total: float = hs.reduce(func(a, b): return a + b, 0.0)
	var y := tray_rect.position.y + (tray_rect.size.y - total) / 2
	for i in lines.size():
		var lw: float = lines[i].reduce(func(a, p): return a + p.w * tcell + 16, 0.0)
		x = tray_rect.position.x + (tray_rect.size.x - lw) / 2
		for p in lines[i]:
			p.slot = Vector2(x + 8, y + (hs[i] - p.h * tcell) / 2)
			x += p.w * tcell + 16
		y += hs[i]
	return total <= tray_rect.size.y - 16


func _place_pieces() -> void:
	_tray_flow()
	for p in pieces:
		if drag and drag.p == p and drag.moved: continue
		if p.pos != null:
			p.set_unit(cell); p.position = board_pos + Vector2(p.pos) * cell
		else:
			p.set_unit(tcell); p.position = p.slot


# ---------------------------------------------------------------- input

func _unhandled_input(e: InputEvent) -> void:
	if menu: return
	if e is InputEventScreenTouch: touch = true
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: _down(e.position)
		else: _up()
	elif e is InputEventMouseMotion and drag:
		_move(e.position)


func _down(at: Vector2) -> void:
	if won or drag: return
	var kids := piece_layer.get_children()
	kids.reverse()
	for p: Piece in kids:
		if p.hit(at):
			drag = { "p": p, "start": at, "f": (at - p.position) / p.unit, "lift": cell * .55 if touch else 0.0, "moved": false, "target": null }
			return


func _move(at: Vector2) -> void:
	var p: Piece = drag.p
	if not drag.moved:
		if at.distance_to(drag.start) < 8: return
		drag.moved = true; p.pos = null
		piece_layer.move_child(p, -1); p.set_unit(cell)
		refresh()
	p.position = at - drag.f * cell - Vector2(0, drag.lift)
	var g := Vector2i(((p.position - board_pos) / cell).round())
	drag.target = g if fits(p, g) else null
	if ghost != drag.target:
		ghost = drag.target; board.queue_redraw()


func _up() -> void:
	if not drag: return
	var d = drag; var p: Piece = d.p
	drag = null; ghost = null
	if not d.moved:
		_tap(p, d); return
	if d.target != null:
		p.pos = d.target; moves += 1
	refresh(); _place_pieces()
	if p.pos != null:
		p.pop()
		if p.mood == "happy": _hearts(p)


## Tap = quarter turn. On the blanket the animal turns around the tapped cell, if there is room.
func _tap(p: Piece, d: Dictionary) -> void:
	if p.pos == null:
		p.rot(); p.redraw(); _place_pieces(); return
	var old := p.cells.duplicate(); var ow := p.w; var oh := p.h
	var c := Vector2i(mini(p.w - 1, int(d.f.x)), mini(p.h - 1, int(d.f.y)))
	var o: Vector2i = p.pos
	p.rot()
	var n := Vector2i(oh - 1 - c.y, c.x)
	for t in [o + c - n, o, o + Vector2i(ow - p.w, 0), o + Vector2i(0, oh - p.h), o + Vector2i(ow - p.w, oh - p.h)]:
		if fits(p, t):
			p.pos = t; p.mood = ""; moves += 1
			refresh(); _place_pieces(); p.pop()
			return
	p.cells = old; p._dims(); p.pop(true)


func _hearts(p: Piece) -> void:
	var at := p.position + (Vector2(p.cells[0]) + Vector2(.5, .2)) * cell
	for i in 4:
		var h := Polygon2D.new()
		var pts := PackedVector2Array()
		for k in 24:
			var a := k * TAU / 24
			pts.append(Vector2(16 * pow(sin(a), 3), -(13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a))) * cell * .012)
		h.polygon = pts; h.color = Color("#ff6f8e"); h.position = at
		over.add_child(h)
		var tw := h.create_tween().set_parallel()
		tw.tween_property(h, "position", at + Vector2((i - 1.5) * cell * .3, -cell * .9), 1.0).set_delay(i * .07).set_ease(Tween.EASE_OUT)
		tw.tween_property(h, "modulate:a", 0.0, .5).set_delay(.6 + i * .07)
		tw.chain().tween_callback(h.queue_free)


# ---------------------------------------------------------------- drawing

func _rr(ci: CanvasItem, r: Rect2, col: Color, rad: float, bw := 0.0, bcol := Color.WHITE) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col; sb.set_corner_radius_all(int(rad)); sb.set_border_width_all(int(bw)); sb.border_color = bcol
	ci.draw_style_box(sb, r)


func _draw_board() -> void:
	if L.is_empty(): return
	var W: Dictionary = Data.worlds[L.world]
	var T: Dictionary = W.theme
	var size := Vector2(cols, rows) * cell
	var frame := Rect2(board_pos - Vector2(11, 11), size + Vector2(22, 22))
	var small := vp.x <= 600
	if W.key == "pets":      # rug
		var r := frame.grow_individual(10, 10, 10, 14) if small else frame.grow_individual(34, 30, 34, 34)
		_rr(board, r.grow(14 if not small else 9), Color("#7cc3b8"), 52)
		_rr(board, r.grow(10 if not small else 6), Color("#9fd8cf"), 50)
		_rr(board, r, Color("#9fd8cf"), 44, 5 if not small else 3, Color("#f6fffb"))
	elif W.key == "lake":    # raft
		var r := frame.grow_individual(14, 14, 14, 20) if small else frame.grow_individual(30, 26, 30, 32)
		_rr(board, Rect2(r.position + Vector2(8, 14), r.size), Color(.12, .37, .56, .25), 18)
		_rr(board, r.grow(6), Color(1, 1, 1, .5), 20)
		_rr(board, r, Color("#e9c595"), 16, 5, Color("#a9744f"))
		for i in range(1, int(r.size.x / 32)):
			board.draw_rect(Rect2(r.position.x + i * 32, r.position.y + 5, 2, r.size.y - 10), Color("#cfa272"))
	_rr(board, Rect2(frame.position + Vector2(0, 6), frame.size), Color(T.fs), 26)
	_rr(board, frame, Color(T.f1).lerp(Color(T.f2), .5), 26)
	_rr(board, frame.grow(-4), Color(0, 0, 0, 0), 21, 2, Color(1, 1, 1, .8))
	for y in rows:
		for x in cols:
			var r := Rect2(board_pos + Vector2(x, y) * cell, Vector2(cell, cell))
			if is_hole(x, y):
				board.draw_texture_rect(Data.tex("res://art/tiles/bush.png"), r, false); continue
			board.draw_rect(r, Color(T.c if x % 2 and y % 2 else (T.b if (x + y) % 2 else T.a)))
			board.draw_circle(r.get_center(), cell * .03, Color(T.dot, .28), true, -1, true)
			var t := tile_at(Vector2i(x, y))
			if Data.tile_bg.has(t):
				_rr(board, r.grow(-cell * .06), Color(Data.tile_bg[t]), cell * .24, maxf(2, cell * .03), Color(Data.tile_edge[t]))
				board.draw_texture_rect(Data.tex("res://art/tiles/%s.png" % t), r, false)
	for i in range(1, cols): board.draw_line(board_pos + Vector2(i * cell, 0), board_pos + Vector2(i * cell, size.y), Color(1, 1, 1, .75), 2)
	for i in range(1, rows): board.draw_line(board_pos + Vector2(0, i * cell), board_pos + Vector2(size.x, i * cell), Color(1, 1, 1, .75), 2)
	if ghost != null and drag:
		for c in drag.p.cells:
			_rr(board, Rect2(board_pos + Vector2(c + ghost) * cell, Vector2(cell, cell)).grow(-3), Color("#8fe07a99"), cell * .26, 3, Color.WHITE)
	# tray
	_rr(board, Rect2(tray_rect.position + Vector2(0, 5), tray_rect.size), Color("#e2c49c"), 28)
	_rr(board, tray_rect, Color("#fff5df"), 28, 3, Color("#f3d9b0"))


## Small reminders on top of the animals: which tile is underneath.
func _draw_over() -> void:
	if L.is_empty(): return
	var m := occ()
	for c: Vector2i in m:
		var t := tile_at(c)
		if not Data.tile_bg.has(t): continue
		var r := Rect2(board_pos + (Vector2(c) + Vector2(.72, .03)) * cell, Vector2(cell, cell) * .26)
		over.draw_circle(r.get_center(), r.size.x / 2, Color(1, 1, 1, .87))
		over.draw_texture_rect(Data.tex("res://art/tiles/%s.png" % t), r, false)


# ---------------------------------------------------------------- interface

func _sb(col: Color, rad: int, mx := 0, my := 0, shadow := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col; sb.set_corner_radius_all(rad)
	sb.content_margin_left = mx; sb.content_margin_right = mx; sb.content_margin_top = my; sb.content_margin_bottom = my
	if shadow.a > 0:
		sb.shadow_color = shadow; sb.shadow_size = 1; sb.shadow_offset = Vector2(0, 3)
	return sb


func _label(text: String, size: int, col := INK) -> Label:
	var l := Label.new()
	l.text = text; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	return l


func _picture(tex: Texture2D, px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex; t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px); t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _button(text: String, bg := Color.WHITE, shadow := Color("#e2c49c")) -> Button:
	var b := Button.new()
	b.text = text; b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, _sb(bg.darkened(.06) if st == "pressed" else bg, 14, 16, 6, shadow))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, INK)
	return b


func _build_header() -> void:
	header = PanelContainer.new()
	header.add_theme_stylebox_override("panel", _sb(Color("#fff8ecdb"), 30, 8, 5, Color(0, 0, 0, .12)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8 if not _narrow() else 5)
	header.add_child(row); ui.add_child(header)
	var small := _narrow()
	row.add_child(_picture(Data.icon("bunny"), 38 if small else 48))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", -8)
	title_label = _label(Data.t("title"), 17 if small else 21, Color("#3d7a3a"))
	col.add_child(title_label)
	lvl_label = _label("", 13, Color("#5a8f4f"))
	col.add_child(lvl_label); row.add_child(col)
	row.add_child(_round_button(_icon_home, show_menu))
	row.add_child(_round_button(_icon_restart, func(): load_level(lvl)))
	row.add_child(_round_button(_icon_grid, _show_levels))


func _round_button(icon: Callable, action: Callable) -> Button:
	var b := _button("")
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, _sb(CREAM if st != "pressed" else CREAM.darkened(.06), 23, 0, 0, Color(0, 0, 0, .12)))
	b.clip_text = true
	var d := 46 if not _narrow() else 38
	b.custom_minimum_size = Vector2(d, d); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.draw.connect(icon.bind(b)); b.pressed.connect(action)
	return b


func _icon_restart(b: Button) -> void:
	var c := b.size / 2; var col := Color("#7a5a48")
	b.draw_arc(c, 9, deg_to_rad(-60), deg_to_rad(230), 24, col, 3, true)
	var tip := c + Vector2.from_angle(deg_to_rad(-60)) * 9
	b.draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, -3), tip + Vector2(3, -6), tip + Vector2(1, 5)]), col)


func _icon_home(b: Button) -> void:
	var c := b.size / 2; var col := Color("#7a5a48")
	b.draw_colored_polygon(PackedVector2Array([c + Vector2(-12, -1), c + Vector2(0, -12), c + Vector2(12, -1)]), col)
	_rr(b, Rect2(c + Vector2(-8, -2), Vector2(16, 12)), col, 3)
	_rr(b, Rect2(c + Vector2(-2.5, 3), Vector2(5, 7)), CREAM, 2)


func _icon_grid(b: Button) -> void:
	for i in 4:
		_rr(b, Rect2(b.size / 2 + Vector2(-10 + (i % 2) * 11, -10 + (i / 2) * 11), Vector2(9, 9)), Color("#7a5a48"), 3)


func _build_chips(m: Dictionary) -> void:
	for c in chips: c.queue_free()
	chips.clear()
	var seen := {}
	for p in pieces:
		var w = wish_of(p)
		if w == null or seen.has(p.sp): continue
		seen[p.sp] = true
		var mine := pieces.filter(func(o): return o.sp == p.sp)
		var placed := mine.filter(func(o): return o.pos != null)
		var bad := placed.any(func(o): return not wish_ok(o, m))
		var ok := not bad and placed.size() == mine.size()
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", _sb(Color("#ffd6cf") if bad else (Color("#d9f5c6") if ok else CREAM), 99, 6, 1, Color(0, 0, 0, .08)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		chip.add_child(row)
		row.add_child(_picture(Data.icon(p.sp, "grumpy" if bad else "awake"), 30))
		row.add_child(_label(Data.t("wish_" + p.sp), 13))
		if Data.tile_bg.has(w.v): row.add_child(_picture(Data.tex("res://art/tiles/%s.png" % w.v), 20))
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(chip); chips.append(chip)
	_place_chips()


func _place_chips() -> void:
	var y := 8 + HEADER_H + 8
	var maxw := colw - 16
	var lines := [[]]; var x := 0.0
	for c in chips:
		c.reset_size()
		if x + c.size.x > maxw and lines[-1].size():
			lines.append([]); x = 0.0
		lines[-1].append(c); x += c.size.x + 6
	for line in lines:
		if line.is_empty(): continue
		var lw: float = line.reduce(func(a, c): return a + c.size.x + 6, -6.0)
		var cx := (vp.x - lw) / 2
		for c in line:
			c.position = Vector2(cx, y); cx += c.size.x + 6
		y += 36
	chips_bottom = y


func _overlay() -> VBoxContainer:
	var ov := Control.new()
	var dim := ColorRect.new()
	dim.color = Color(.23, .16, .08, .45)
	var center := CenterContainer.new()
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _sb(CREAM, 28, 22, 18, Color(0, 0, 0, .2)))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10); box.alignment = BoxContainer.ALIGNMENT_CENTER
	ov.add_child(dim); ov.add_child(center); center.add_child(card); card.add_child(box)
	ui.add_child(ov)
	for c in [ov, dim, center]: c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.set_meta("ov", ov)
	return box


# ---------------------------------------------------------------- main menu

func show_menu() -> void:
	if menu: menu.queue_free()
	if lvl_ov: lvl_ov.queue_free(); lvl_ov = null
	if win_ov: win_ov.queue_free(); win_ov = null
	for c in chips: c.queue_free()
	chips.clear()
	for node in [board, piece_layer, over, header, hint]: node.visible = false
	vp = get_viewport_rect().size; colw = minf(vp.x, 560.0)
	scenery.call("build", "pets", vp)
	menu = Control.new()
	ui.add_child(menu); ui.move_child(menu, 0)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	menu.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	var sb := _sb(Color("#fff8ecf2"), 44, 34 if vp.x > 600 else 16, 26, Color(.3, .18, .06, .22))
	sb.set_border_width_all(6); sb.border_color = Color("#9fd8cf"); sb.shadow_size = 10; sb.shadow_offset = Vector2(0, 8)
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	# sleepy friends on top
	var pets := HBoxContainer.new()
	pets.alignment = BoxContainer.ALIGNMENT_CENTER; pets.add_theme_constant_override("separation", -6)
	var px := minf(86, (vp.x - 110) / 5)
	var friends := ["cat", "fox", "bunny", "duck", "panda"]
	for i in friends.size():
		var pic := _picture(Data.icon(friends[i], "happy" if i % 2 else "awake"), px)
		pets.add_child(pic)
		pic.pivot_offset = Vector2(px, px) / 2
		var tw := pic.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		tw.tween_property(pic, "scale", Vector2(1.06, .96), .9 + i * .13).set_delay(i * .1)
		tw.tween_property(pic, "scale", Vector2.ONE, .9 + i * .13)
	box.add_child(pets)
	var title := _label(Data.t("title"), int(minf(54, (vp.x - 100) / 7.4)), Color("#3d7a3a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", 12); title.add_theme_color_override("font_outline_color", Color.WHITE)
	title.add_theme_color_override("font_shadow_color", Color(.24, .48, .23, .25)); title.add_theme_constant_override("shadow_offset_y", 5); title.add_theme_constant_override("shadow_outline_size", 12)
	box.add_child(title)
	var tag := _label(Data.t("tagline"), 15, Color("#7a5a48"))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tag)
	box.add_child(Control.new())
	var solved: int = Platform.save_data.solved.size()
	var started: bool = solved > 0 or int(Platform.save_data.lvl) > 0
	var play := _menu_button(Data.t("cont" if started else "play"), Color("#ff8f7a"), Color("#d96d5a"), Color.WHITE, 24)
	play.pressed.connect(func(): load_level(int(Platform.save_data.lvl) % Data.levels.size()))
	box.add_child(play)
	var lv := _menu_button(Data.t("levels"), Color("#9fd8cf"), Color("#6fb6a8"), Color("#2f5f57"), 19)
	lv.pressed.connect(_show_levels)
	box.add_child(lv)
	var lg := _menu_button(Data.t("language"), Color.WHITE, Color("#e2c49c"), INK, 16)
	lg.pressed.connect(func():
		var all := Data.strings.keys()
		Data.lang = all[(all.find(Data.lang) + 1) % all.size()]
		Platform.save_data.lang = Data.lang; Platform.save()
		title_label.text = Data.t("title")
		show_menu())
	box.add_child(lg)
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		var q := _menu_button(Data.t("quit"), Color.WHITE, Color("#e2c49c"), INK, 16)
		q.pressed.connect(func(): get_tree().quit())
		box.add_child(q)
	var prog := _label(Data.t("progress", { "n": solved, "total": Data.levels.size() }), 13, Color("#a08670"))
	prog.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(prog)


func _menu_button(text: String, bg: Color, shadow: Color, fg: Color, size: int) -> Button:
	var b := _button(text, bg, shadow)
	for st in ["normal", "hover", "pressed"]:
		var sb := _sb(bg.lightened(.08) if st == "hover" else (bg.darkened(.06) if st == "pressed" else bg), 22, 26, 8 if size > 20 else 5, shadow)
		sb.shadow_offset = Vector2(0, 5 if st != "pressed" else 2)
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(c, fg)
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size.x = minf(280, vp.x - 150)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return b


func _show_win() -> void:
	var box := _overlay()
	win_ov = box.get_meta("ov")
	var W: Dictionary = Data.worlds[L.world]
	var last := lvl == Data.levels.size() - 1; var end_w: bool = L.no == W.levels.size() - 1
	var pets := HBoxContainer.new()
	pets.alignment = BoxContainer.ALIGNMENT_CENTER
	var kinds := {}
	for p in pieces: kinds[p.sp] = true
	var ks := kinds.keys(); ks.shuffle()
	for k in ks.slice(0, 3): pets.add_child(_picture(Data.icon(k, "happy"), 78))
	box.add_child(pets)
	var title := _label(Data.t("winTitle"), 24, Color("#3d7a3a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; box.add_child(title)
	var txt := _label(Data.t("winAll") if last else Data.t("winWorld" if end_w else "winLevel", { "world": Data.t("world_" + W.key), "moves": moves }), 15)
	txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.custom_minimum_size.x = minf(300, vp.x - 80); box.add_child(txt)
	var b := _button(Data.t("again" if last else ("nextWorld" if end_w else "next")), Color("#ff8f7a"), Color("#d96d5a"))
	for c in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_font_size_override("font_size", 18); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func(): load_level((lvl + 1) % Data.levels.size()))
	box.add_child(b)


func _show_levels() -> void:
	if lvl_ov: return
	var box := _overlay()
	lvl_ov = box.get_meta("ov")
	var title := _label(Data.t("levels"), 22, Color("#3d7a3a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; box.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list); box.add_child(scroll)
	var i := 0
	for W in Data.worlds:
		var head := HBoxContainer.new()
		head.add_child(_picture(Data.icon(W.icon), 38)); head.add_child(_label(Data.t("world_" + W.key), 18, Color("#7a5a48")))
		list.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 5; grid.add_theme_constant_override("h_separation", 6); grid.add_theme_constant_override("v_separation", 8)
		list.add_child(grid)
		for n in W.levels.size():
			var k := i; i += 1
			var done: bool = k in Platform.save_data.solved
			var b := _button(str(n + 1), Color("#ffd9cf") if k == lvl else (Color("#d9f5c6") if done else Color.WHITE), Color("#a9d48e") if done else Color("#e2c49c"))
			b.custom_minimum_size = Vector2(minf(52, (vp.x - 110) / 5), 40); b.add_theme_font_size_override("font_size", 17)
			b.disabled = not Platform.is_world_unlocked(W.key)
			b.pressed.connect(func(): load_level(k))
			grid.add_child(b)
	scroll.custom_minimum_size = Vector2(list.get_combined_minimum_size().x + 14, minf(vp.y * .62, list.get_combined_minimum_size().y + 8))
	var close := _button(Data.t("close"))
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): lvl_ov.queue_free(); lvl_ov = null)
	box.add_child(close)
