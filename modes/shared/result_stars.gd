## Three result stars: earned ones are polished gold (bright top, deep lower half, white rim, a glint),
## empty ones are dark sockets. Earned stars pop in one after another.
extends Control

const SIZE := Vector2(300, 86)
const GOLD_LIGHT := Color("#fff6c4")
const GOLD_BODY := Color("#f3bd35")
const GOLD_SHADE := Color("#a8690c")
const SOCKET := Color("#2a2f52")
const SOCKET_RIM := Color("#4b5384")

var earned := 0
var pops: Array[float] = [1.0, 1.0, 1.0]
var clock := 0.0
var reduced_motion := false

func _ready() -> void:
	custom_minimum_size = SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_stars(count: int, reduced := false) -> void:
	earned = clampi(count, 0, 3)
	reduced_motion = reduced
	clock = 0.0
	show()
	for i in range(3):
		pops[i] = 1.0 if reduced or i >= earned else 0.0
	if not reduced and earned > 0:
		var tween := create_tween()
		for i in range(earned):
			tween.tween_method(set_pop.bind(i), 0.0, 1.0, 0.28).set_trans(Tween.TRANS_BACK) \
				.set_ease(Tween.EASE_OUT).set_delay(0.12)
	queue_redraw()

func set_pop(value: float, index: int) -> void:
	pops[index] = value
	queue_redraw()

func _process(delta: float) -> void:
	if visible and not reduced_motion and earned > 0:
		clock += delta
		queue_redraw()

func _draw() -> void:
	for i in range(3):
		# The middle star sits a little higher and larger, like a podium.
		var center := Vector2(size.x * 0.5 + (i - 1) * 92.0, size.y * 0.5 + (0.0 if i == 1 else 8.0))
		var radius := 36.0 if i == 1 else 30.0
		draw_star(center, radius, i < earned, pops[i], i)

func draw_star(center: Vector2, radius: float, lit: bool, pop: float, index: int) -> void:
	if not lit:
		draw_colored_polygon(star(center + Vector2(0, 3), radius, radius * 0.48), Color("#0b0f24"))
		draw_colored_polygon(star(center, radius, radius * 0.48), SOCKET)
		draw_polyline(closed(star(center, radius, radius * 0.48)), SOCKET_RIM, 2.0, true)
		return
	if pop <= 0.0:
		return
	var r := radius * pop
	# A soft halo in thin rings, breathing slowly.
	var glow := 0.75 + 0.25 * sin(clock * 2.4 + index)
	for ring in [[1.55, 0.05], [1.30, 0.07], [1.08, 0.09]]:
		draw_circle(center, r * float(ring[0]), Color(GOLD_LIGHT, float(ring[1]) * glow * pop), true, -1.0, true)
	draw_colored_polygon(star(center + Vector2(0, 4), r, r * 0.48), GOLD_SHADE.darkened(0.3))
	draw_colored_polygon(star(center, r, r * 0.48), GOLD_SHADE)
	draw_colored_polygon(star(center + Vector2(0, -1), r * 0.86, r * 0.42), GOLD_BODY)
	# Upper facets catch the light.
	var top := star(center + Vector2(0, -1), r * 0.86, r * 0.42)
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -1), top[9], top[0], top[1]]), Color(GOLD_LIGHT, 0.85))
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -1), top[1], top[2], top[3]]), Color(GOLD_LIGHT, 0.45))
	draw_polyline(closed(star(center, r, r * 0.48)), Color(1, 1, 1, 0.9), 2.0, true)
	# A glint that blinks out of step on each star.
	var blink := 1.0 if reduced_motion else maxf(0.0, sin(clock * 2.0 - index * 1.7))
	if blink > 0.05:
		var spot := center + Vector2(r * 0.42, -r * 0.55)
		draw_colored_polygon(star(spot, 9.0 * blink, 2.0 * blink, 4), Color(1, 1, 1, blink))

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
