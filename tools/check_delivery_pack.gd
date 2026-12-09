extends SceneTree

# Charts name the audio at runtime, so exporting the scene alone cannot discover these dependencies.
func _initialize() -> void:
	var charts := 0
	for file in DirAccess.get_files_at("res://assets/audio"):
		if file.get_extension() != "json":
			continue
		var chart = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/" + file))
		if not chart is Dictionary or not chart.has("audio"):
			push_error("Missing audio in packed chart " + file)
			quit(1)
			return
		for key in ["audio", "melody_sample"]:
			var path := str(chart.get(key, ""))
			if path != "" and not ResourceLoader.load(path) is AudioStream:
				push_error("%s requires %s in the delivery pack" % [file, path])
				quit(1)
				return
		charts += 1
	print("Packed delivery charts verified: ", charts)
	quit(0 if charts > 0 else 1)
