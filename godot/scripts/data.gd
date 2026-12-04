extends Node
## Game data (levels, animals, texts, scenery), loaded from res://data/*.json, plus small shared helpers.

var worlds: Array = []
var levels: Array = []          # all levels in order, each with "world" (index) and "no"
var letters := {}
var species := {}
var strings := {}
var scenes := {}
var tile_bg := {}
var tile_edge := {}
var lang := "en"
var font: Font
var _icons := {}
var _bodies := {}
var _tex := {}


func _ready() -> void:
	var w = _json("worlds")
	worlds = w.worlds; letters = w.letters; tile_bg = w.tileBg; tile_edge = w.tileEdge
	species = _json("species"); strings = _json("strings")
	var s = _json("scenes")
	scenes = s.scenes
	for wi in worlds.size():
		for i in worlds[wi].levels.size():
			var l: Dictionary = worlds[wi].levels[i].duplicate()
			l.world = wi; l.no = i
			levels.append(l)
	lang = Platform.save_data.lang
	if lang == "":
		lang = OS.get_locale_language()
	if not strings.has(lang):
		lang = "en"
	var fv := FontVariation.new()
	fv.base_font = load("res://fonts/Baloo2.ttf")
	fv.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("wght"): 750 }
	font = fv


func _json(n: String):
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % n))


## Text in the current language; {name} placeholders are filled from vars. Falls back to English.
func t(key: String, vars := {}) -> String:
	var s: String = strings[lang].get(key, strings.en.get(key, key))
	for k in vars:
		s = s.replace("{%s}" % k, str(vars[k]))
	return s


func mix(a: String, b: String, k: float) -> String:
	return "#" + Color(a).lerp(Color(b), k).to_html(false)


## The body of an animal as a texture: rounded cells joined into one shape, 2 px per unit (a cell is 100 units).
func body_texture(sp: String, cells: Array, margin := 0) -> Texture2D:
	var id := sp + str(cells) + str(margin)
	if _bodies.has(id):
		return _bodies[id]
	var S: Dictionary = species[sp]
	var w := 0; var h := 0
	for c in cells:
		w = max(w, c.x + 1); h = max(h, c.y + 1)
	var dist := _dist(cells)
	var all := ""; var fills := ""
	for i in cells.size():
		var sh := _shapes(cells, cells[i])
		all += sh
		fills += '<g fill="%s">%s</g>' % [S.dark if sp == "panda" and dist[i] % 2 == 1 else "url(#g)", sh]
	var W := w * 100 + 2 * margin; var H := h * 100 + 2 * margin
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%d %d %d %d">' % [W * 2, H * 2, -margin, -margin, W, H]
	svg += '<defs><linearGradient id="g" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="0" y2="%d"><stop offset="0" stop-color="%s"/><stop offset=".5" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>' % [h * 100, mix(S.body, "#ffffff", .3), S.body, mix(S.body, S.line, .2)]
	svg += '<g fill="%s" stroke="%s" stroke-width="9" stroke-linejoin="round">%s</g>%s</svg>' % [S.line, S.line, all, fills]
	var img := Image.new()
	img.load_svg_from_string(svg)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_bodies[id] = tex
	return tex


func _shapes(cells: Array, c: Vector2i) -> String:
	const M := 6; const R := 28; const S := 100 - 2 * M
	var X := c.x * 100; var Y := c.y * 100
	var has := func(dx: int, dy: int) -> bool: return cells.has(c + Vector2i(dx, dy))
	var s := '<rect x="%d" y="%d" width="%d" height="%d" rx="%d"/>' % [X + M, Y + M, S, S, R]
	var r: bool = has.call(1, 0); var l: bool = has.call(-1, 0); var d: bool = has.call(0, 1); var u: bool = has.call(0, -1)
	if r: s += '<rect x="%d" y="%d" width="50" height="%d"/>' % [X + 50, Y + M, S]
	if l: s += '<rect x="%d" y="%d" width="50" height="%d"/>' % [X, Y + M, S]
	if d: s += '<rect x="%d" y="%d" width="%d" height="50"/>' % [X + M, Y + 50, S]
	if u: s += '<rect x="%d" y="%d" width="%d" height="50"/>' % [X + M, Y, S]
	if r and d and has.call(1, 1): s += '<rect x="%d" y="%d" width="50" height="50"/>' % [X + 50, Y + 50]
	if l and d and has.call(-1, 1): s += '<rect x="%d" y="%d" width="50" height="50"/>' % [X, Y + 50]
	if r and u and has.call(1, -1): s += '<rect x="%d" y="%d" width="50" height="50"/>' % [X + 50, Y]
	if l and u and has.call(-1, -1): s += '<rect x="%d" y="%d" width="50" height="50"/>' % [X, Y]
	return s


## Steps from the head (cells[0]) to every cell, walking through the animal.
func _dist(cells: Array) -> Array:
	var dist := []
	dist.resize(cells.size()); dist.fill(-1)
	dist[0] = 0
	var q := [0]
	while q.size():
		var i: int = q.pop_front()
		for j in cells.size():
			if dist[j] < 0 and absi(cells[j].x - cells[i].x) + absi(cells[j].y - cells[i].y) == 1:
				dist[j] = dist[i] + 1
				q.append(j)
	return dist


## Loads a texture and keeps it. Textures used only inside a draw call would otherwise be freed before they reach the screen.
func tex(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path)
	return _tex[path]


func part(sp: String, what: String) -> Texture2D:
	return tex("res://art/animals/%s_%s.png" % [sp, what])


## A one-cell animal as a single picture, for buttons and lists. 150x150 units, the cell sits in the middle.
func icon(sp: String, mood := "awake") -> Texture2D:
	var id := sp + mood
	if not _icons.has(id):
		var img: Image = body_texture(sp, [Vector2i.ZERO], 25).get_image()
		img.clear_mipmaps()
		var face: Image = part(sp, "face_" + mood).get_image()
		face.decompress(); face.convert(img.get_format()); face.resize(img.get_width(), img.get_height(), Image.INTERPOLATE_LANCZOS)
		img.blend_rect(face, Rect2i(Vector2i.ZERO, face.get_size()), Vector2i.ZERO)
		img.generate_mipmaps()
		_icons[id] = ImageTexture.create_from_image(img)
	return _icons[id]
