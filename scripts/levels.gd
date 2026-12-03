extends RefCounted
## Jede Ebene ist als Lösung notiert: ein Buchstabe pro Tier, GROSS = Kopf, # = Busch (kein Feld).
## tiles: s = Sonnenfleck, w = Pfütze, k = Kissen

const LETTERS := {
	"k": "katze", "a": "katze", "f": "frosch", "x": "fuchs", "g": "pinguin", "h": "hase",
	"i": "igel", "u": "kueken", "d": "dackel", "p": "panda", "s": "schwein",
}

const LEVELS := [
	{"hint": "Drag the animals onto the blanket. Tap to rotate.",
		"grid": ["Ddd", "Pps", "ppS"], "tiles": ["...", "...", "..."]},
	{"hint": "The cat is picky: her head must lie in the sun.",
		"grid": ["Kkk", "dPp", "dpp", "DSs"], "tiles": ["s..", "...", "..s", "..."]},
	{"hint": "The frog wants his head in the puddle.",
		"grid": ["Fffk", "Hhfk", "hpPK", "hppI"], "tiles": ["w...", ".s..", "...s", "...."]},
	{"hint": "Fox: head on the pillow. Penguin: no sun, please!",
		"grid": ["Xxxd", "gGxd", "ggsD", "gsSs"], "tiles": ["k..s", "...s", "..s.", "...."]},
	{"hint": "The bunny dislikes spikes – the chick wants to be near the bunny.",
		"grid": ["HhDI", "hhdi", "Updi", "pPss", "ppSs"], "tiles": ["....", "....", "....", "....", "...."]},
	{"grid": ["KkkfF", "xxkfg", "Xxhfg", "dUHGg", "dDdsS"],
		"tiles": ["s.s.w", ".....", "k....", ".....", "...s."]},
	{"grid": ["#Ppp#", "IppFf", "iidff", "XxdKk", "xxDk#"],
		"tiles": [".....", "...w.", ".....", "kw.s.", "....."]},
	{"grid": ["GggHh", "ggshh", "KssSU", "kkddD", "xkffi", "XxFfI"],
		"tiles": [".....", ".....", "s.s..", "....s", ".....", "k.w.."]},
	{"grid": ["Kk#Ff", "kaAff", "xaagG", "Xxpgg", "dxpPg", "Dddpp"],
		"tiles": ["s..w.", "..s..", ".....", "k....", "..s..", "s...."]},
	{"grid": ["Hhh#Ii", "hUssii", "KksSdD", "kkffdx", "ggFfdx", "GggpPX"],
		"tiles": ["......", "..s...", "s....s", "......", "..w...", "...s.k"]},
]
