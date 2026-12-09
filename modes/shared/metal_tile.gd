## A result tile cast in the same metals as MedalBadge: caption on top, a big count below,
## a glossy three-tone plate, and a light sweep when the tile has something to show.
extends Control

const MedalBadge = preload("res://modes/shared/medal_badge.gd")
const FONT = preload("res://modes/shared/fonts.gd").DISPLAY

var metal := MedalBadge.GOLD
var caption := ""
var text := "":
	set(value):
		text = value
		queue_redraw()
var delay := 0.0
var clock := 0.0
var reduced_motion := false

func _init(metal_index := MedalBadge.GOLD, caption_text := "", sweep_delay := 0.0) -> void:
	metal = metal_index
	caption = caption_text
	delay = sweep_delay
	custom_minimum_size = Vector2(0, 108)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func restart(reduced := false) -> void:
	reduced_motion = reduced
	clock = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	if visible and not reduced_motion:
		clock += delta
		queue_redraw()

func _draw() -> void:
	var colors: Array = MedalBadge.METALS[metal]
	var light: Color = colors[0]
	var body: Color = colors[1]
	var shade: Color = colors[2]
	var rim: Color = colors[3]
	var empty := text == "0"
	# An empty tile stays in its metal but dimmed, so the counts that matter stand out.
	var dim := 0.55 if empty else 1.0
	var plate := Rect2(Vector2(3, 3), Vector2(size.x - 6, size.y - 12))
	draw_style_box(MedalBadge.rounded(Color(rim, 0.18 * dim), Color.TRANSPARENT, 22, 0), plate.grow(3))
	draw_style_box(MedalBadge.rounded(shade.darkened(0.25), Color.TRANSPARENT, 18, 0), Rect2(plate.position + Vector2(0, 6), plate.size))
	draw_style_box(MedalBadge.rounded(body.darkened(0.45 * (1.0 - dim)), Color(rim, dim), 18, 2), plate)
	var low := Rect2(plate.position + Vector2(3, plate.size.y * 0.55), Vector2(plate.size.x - 6, plate.size.y * 0.42))
	draw_style_box(MedalBadge.rounded(Color(shade, 0.45), Color.TRANSPARENT, 14, 0), low)
	var gloss := Rect2(plate.position + Vector2(7, 4), Vector2(plate.size.x - 14, plate.size.y * 0.34))
	draw_style_box(MedalBadge.rounded(Color(light, 0.6 * dim), Color.TRANSPARENT, 12, 0), gloss)
	# Light sweep, staggered across the four tiles.
	if not reduced_motion and not empty:
		var phase := fmod(clock + 3.0 - delay, 3.0)
		if phase < 0.6:
			var x := lerpf(plate.position.x - 30.0, plate.end.x + 10.0, phase / 0.6)
			var band := PackedVector2Array([Vector2(x, plate.end.y - 3), Vector2(x + 22, plate.position.y + 3),
				Vector2(x + 40, plate.position.y + 3), Vector2(x + 18, plate.end.y - 3)])
			if band[0].x > plate.position.x + 6 and band[2].x < plate.end.x - 6:
				draw_colored_polygon(band, Color(1, 1, 1, 0.45))
	var outline := Color(shade.darkened(0.4), 0.95)
	var ink := Color(1, 1, 1, 0.75 if empty else 1.0)
	draw_string_outline(FONT, Vector2(plate.position.x, plate.position.y + 31), caption, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 22, 5, outline)
	draw_string(FONT, Vector2(plate.position.x, plate.position.y + 31), caption, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 22, ink)
	draw_string_outline(FONT, Vector2(plate.position.x, plate.position.y + 80), text, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 42, 7, outline)
	draw_string(FONT, Vector2(plate.position.x, plate.position.y + 80), text, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 42, ink)
