extends SceneTree
## Every non-ASCII character in game strings must render with the UI font or its fallback.

const Fonts = preload("res://modes/shared/fonts.gd")

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	Fonts.install()
	var missing := {}
	var files := PackedStringArray()
	# Song titles live in the chart files, so they are checked with the scripts.
	for folder in ["res://scripts", "res://modes", "res://modes/gift_punch", "res://modes/shared", "res://assets/audio"]:
		for name in DirAccess.get_files_at(folder):
			if name.ends_with(".gd") or name.ends_with(".json"):
				files.append(folder.path_join(name))
	files.append("res://planning/world/data/regions.mjs")
	var literal := RegEx.create_from_string("\"([^\"\\n]*)\"")
	for path in files:
		for found in literal.search_all(FileAccess.get_file_as_string(path)):
			var text := found.get_string(1)
			for i in text.length():
				var code := text.unicode_at(i)
				if code > 127 and code < 0x1D100 and not Fonts.UI.has_char(code):
					missing[text[i]] = path
	if missing.is_empty():
		print("PASS: every game string renders with the UI font and its fallback.")
		quit(0)
	else:
		push_error("Missing glyphs: %s" % str(missing))
		quit(1)
