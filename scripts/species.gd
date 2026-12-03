extends RefCounted
## Tierarten, ihre Wünsche und die Zuordnung Form -> Bilddatei.

const SPECIES := {
	"katze": {"name": "Cat", "color": Color("b9b4cc"), "wish": {"t": "head_on", "v": "s", "text": "Head in the sun"}},
	"frosch": {"name": "Frog", "color": Color("86cf6e"), "wish": {"t": "head_on", "v": "w", "text": "Head in the puddle"}},
	"fuchs": {"name": "Fox", "color": Color("f28c3a"), "wish": {"t": "head_on", "v": "k", "text": "Head on the pillow"}},
	"pinguin": {"name": "Penguin", "color": Color("46557e"), "wish": {"t": "avoid", "v": "s", "text": "No sun, please!"}},
	"hase": {"name": "Bunny", "color": Color("f7efe4"), "wish": {"t": "not_near", "v": "igel", "text": "Not next to the hedgehog"}},
	"kueken": {"name": "Chick", "color": Color("ffdc5e"), "wish": {"t": "near", "v": "hase", "text": "Next to the bunny"}},
	"igel": {"name": "Hedgehog", "color": Color("8d6748")},
	"dackel": {"name": "Dachshund", "color": Color("bf7a45")},
	"panda": {"name": "Panda", "color": Color("fbfaf6")},
	"schwein": {"name": "Piglet", "color": Color("f9b9c8")},
}


## Spiegeln (f) und danach k Vierteldrehungen im Uhrzeigersinn, auf (0,0) geschoben.
static func transform(cells: Array, f: bool, k: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in cells:
		var v := Vector2i(-c.x, c.y) if f else c
		for i in k:
			v = Vector2i(-v.y, v.x)
		out.append(v)
	var mn := out[0]
	for v in out:
		mn = Vector2i(min(mn.x, v.x), min(mn.y, v.y))
	for i in out.size():
		out[i] -= mn
	return out


static func _sorted(cells: Array) -> Array[Vector2i]:
	var rest: Array[Vector2i] = []
	for i in range(1, cells.size()):
		rest.append(cells[i])
	rest.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	rest.push_front(cells[0])
	return rest


static func key_of(cells: Array) -> String:
	var parts: PackedStringArray = []
	for c: Vector2i in _sorted(cells):
		parts.append("%d%d" % [c.x, c.y])
	return "-".join(parts)


## Kanonische Lage (Kopf möglichst oben links) – so heissen die Bilddateien. Muss zu tools/shapes.py passen.
static func canonical(cells: Array) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	var best_key := ""
	for f in [false, true]:
		for k in 4:
			var t := transform(cells, f, k)
			var key := "%d%d%s" % [t[0].y, t[0].x, key_of(t)]
			if best.is_empty() or key < best_key:
				best = t
				best_key = key
	return _sorted(best)
