extends RefCounted

static func show_picker(tree: SceneTree) -> void:
	if OS.has_feature("web") and str(JavaScriptBridge.eval("typeof window.xmasBackToSelection")) == "function":
		JavaScriptBridge.get_interface("window").xmasBackToSelection()
		return
	tree.change_scene_to_file("res://modes/mode_select.tscn")

## Opens Gift Punch, where gifts for formal songs are collected.
static func open_punch(tree: SceneTree) -> void:
	if OS.has_feature("web"):
		if str(JavaScriptBridge.eval("typeof window.xmasOpenGame")) == "function":
			JavaScriptBridge.get_interface("window").xmasOpenGame("punch")
		else:
			show_picker(tree)
		return
	tree.change_scene_to_file("res://modes/gift_punch/game.tscn")
