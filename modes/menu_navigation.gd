extends RefCounted

static func show_picker(tree: SceneTree) -> void:
	if OS.has_feature("web") and str(JavaScriptBridge.eval("typeof window.xmasBackToSelection")) == "function":
		JavaScriptBridge.get_interface("window").xmasBackToSelection()
		return
	tree.change_scene_to_file("res://modes/mode_select.tscn")
