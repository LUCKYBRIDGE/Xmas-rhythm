extends RefCounted

const MUSIC = preload("res://assets/fonts/music.ttf")
const NAMES := ["4분음표", "2분음표", "점2분음표", "온음표"]
const GLYPHS := [0x1D15F, 0x1D15E, 0x1D15E, 0x1D15D]
const INK := Color("#202039")

static func draw_glyph(canvas: CanvasItem, center: Vector2, count: int, height: int) -> void:
	var symbol := String.chr(GLYPHS[count - 1])
	var font_size := roundi(height * 1.14) if count == 4 else height
	var width := MUSIC.get_string_size(symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := center.x - (width + (9.0 if count == 3 else 0.0)) * 0.5
	var y := center.y + (height * 0.12 if count == 4 else height * 0.36)
	canvas.draw_string(MUSIC, Vector2(x, y), symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
	if count == 3:
		canvas.draw_circle(Vector2(x + width + 4.0, y - height * 0.12), height * 0.066, INK, true, -1.0, true)
