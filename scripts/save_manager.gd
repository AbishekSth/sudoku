extends Node
const PATH := "user://save_v2.json"
var data := {"game": {}, "best": {}, "used": {}}
var puzzles: Dictionary = {}

func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/puzzles.json"))
	if parsed is Dictionary:
		puzzles = parsed
	if FileAccess.file_exists(PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			data.merge(d, true)

func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

# Returns [puzzle, solution, is_new]
func next_puzzle(level: String) -> Array:
	var used: Array = data.used.get(level, [])
	var total: int = puzzles[level].size()
	var free := range(total).filter(func(i): return not used.any(func(u): return int(u) == i))
	var fresh := not free.is_empty()
	var i: int = free.pick_random() if fresh else randi() % total
	if fresh:
		used.append(i)
	data.used[level] = used
	return [puzzles[level][i][0], puzzles[level][i][1], fresh]

func add_time(level: String, sec: float) -> void:
	var list: Array = data.best.get(level, [])
	list.append(sec)
	list.sort()
	data.best[level] = list.slice(0, 5)
	save()

func format_time(s: float) -> String:
	var total: int = maxi(0, int(s))
	return "%02d:%02d" % [int(total / 60.0), total % 60]
