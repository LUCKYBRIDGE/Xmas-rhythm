extends RefCounted

const DEFAULT_PATH := "user://delivery_records.cfg"
const LIGHT_ACCURACY := 90.0
const STAR_ACCURACY := 95.0

var file := ConfigFile.new()
var path: String

func _init(save_path := DEFAULT_PATH) -> void:
	path = save_path
	file.load(path)

func best_for(song_id: String) -> Dictionary:
	return file.get_value(song_id, "best", {})

func measure_bests(song_id: String) -> Dictionary:
	return file.get_value(song_id, "measures", {})

static func milestone(accuracy: float) -> int:
	if accuracy >= STAR_ACCURACY:
		return 2
	return 1 if accuracy >= LIGHT_ACCURACY else 0

func merge_measures(song_id: String, scores: Dictionary) -> Dictionary:
	var best := measure_bests(song_id).duplicate()
	var lights := 0
	var stars := 0
	for bar in scores:
		var previous: float = best.get(bar, -1.0)
		var current: float = scores[bar]
		if current <= previous:
			continue
		var before := milestone(previous)
		var after := milestone(current)
		lights += int(before == 0 and after >= 1)
		stars += int(before < 2 and after == 2)
		best[bar] = current
	file.set_value(song_id, "measures", best)
	return {"lights": lights, "stars": stars, "best": best}

func record_measures(song_id: String, scores: Dictionary) -> Dictionary:
	var report := merge_measures(song_id, scores)
	report["saved"] = file.save(path) == OK
	return report

func record(song_id: String, current: Dictionary, scores: Dictionary = {}) -> Dictionary:
	var last: Dictionary = file.get_value(song_id, "last", {})
	var best := best_for(song_id).duplicate()
	var improved: PackedStringArray = []
	for metric in current:
		if not best.has(metric):
			best[metric] = current[metric]
		elif current[metric] > best[metric]:
			best[metric] = current[metric]
			improved.append(metric)
	file.set_value(song_id, "last", current)
	file.set_value(song_id, "best", best)
	var map := merge_measures(song_id, scores)
	map["saved"] = file.save(path) == OK
	return {"best": best, "last": last, "improved": improved, "saved": map["saved"], "map": map}
