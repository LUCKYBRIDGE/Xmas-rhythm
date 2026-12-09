extends RefCounted

const MUSIC = preload("res://assets/fonts/music.ttf")
const NAMES := ["4분음표", "2분음표", "점2분음표", "온음표"]
const REST_NAMES := ["4분쉼표", "2분쉼표", "점2분쉼표", "온쉼표"]
const GLYPHS := [0x1D15F, 0x1D15E, 0x1D15E, 0x1D15D]
const REST_GLYPHS := [0x1D13D, 0x1D13C, 0x1D13C, 0x1D13B]
const INK := Color("#202039")

static func name_for(count: int, rest := false) -> String:
	return (REST_NAMES if rest else NAMES)[count - 1]

static func draw_glyph(canvas: CanvasItem, center: Vector2, count: int, height: int, rest := false, ink := INK) -> void:
	if rest:
		draw_rest(canvas, center, count, height, ink)
		return
	var symbol := String.chr(GLYPHS[count - 1])
	var font_size := roundi(height * 1.14) if count == 4 else height
	var width := MUSIC.get_string_size(symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := center.x - (width + (9.0 if count == 3 else 0.0)) * 0.5
	var y := center.y + (height * 0.12 if count == 4 else height * 0.36)
	canvas.draw_string(MUSIC, Vector2(x, y), symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
	if count == 3:
		canvas.draw_circle(Vector2(x + width + 4.0, y - height * 0.12), height * 0.066, ink, true, -1.0, true)

# Half and whole rests hang on a short staff line so the two shapes read apart.
static func draw_rest(canvas: CanvasItem, center: Vector2, count: int, height: int, ink: Color) -> void:
	if count == 1:
		var symbol := String.chr(REST_GLYPHS[0])
		var width := MUSIC.get_string_size(symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
		canvas.draw_string(MUSIC, Vector2(center.x - width * 0.5, center.y + height * 0.36), symbol,
			HORIZONTAL_ALIGNMENT_LEFT, -1, height, ink)
		return
	var block := Vector2(height * 0.58, height * 0.24)
	var line_y := center.y
	var offset := -6.0 if count == 3 else 0.0
	canvas.draw_line(Vector2(center.x - height * 0.55 + offset, line_y), Vector2(center.x + height * 0.55 + offset, line_y),
		ink, 3.0, true)
	# Whole rest hangs below the line, half rest sits on it.
	var top := line_y if count == 4 else line_y - block.y
	canvas.draw_rect(Rect2(Vector2(center.x - block.x * 0.5 + offset, top), block), ink)
	if count == 3:
		canvas.draw_circle(Vector2(center.x + block.x * 0.5 + 10.0 + offset, line_y - block.y * 0.5), height * 0.07,
			ink, true, -1.0, true)
