extends Node

const SAVE_GAME_PATH := "user://current_game.json"
const STATS_PATH := "user://stats.json"

var stats: Dictionary = {
	"games_played": 0,
	"games_won": 0,
	"best_times": {},
	"best_score": 0,
	"daily_completed": {},
	"daily_streak": 0,
	"last_daily_date": "",
	"preferred_difficulty": "medium",
	"preferred_variant": "classic",
	"preferred_mode": "standard",
}


func _ready() -> void:
	load_stats()


func get_today_date_str() -> String:
	var dt: Dictionary = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"])]


func format_time(seconds: float) -> String:
	var total: int = maxi(0, int(seconds))
	var mins: int = int(total / 60.0)
	var secs: int = total % 60
	return "%02d:%02d" % [mins, secs]


func has_saved_game() -> bool:
	return FileAccess.file_exists(SAVE_GAME_PATH)


func save_game(state: Dictionary) -> void:
	var file := FileAccess.open(SAVE_GAME_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(state))


func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_GAME_PATH):
		return {}
	var file := FileAccess.open(SAVE_GAME_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return parsed
	return {}


func clear_saved_game() -> void:
	if FileAccess.file_exists(SAVE_GAME_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_GAME_PATH))


func load_stats() -> void:
	if not FileAccess.file_exists(STATS_PATH):
		return
	var file := FileAccess.open(STATS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		for k in parsed.keys():
			stats[k] = parsed[k]


func save_stats() -> void:
	var file := FileAccess.open(STATS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(stats))


func record_game_started(difficulty: String, variant: String, mode: String) -> void:
	stats["games_played"] = int(stats.get("games_played", 0)) + 1
	stats["preferred_difficulty"] = difficulty
	stats["preferred_variant"] = variant
	stats["preferred_mode"] = mode
	save_stats()


func record_game_won(
	difficulty: String,
	variant: String,
	elapsed_sec: float,
	score: int,
	is_daily: bool,
	daily_date: String
) -> bool:
	stats["games_won"] = int(stats.get("games_won", 0)) + 1
	if score > int(stats.get("best_score", 0)):
		stats["best_score"] = score

	var key := "%s_%s" % [variant, difficulty]
	var best_times: Dictionary = stats.get("best_times", {})
	var is_new_best_time := false
	if not best_times.has(key) or elapsed_sec < float(best_times[key]):
		best_times[key] = elapsed_sec
		stats["best_times"] = best_times
		is_new_best_time = true

	if is_daily and daily_date != "":
		var completed: Dictionary = stats.get("daily_completed", {})
		if not completed.has(daily_date):
			var last_date: String = str(stats.get("last_daily_date", ""))
			if _is_yesterday(last_date, daily_date):
				stats["daily_streak"] = int(stats.get("daily_streak", 0)) + 1
			elif last_date != daily_date:
				stats["daily_streak"] = 1
			stats["last_daily_date"] = daily_date
		completed[daily_date] = {
			"time": elapsed_sec,
			"score": score,
		}
		stats["daily_completed"] = completed

	save_stats()
	return is_new_best_time


func is_daily_completed_today() -> bool:
	var today := get_today_date_str()
	var completed: Dictionary = stats.get("daily_completed", {})
	return completed.has(today)


func get_best_time(variant: String, difficulty: String) -> float:
	var key := "%s_%s" % [variant, difficulty]
	var best_times: Dictionary = stats.get("best_times", {})
	if best_times.has(key):
		return float(best_times[key])
	return -1.0


func _is_yesterday(prev_date: String, curr_date: String) -> bool:
	if prev_date == "" or curr_date == "":
		return false
	var p_parts := prev_date.split("-")
	var c_parts := curr_date.split("-")
	if p_parts.size() != 3 or c_parts.size() != 3:
		return false
	var p_unix := Time.get_unix_time_from_datetime_dict({
		"year": int(p_parts[0]), "month": int(p_parts[1]), "day": int(p_parts[2]),
		"hour": 12, "minute": 0, "second": 0
	})
	var c_unix := Time.get_unix_time_from_datetime_dict({
		"year": int(c_parts[0]), "month": int(c_parts[1]), "day": int(c_parts[2]),
		"hour": 12, "minute": 0, "second": 0
	})
	var diff := int(round((c_unix - p_unix) / 86400.0))
	return diff == 1
