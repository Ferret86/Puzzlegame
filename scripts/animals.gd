extends RefCounted
## Baut die Tiere als weiche 3D-Figuren aus Code:
## ein gepolsterter Körper in Form der belegten Felder plus Kopf, Ohren, Pfoten, Schwanz.
## Ein Feld ist 1x1 Einheiten gross, Feld (x, y) liegt bei x..x+1 / z..z+1.

const H := 0.38      # Körperhöhe
const M := 0.05      # Abstand zum Feldrand
const R := 0.30      # Eckenradius
const RP := 0.34     # Breite der Rundung nach oben
const N := 14        # Unterteilungen pro Feld
const INK := Color("2f2630")
const HEAD := Vector3(0.44, 0.34, 0.41)   # Halbachsen des Kopfes
const HEAD_Y := 0.33

const SPECIES := {
	"katze": {"name": "Katze", "body": Color("b9b4cc"), "light": Color("efecf7"), "dark": Color("8f89aa"),
		"wish": {"t": "head_on", "v": "s", "text": "Kopf in die Sonne"}},
	"frosch": {"name": "Frosch", "body": Color("86cf6e"), "light": Color("c9efb0"), "dark": Color("4f9d4a"),
		"wish": {"t": "head_on", "v": "w", "text": "Kopf in die Pfütze"}},
	"fuchs": {"name": "Fuchs", "body": Color("f28c3a"), "light": Color("fff3e6"), "dark": Color("5a3320"),
		"wish": {"t": "head_on", "v": "k", "text": "Kopf aufs Kissen"}},
	"pinguin": {"name": "Pinguin", "body": Color("46557e"), "light": Color("ffffff"), "dark": Color("262f4d"), "paw": Color("ffa63d"),
		"wish": {"t": "avoid", "v": "s", "text": "Keine Sonne!"}},
	"hase": {"name": "Hase", "body": Color("f7efe4"), "light": Color("ffffff"), "dark": Color("f9bccb"),
		"wish": {"t": "not_near", "v": "igel", "text": "Nicht neben den Igel"}},
	"kueken": {"name": "Küken", "body": Color("ffdc5e"), "light": Color("fff3b8"), "dark": Color("c79a1e"), "paw": Color("ffa63d"),
		"wish": {"t": "near", "v": "hase", "text": "Neben den Hasen"}},
	"igel": {"name": "Igel", "body": Color("8d6748"), "light": Color("f0d6b5"), "dark": Color("5f432e")},
	"dackel": {"name": "Dackel", "body": Color("bf7a45"), "light": Color("e6b88a"), "dark": Color("8f5429")},
	"panda": {"name": "Panda", "body": Color("fbfaf6"), "light": Color("35323b"), "dark": Color("35323b"), "paw": Color("35323b")},
	"schwein": {"name": "Schwein", "body": Color("f9b9c8"), "light": Color("ffdbe4"), "dark": Color("f48fab")},
}

static var _mats := {}
static var _sphere: SphereMesh
static var _vcol_mat: StandardMaterial3D


static func mat(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.8
		m.metallic_specular = 0.25
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats[key] = m
	return _mats[key]


static func ball(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 0.5
		_sphere.height = 1.0
		_sphere.radial_segments = 28
		_sphere.rings = 14
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere
	mi.position = pos
	mi.scale = size
	mi.material_override = mat(color)
	parent.add_child(mi)
	return mi


## Kapsel entlang der X-Achse, um `yaw` gedreht.
static func bar(parent: Node3D, pos: Vector3, length: float, radius: float, color: Color, yaw := 0.0) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = max(length, radius * 2.0)
	m.radial_segments = 12
	m.rings = 4
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = Vector3(0, yaw, PI / 2)
	mi.material_override = mat(color)
	parent.add_child(mi)
	return mi


static func cone(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 16
	m.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat(color)
	parent.add_child(mi)
	return mi


static func surf(x: float, z: float) -> Vector3:
	var t := 1.0 - pow(x / HEAD.x, 2) - pow(z / HEAD.z, 2)
	return Vector3(x, HEAD.y * sqrt(max(t, 0.0)), z)


## Setzt ein flaches Ellipsoid auf die Kopfoberfläche, ausgerichtet an der Flächennormale.
static func stick(head: Node3D, x: float, z: float, size: Vector3, color: Color, lift := 0.0, yaw := 0.0) -> MeshInstance3D:
	var p := surf(x, z)
	var n := Vector3(p.x / (HEAD.x * HEAD.x), p.y / (HEAD.y * HEAD.y), p.z / (HEAD.z * HEAD.z)).normalized()
	var xa := (Vector3.RIGHT - n * n.dot(Vector3.RIGHT)).normalized().rotated(n, yaw)
	var za := xa.cross(n)
	var mi := ball(head, p + n * lift, Vector3.ONE, color)
	mi.basis = Basis(xa * size.x, n * size.y, za * size.z)
	return mi


# ---------- Körper ----------

static func _dist(p: Vector2, cs: Dictionary) -> float:
	var c := Vector2i(floori(p.x), floori(p.y))
	if not cs.has(c):
		var best := 99.0
		for o: Vector2i in cs:
			var dx: float = max(max(o.x - p.x, p.x - o.x - 1.0), 0.0)
			var dy: float = max(max(o.y - p.y, p.y - o.y - 1.0), 0.0)
			best = min(best, Vector2(dx, dy).length())
		return -best - M
	var fx := p.x - c.x
	var fy := p.y - c.y
	var l := cs.has(c + Vector2i(-1, 0))
	var r := cs.has(c + Vector2i(1, 0))
	var u := cs.has(c + Vector2i(0, -1))
	var d := cs.has(c + Vector2i(0, 1))
	var dx: float = min(fx + (1.0 if l else 0.0), 1.0 - fx + (1.0 if r else 0.0))
	var dy: float = min(fy + (1.0 if u else 0.0), 1.0 - fy + (1.0 if d else 0.0))
	var res: float = min(dx, dy)
	if dx < R and dy < R:
		res = R - Vector2(R - dx, R - dy).length()
	for s: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		if not cs.has(c + s) and cs.has(c + Vector2i(s.x, 0)) and cs.has(c + Vector2i(0, s.y)):
			var q := Vector2(c.x + (1 if s.x > 0 else 0), c.y + (1 if s.y > 0 else 0))
			res = min(res, p.distance_to(q))
	return res - M


static func body_mesh(cells: Array, colors: Array = []) -> ArrayMesh:
	var cs := {}
	for c: Vector2i in cells:
		cs[c] = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var index := {}
	var count := 0
	var e := 0.004
	for ci in cells.size():
		var c: Vector2i = cells[ci]
		for j in N:
			for i in N:
				var ids: Array[int] = []
				for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var g := Vector2i(c.x * N + i + o.x, c.y * N + j + o.y)
					if not index.has(g):
						var p := Vector2(g) / N
						# leicht ins eigene Feld gerückt auswerten, damit Randpunkte eindeutig sind
						var q := p.lerp(Vector2(c) + Vector2(0.5, 0.5), 0.02)
						var d := _dist(q, cs)
						if d < 0.0:
							var grad := Vector2(_dist(q + Vector2(e, 0), cs) - _dist(q - Vector2(e, 0), cs),
								_dist(q + Vector2(0, e), cs) - _dist(q - Vector2(0, e), cs))
							if grad.length() > 0.0001:
								p = q + grad.normalized() * -d
							d = 0.0
						var t: float = clamp(d / RP, 0.0, 1.0)
						var y := H * sqrt(1.0 - (1.0 - t) * (1.0 - t))
						if not colors.is_empty():
							st.set_color(colors[ci])
						st.add_vertex(Vector3(p.x, y, p.y))
						index[g] = count
						count += 1
					ids.append(index[g])
				st.add_index(ids[0]); st.add_index(ids[1]); st.add_index(ids[2])
				st.add_index(ids[0]); st.add_index(ids[2]); st.add_index(ids[3])
	st.generate_normals()
	return st.commit()


# ---------- Tier ----------

static func build(sp_key: String, cells: Array) -> Dictionary:
	var sp: Dictionary = SPECIES[sp_key]
	var body: Color = sp.body
	var light: Color = sp.light
	var dark: Color = sp.dark
	var paw: Color = sp.get("paw", light)
	var model := Node3D.new()
	var n := cells.size()

	# Abstand vom Kopf (cells[0]) und Vorgänger -> Schwanzfeld
	var dist: Array[int] = []
	var parent: Array[int] = []
	for i in n:
		dist.append(-1)
		parent.append(-1)
	dist[0] = 0
	var queue := [0]
	while not queue.is_empty():
		var i: int = queue.pop_front()
		for j in n:
			var dv: Vector2i = cells[j] - cells[i]
			if dist[j] < 0 and abs(dv.x) + abs(dv.y) == 1:
				dist[j] = dist[i] + 1
				parent[j] = i
				queue.append(j)
	var tail := 0
	for i in n:
		if dist[i] >= dist[tail]:
			tail = i

	var mi := MeshInstance3D.new()
	if sp_key == "panda":
		var cols: Array = []
		for i in n:
			cols.append(dark if (i > 0 and i != tail and n > 2 and dist[i] == 1) else body)
		mi.mesh = body_mesh(cells, cols)
		if _vcol_mat == null:
			_vcol_mat = mat(Color.WHITE).duplicate()
			_vcol_mat.vertex_color_use_as_albedo = true
		mi.material_override = _vcol_mat
	else:
		mi.mesh = body_mesh(cells)
		mi.material_override = mat(body)
	model.add_child(mi)

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sp_key) + n * 7
	var head_c := Vector3(cells[0].x + 0.5, 0, cells[0].y + 0.5)

	for i in n:
		var c := Vector3(cells[i].x + 0.5, 0, cells[i].y + 0.5)
		if sp_key == "igel":
			for sy in 5:
				for sx in 5:
					var p := c + Vector3((sx - 2) * 0.2 + rng.randf_range(-0.05, 0.05), 0, (sy - 2) * 0.2 + rng.randf_range(-0.05, 0.05))
					if p.distance_to(head_c) < 0.47 or _dist(Vector2(p.x, p.z), _cellset(cells)) < 0.12:
						continue
					cone(model, p + Vector3(0, H + 0.04, 0), 0.07, 0.2, dark if (sx + sy) % 2 == 0 else Color("b89069"),
						Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35)))
			continue
		if i == 0:
			continue
		var pd := cells[i] - cells[parent[i]] as Vector2i
		var dir := Vector3(pd.x, 0, pd.y)
		var perp := Vector3(-dir.z, 0, dir.x)
		match sp_key:
			"katze":
				for k: float in [-0.25, 0.0, 0.25]:
					for side: float in [-1.0, 1.0]:
						var s := bar(model, c + dir * k + perp * side * 0.26 + Vector3(0, H - 0.012, 0), 0.26, 0.04, dark, atan2(-perp.z, perp.x))
						s.scale = Vector3(0.5, 1, 1)
			"frosch":
				ball(model, c + Vector3(-0.17, H - 0.01, -0.14), Vector3(0.17, 0.05, 0.17), light)
				ball(model, c + Vector3(0.15, H - 0.01, 0.1), Vector3(0.24, 0.05, 0.24), light)
				ball(model, c + Vector3(-0.12, H - 0.01, 0.22), Vector3(0.11, 0.05, 0.11), light)
			"pinguin":
				ball(model, c + Vector3(0, H - 0.03, 0), Vector3(0.74, 0.1, 0.74), light)

	if n > 1:
		var c := Vector3(cells[tail].x + 0.5, 0, cells[tail].y + 0.5)
		var pd := cells[tail] - cells[parent[tail]] as Vector2i
		var dir := Vector3(pd.x, 0, pd.y)
		var perp := Vector3(-dir.z, 0, dir.x)
		var yaw := atan2(-perp.z, perp.x)
		if sp_key != "igel":
			for k: float in [-1.0, 1.0]:
				ball(model, c + dir * 0.41 + perp * 0.2 * k + Vector3(0, 0.1, 0), Vector3(0.22, 0.2, 0.22), paw)
		match sp_key:
			"katze":
				bar(model, c + dir * 0.2 + Vector3(0, H + 0.03, 0), 0.5, 0.075, body.darkened(0.08), yaw)
			"fuchs":
				bar(model, c + dir * 0.18 + Vector3(0, H + 0.06, 0), 0.56, 0.12, body.darkened(0.06), yaw)
				ball(model, c + dir * 0.18 + perp * 0.24 + Vector3(0, H + 0.06, 0), Vector3(0.27, 0.27, 0.27), light)
			"hase":
				ball(model, c + dir * 0.22 + Vector3(0, H + 0.04, 0), Vector3(0.28, 0.24, 0.28), light)
			"schwein":
				var t := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 0.045
				tm.outer_radius = 0.11
				tm.rings = 20
				tm.ring_segments = 10
				t.mesh = tm
				t.material_override = mat(dark)
				t.position = c + dir * 0.22 + Vector3(0, H + 0.05, 0)
				t.rotation = Vector3(0.5, 0, 0.3)
				model.add_child(t)
			"panda":
				ball(model, c + dir * 0.22 + Vector3(0, H + 0.02, 0), Vector3(0.2, 0.16, 0.2), dark)
			"dackel":
				bar(model, c + dir * 0.3 + Vector3(0, H + 0.02, 0), 0.3, 0.05, dark, atan2(-dir.z, dir.x))
			"kueken":
				cone(model, c + dir * 0.3 + Vector3(0, H + 0.03, 0), 0.09, 0.2, body.darkened(0.08), Vector3(dir.z, 0, -dir.x) * 1.0)

	var head := _build_head(sp_key, sp)
	head.position = Vector3(head_c.x, HEAD_Y, head_c.z)
	model.add_child(head)
	return {"model": model, "head": head}


static func _cellset(cells: Array) -> Dictionary:
	var cs := {}
	for c: Vector2i in cells:
		cs[c] = true
	return cs


static func _build_head(key: String, sp: Dictionary) -> Node3D:
	var body: Color = sp.body
	var light: Color = sp.light
	var dark: Color = sp.dark
	var paw: Color = sp.get("paw", light)
	var pink := Color("ff8fa3")
	var head := Node3D.new()
	var skull_col := light if key == "igel" else body
	ball(head, Vector3.ZERO, HEAD * 2.0, skull_col)
	# Vorderpfoten unter dem Kinn
	for k: float in [-1.0, 1.0]:
		ball(head, Vector3(0.19 * k, -0.2, 0.36), Vector3(0.2, 0.18, 0.2), paw if key != "igel" else light)

	var ex := 0.16     # Augenabstand
	var ez := 0.06     # Augenlage (z nach vorn / unten im Bild)
	var eye_lift := 0.0
	var eye_col := INK
	var blush := Vector2(0.29, 0.2)

	match key:
		"katze":
			for k: float in [-1.0, 1.0]:
				cone(head, Vector3(0.27 * k, 0.24, -0.2), 0.14, 0.26, body, Vector3(-0.45, 0, -0.35 * k))
				cone(head, Vector3(0.27 * k, 0.245, -0.165), 0.085, 0.2, Color("f7b6c2"), Vector3(-0.45, 0, -0.35 * k))
				for a: float in [-0.25, 0.25]:
					bar(head, surf(0.4 * k, 0.19) + Vector3(0.07 * k, 0.0, a * 0.18), 0.2, 0.008, sp.dark, a * k)
			stick(head, 0, 0.2, Vector3(0.07, 0.04, 0.055), Color("f58aa0"), 0.005)
		"fuchs":
			for k: float in [-1.0, 1.0]:
				cone(head, Vector3(0.28 * k, 0.26, -0.2), 0.16, 0.34, body, Vector3(-0.4, 0, -0.35 * k))
				cone(head, Vector3(0.28 * k, 0.265, -0.16), 0.1, 0.27, dark, Vector3(-0.4, 0, -0.35 * k))
				stick(head, 0.2 * k, 0.24, Vector3(0.3, 0.1, 0.24), light, -0.01)
			stick(head, 0, 0.23, Vector3(0.1, 0.06, 0.075), INK, 0.02)
			blush = Vector2(0.0, -9.0)
		"hase":
			for k: float in [-1.0, 1.0]:
				var e := bar(head, Vector3(0.16 * k, 0.2, -0.44), 0.56, 0.085, body)
				e.rotation = Vector3(PI / 2 - 0.28, 0, 0.14 * k)
				var e2 := bar(head, Vector3(0.16 * k, 0.245, -0.45), 0.4, 0.045, dark)
				e2.rotation = Vector3(PI / 2 - 0.28, 0, 0.14 * k)
			stick(head, 0, 0.2, Vector3(0.07, 0.04, 0.055), Color("f58aa0"), 0.005)
		"frosch":
			ex = 0.2
			ez = -0.1
			eye_lift = 0.13
			for k: float in [-1.0, 1.0]:
				stick(head, ex * k, ez, Vector3(0.3, 0.3, 0.3), body, 0.02)
				stick(head, ex * k, ez, Vector3(0.22, 0.2, 0.22), Color.WHITE, 0.075)
			var mth := stick(head, 0, 0.22, Vector3(0.2, 0.02, 0.028), INK, 0.004)
			mth.name = "mouth"
			blush = Vector2(0.3, 0.16)
		"igel":
			for k: float in [-1.0, 1.0]:
				stick(head, 0.3 * k, -0.2, Vector3(0.16, 0.14, 0.16), light.darkened(0.12), 0.02)
			stick(head, 0, 0.22, Vector3(0.1, 0.07, 0.08), INK, 0.02)
		"panda":
			for k: float in [-1.0, 1.0]:
				stick(head, 0.31 * k, -0.2, Vector3(0.24, 0.2, 0.24), dark, 0.03)
				stick(head, ex * k, ez, Vector3(0.2, 0.04, 0.25), dark, 0.0, 0.3 * k)
			eye_col = Color.WHITE
			stick(head, 0, 0.22, Vector3(0.09, 0.05, 0.065), INK, 0.01)
			blush = Vector2(0.3, 0.22)
		"dackel":
			for k: float in [-1.0, 1.0]:
				var e := ball(head, Vector3(0.42 * k, 0.08, 0.02), Vector3(0.17, 0.2, 0.42), dark)
				e.rotation = Vector3(0, 0.15 * k, 0.5 * k)
			stick(head, 0, 0.24, Vector3(0.32, 0.2, 0.26), light, -0.02)
			stick(head, 0, 0.2, Vector3(0.12, 0.08, 0.09), INK, 0.075)
			ez = 0.0
			blush = Vector2(0.0, -9.0)
		"schwein":
			for k: float in [-1.0, 1.0]:
				cone(head, Vector3(0.28 * k, 0.22, -0.2), 0.11, 0.2, dark, Vector3(-0.2, 0, -0.5 * k))
				stick(head, 0.045 * k, 0.21, Vector3(0.035, 0.03, 0.05), Color("c26d86"), 0.058)
			stick(head, 0, 0.21, Vector3(0.24, 0.12, 0.18), dark, 0.0)
			ez = 0.0
			blush = Vector2(0.3, 0.14)
		"pinguin":
			for k: float in [-1.0, 1.0]:
				stick(head, 0.14 * k, 0.04, Vector3(0.34, 0.08, 0.34), light, -0.005)
			stick(head, 0, 0.2, Vector3(0.5, 0.08, 0.3), light, -0.005)
			eye_lift = 0.03
			cone(head, surf(0, 0.2) + Vector3(0, 0.05, 0.02), 0.07, 0.16, Color("ffa63d"), Vector3(0.9, 0, 0))
			blush = Vector2(0.26, 0.22)
		"kueken":
			for a: float in [-0.5, 0.0, 0.5]:
				var t := bar(head, Vector3(a * 0.12, 0.36, -0.14), 0.16, 0.022, dark)
				t.rotation = Vector3(-0.5, 0, PI / 2 + a - PI / 2)
				t.rotation = Vector3(-0.6, 0, -a)
			cone(head, surf(0, 0.17) + Vector3(0, 0.045, 0.02), 0.075, 0.15, Color("ffa63d"), Vector3(0.9, 0, 0))
			blush = Vector2(0.28, 0.16)

	if blush.y > -1.0:
		for k: float in [-1.0, 1.0]:
			stick(head, blush.x * k, blush.y, Vector3(0.12, 0.02, 0.085), pink, 0.012 if key != "pinguin" else 0.04)

	# Augen in drei Stimmungen
	for mood in ["awake", "happy", "grumpy"]:
		var g := Node3D.new()
		g.name = mood
		head.add_child(g)
		for k: float in [-1.0, 1.0]:
			var x := ex * k
			if mood == "happy":
				for s: float in [-1.0, 1.0]:
					stick(g, x + 0.03 * s, ez + 0.01, Vector3(0.085, 0.022, 0.024), eye_col, eye_lift + 0.012, 0.5 * s)
			else:
				var sc := 1.0 if mood == "awake" else 0.85
				stick(g, x, ez, Vector3(0.105, 0.07, 0.12) * sc, eye_col, eye_lift + 0.005)
				if key == "panda":
					stick(g, x, ez, Vector3(0.055, 0.06, 0.06), INK, eye_lift + 0.02)
				else:
					stick(g, x + 0.022, ez - 0.03, Vector3(0.04, 0.03, 0.04), Color.WHITE, eye_lift + 0.032)
				if mood == "grumpy":
					stick(g, x, ez - 0.11, Vector3(0.15, 0.025, 0.03), INK, eye_lift + 0.015, 0.4 * k)
	set_mood(head, "awake")
	return head


static func set_mood(head: Node3D, mood: String) -> void:
	for m in ["awake", "happy", "grumpy"]:
		head.get_node(m).visible = (m == mood)


# ---------- Felder ----------

static func tile_icon(t: String) -> Node3D:
	var root := Node3D.new()
	match t:
		"s":
			ball(root, Vector3(0, 0.02, 0), Vector3(0.36, 0.06, 0.36), Color("ffd34a"))
			for i in 8:
				var a := i * TAU / 8
				var r := bar(root, Vector3(cos(a), 0, sin(a)) * 0.29 + Vector3(0, 0.02, 0), 0.13, 0.028, Color("ffb72e"), -a)
				r.scale = Vector3(0.5, 1, 1)
		"w":
			ball(root, Vector3(0, 0.0, 0), Vector3(0.74, 0.06, 0.56), Color("7cc8f2"))
			ball(root, Vector3(-0.04, 0.012, -0.03), Vector3(0.5, 0.06, 0.34), Color("a8e0fb"))
			ball(root, Vector3(-0.12, 0.03, -0.1), Vector3(0.16, 0.03, 0.06), Color.WHITE)
		"k":
			ball(root, Vector3(0, 0.0, 0), Vector3(0.7, 0.16, 0.54), Color("f58fb5"))
			ball(root, Vector3(0, 0.05, 0), Vector3(0.1, 0.1, 0.1), Color("d9608e"))
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				ball(root, Vector3(0.27 * k.x, 0.0, 0.2 * k.y), Vector3(0.14, 0.1, 0.14), Color("f58fb5"))
	return root
