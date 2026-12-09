extends RefCounted
## The UI font is a small subset. village-ui-extra.ttf (tools/font_fallback.py) fills in the rest of the game copy.

const UI = preload("res://assets/fonts/village-ui.otf")
const EXTRA = preload("res://assets/fonts/village-ui-extra.ttf")

static func install() -> void:
	var font: Font = UI
	if not font.fallbacks.has(EXTRA):
		var chain := font.fallbacks.duplicate()
		chain.append(EXTRA)
		font.fallbacks = chain
