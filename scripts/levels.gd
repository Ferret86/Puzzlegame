extends RefCounted
## Jede Ebene ist als Lösung notiert: ein Buchstabe pro Tier, GROSS = Kopf, # = Busch (kein Feld).
## tiles: s = Sonnenfleck, w = Pfütze, k = Kissen

const LETTERS := {
	"k": "katze", "a": "katze", "f": "frosch", "x": "fuchs", "g": "pinguin", "h": "hase",
	"i": "igel", "u": "kueken", "d": "dackel", "p": "panda", "s": "schwein",
}

const LEVELS := [
	{"hint": "Zieh die Tiere auf die Decke. Antippen dreht sie.",
		"grid": ["Ddd", "Pps", "ppS"], "tiles": ["...", "...", "..."]},
	{"hint": "Die Katze ist wählerisch: Ihr Kopf muss in die Sonne.",
		"grid": ["Kkk", "dPp", "dpp", "DSs"], "tiles": ["s..", "...", "..s", "..."]},
	{"hint": "Der Frosch will mit dem Kopf in die Pfütze.",
		"grid": ["Fffk", "Hhfk", "hpPK", "hppI"], "tiles": ["w...", ".s..", "...s", "...."]},
	{"hint": "Fuchs: Kopf aufs Kissen. Pinguin: bloß keine Sonne!",
		"grid": ["Xxxd", "gGxd", "ggsD", "gsSs"], "tiles": ["k..s", "...s", "..s.", "...."]},
	{"hint": "Der Hase mag keine Stacheln – das Küken will zum Hasen.",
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
