extends RefCounted

const DEFAULT_PATH := "user://delivery_records.cfg"

var file := ConfigFile.new()
var path: String

func _init(save_path := DEFAULT_PATH) -> void:
	path = save_path
	file.load(path)

func best_for(song_id: String) -> Dictionary:
	return file.get_value(song_id, "best", {})

func record(song_id: String, current: Dictionary) -> Dictionary:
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
	return {"best": best, "last": last, "improved": improved, "saved": file.save(path) == OK}
