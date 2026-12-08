extends VBoxContainer

const Notes = preload("res://modes/gift_punch/notes.gd")
const GOLD := Color("#ffd299")
const MUTED := Color("#d1dbef")

class NoteTile extends Control:
	var required_hits: int

	func _draw() -> void:
		draw_style_box(get_theme_stylebox("panel", "Panel"), Rect2(Vector2.ZERO, size))
		Notes.draw_glyph(self, size * 0.5, required_hits, 42)

func _ready() -> void:
	add_theme_constant_override("separation", 9)
	add_child(caption("선물펀치 · 30초 도전", 35, GOLD))
	add_child(caption("상자마다 1번에서 4번까지 쳐요.", 28, MUTED))
	for count in range(1, 5):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 15)
		var tile := NoteTile.new()
		tile.required_hits = count
		tile.custom_minimum_size = Vector2(80, 63)
		var tile_style := StyleBoxFlat.new()
		tile_style.bg_color = Color("#f4e1b8")
		tile_style.set_corner_radius_all(12)
		var tile_theme := Theme.new()
		tile_theme.set_stylebox("panel", "Panel", tile_style)
		tile.theme = tile_theme
		row.add_child(tile)
		var note_name := caption(Notes.NAMES[count - 1], 28, Color("#fff1d2"))
		note_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		note_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(note_name)
		var hits := caption("%d번   %s" % [tile.required_hits, "V ".repeat(tile.required_hits).strip_edges()], 27, GOLD)
		hits.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		hits.custom_minimum_size.x = 186
		row.add_child(hits)
		add_child(row)
	add_child(caption("시간 안에 다 치면 상자가 열려요.", 26, MUTED))

func caption(value: String, size_px: int, ink: Color) -> Label:
	var result := Label.new()
	result.text = value
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.add_theme_color_override("font_color", ink)
	result.add_theme_font_size_override("font_size", size_px)
	return result
