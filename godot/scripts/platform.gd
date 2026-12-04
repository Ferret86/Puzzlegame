extends Node
## Everything that differs between the stores lives here: what the player owns and where the save goes.
## The game only ever asks this node, so the Steam build (pay once, everything included) and the
## phone build (free, in-app purchases later) share all other code.

enum Store { STEAM, MOBILE, OTHER }

const SAVE_PATH := "user://save.json"

var store: Store = Store.OTHER
var save_data := { "solved": [], "lvl": 0, "lang": "" }
var read_only := false       # tests must not touch the player's save


func _ready() -> void:
	if OS.has_feature("mobile"):
		store = Store.MOBILE
	elif OS.has_feature("steam"):  # custom feature tag set in the Steam export preset
		store = Store.STEAM
	if FileAccess.file_exists(SAVE_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if d is Dictionary:
			save_data.merge(d, true)
	# JSON only knows floats: turn level numbers back into ints, each once
	var solved := {}
	for n in save_data.solved: solved[int(n)] = true
	save_data.solved = solved.keys(); save_data.lvl = int(save_data.lvl)


## May the player enter this world? Steam: always. Phones: later decided by purchases.
func is_world_unlocked(_world_key: String) -> bool:
	return true


func save() -> void:
	if read_only: return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save_data))
