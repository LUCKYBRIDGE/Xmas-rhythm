## A polished metal badge for both results (punch medals, delivery grades): a coin with a star, a metallic plate with a glossy top,
## a light sweep that crosses it now and then, and small twinkles at the corners.
extends Control

const FONT = preload("res://modes/shared/fonts.gd").DISPLAY
# light, body, shade, rim, ink for each medal: bronze, silver, gold. White letters with a dark metal outline.
const METALS := [
	[Color("#ffe6cf"), Color("#c97a3e"), Color("#6e3614"), Color("#ffcf9e"), Color("#ffffff")],
	[Color("#ffffff"), Color("#a9b6c9"), Color("#4f5b73"), Color("#f4f8ff"), Color("#ffffff")],
	[Color("#fff8d4"), Color("#eab12a"), Color("#8a560a"), Color("#fff0a0"), Color("#ffffff")],
	# Snow: a cool frosted plate for a run that did not land, still neat rather than shameful.
	[Color("#eef4ff"), Color("#7f8fb3"), Color("#3a4566"), Color("#cfdcf5"), Color("#ffffff")],
]
const BRONZE := 0
const SILVER := 1
const GOLD := 2
const SNOW := 3
const SIZE := Vector2(300, 70)

var metal := 2
var title := ""
var sweep := -1.0
var clock := 0.0
var reduced_motion := false

func _ready() -> void:
	custom_minimum_size = SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_medal(index: int, label: String, reduced := false) -> void:
	metal = clampi(index, 0, METALS.size() - 1)
	title = label
	reduced_motion = reduced
	clock = 0.0
	sweep = -1.0 if reduced else 0.0
	show()
	queue_redraw()

func _process(delta: float) -> void:
	if not visible or reduced_motion:
		return
	clock += delta
	# One sweep right after the reveal, then every 2.6 s.
	var phase := fmod(clock, 2.6)
	sweep = phase / 0.7 if phase < 0.7 else -1.0
	queue_redraw()

func _draw() -> void:
	var colors: Array = METALS[metal]
	var light: Color = colors[0]
	var body: Color = colors[1]
	var shade: Color = colors[2]
	var rim: Color = colors[3]
	var ink: Color = colors[4]
	var plate := Rect2(Vector2(18, 6), Vector2(size.x - 24, size.y - 12))
	# Soft glow, then the plate: a dark lip below, the metal body, and a glossy upper half.
	draw_style_box(rounded(Color(rim, 0.16), Color.TRANSPARENT, 34, 0), plate.grow(9))
	draw_style_box(rounded(Color(rim, 0.28), Color.TRANSPARENT, 30, 0), plate.grow(4))
	draw_style_box(rounded(shade, shade.darkened(0.3), 26, 2), Rect2(plate.position + Vector2(0, 4), plate.size))
	draw_style_box(rounded(body, rim, 26, 2), plate)
	# Three tones like polished metal: a deep lower band, the body, a bright glossy top.
	var low := Rect2(plate.position + Vector2(4, plate.size.y * 0.52), Vector2(plate.size.x - 8, plate.size.y * 0.44))
	draw_style_box(rounded(Color(shade, 0.42), Color.TRANSPARENT, 22, 0), low)
	var gloss := Rect2(plate.position + Vector2(10, 4), Vector2(plate.size.x - 20, plate.size.y * 0.40))
	draw_style_box(rounded(Color(light, 0.70), Color.TRANSPARENT, 16, 0), gloss)
	draw_line(plate.position + Vector2(24, plate.size.y - 6), plate.end - Vector2(24, 6), Color(shade, 0.45), 2.0, true)
	# The light sweep: a slanted band crossing the plate.
	if sweep >= 0.0:
		var x := lerpf(plate.position.x - 40.0, plate.end.x + 20.0, sweep)
		var band := PackedVector2Array([Vector2(x, plate.end.y - 3), Vector2(x + 18, plate.position.y + 3),
			Vector2(x + 34, plate.position.y + 3), Vector2(x + 16, plate.end.y - 3)])
		if band[0].x > plate.position.x + 8 and band[2].x < plate.end.x - 8:
			draw_colored_polygon(band, Color(1, 1, 1, 0.55))
	# The coin overlapping the left edge, with a star.
	var coin := Vector2(plate.position.x + 14, size.y * 0.5)
	draw_circle(coin + Vector2(0, 3), 29.0, shade.darkened(0.25), true, -1.0, true)
	draw_circle(coin, 29.0, rim, true, -1.0, true)
	draw_circle(coin, 25.0, shade, true, -1.0, true)
	draw_circle(coin, 22.5, body, true, -1.0, true)
	draw_arc(coin, 17.0, PI * 1.05, PI * 1.75, 12, Color(light, 0.85), 3.0, true)
	draw_colored_polygon(star(coin + Vector2(0, 1), 13.5, 5.8), light)
	draw_polyline(closed(star(coin + Vector2(0, 1), 13.5, 5.8)), shade, 1.4, true)
	# The name, engraved: a light line under dark letters.
	var text_x := coin.x + 36.0
	var width := plate.end.x - text_x - 12.0
	var baseline := size.y * 0.5 + 12.0
	draw_string_outline(FONT, Vector2(text_x, baseline + 2), title, HORIZONTAL_ALIGNMENT_CENTER, width, 33, 7, Color(shade.darkened(0.35), 0.95))
	draw_string(FONT, Vector2(text_x, baseline), title, HORIZONTAL_ALIGNMENT_CENTER, width, 33, ink)
	# Twinkles at two corners, pulsing out of step.
	for spot in [[Vector2(plate.end.x - 10, plate.position.y + 4), 0.0], [Vector2(plate.position.x + 52, plate.end.y - 4), 1.3]]:
		var pulse := 1.0 if reduced_motion else 0.55 + 0.45 * sin(clock * 3.2 + float(spot[1]))
		draw_colored_polygon(star(spot[0], 9.0 * pulse, 2.0 * pulse, 4), Color(1, 1, 1, 0.9 * pulse))

static func rounded(fill: Color, border: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	return style

static func star(center: Vector2, outer: float, inner: float, points := 5) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in range(points * 2):
		var radius := outer if i % 2 == 0 else inner
		var angle := -PI * 0.5 + i * PI / points
		result.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return result

static func closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := points.duplicate()
	result.append(points[0])
	return result
