extends Control

signal gifts_landed(count: int)

const Round = preload("res://modes/gift_punch/round.gd")
const Notes = preload("res://modes/gift_punch/notes.gd")
const FONT = preload("res://assets/fonts/village-ui.otf")
const CENTERS := [Vector2(144, 535), Vector2(360, 535), Vector2(576, 535),
	Vector2(144, 885), Vector2(360, 885), Vector2(576, 885)]
const HIT_SIZE := Vector2(196, 204)
const BAG := Vector2(360, 346)
const GOLD := Color("#ffe29e")
const CREAM := Color("#fff1d2")
const COLORS := [Color("#a93855"), Color("#18766e"), Color("#365d9f"), Color("#9a621c"), Color("#53667d")]
const RIBBONS := [Color("#ffb194"), Color("#a3f2cf"), Color("#afcbff"), Color("#ffe19b"), Color("#a8c6d8")]
const IMPACT_MS := 220
const BURST_MS := 320

var round_data: Round
var reduced_effects := false
var now := 0
var displayed_gifts := 0
var flights: Array[Dictionary] = []
var frost: Array[Dictionary] = []
var impacts: Array[Dictionary] = []
var arrival_at := -1000
var arrival_count := 0
var miss_at := -1000
var miss_point := Vector2.ZERO
var combo_break_at := -1000
var streak_at := -1000
var streak_count := 0
var box_styles: Array[StyleBoxFlat] = []
var lid_styles: Array[StyleBoxFlat] = []
var paper: StyleBoxFlat
var counter: StyleBoxFlat

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index in range(COLORS.size()):
		box_styles.append(surface(COLORS[index].darkened(0.15), RIBBONS[index], 19))
		lid_styles.append(surface(COLORS[index].lightened(0.10), RIBBONS[index], 12))
	paper = surface(Color("#f6ecd5"), Color("#fff9e7"), 12)
	counter = surface(Color("#20233f"), Color("#d5d4e26e"), 10)

func reset(data: Round) -> void:
	round_data = data
	flights.clear()
	frost.clear()
	impacts.clear()
	displayed_gifts = 0
	arrival_count = 0
	arrival_at = -1000
	miss_at = -1000
	combo_break_at = -1000
	streak_at = -1000
	advance(0)

func target_at(where: Vector2) -> Round.Gift:
	for gift in round_data.active:
		if Rect2(CENTERS[gift.slot] - HIT_SIZE * 0.5, HIT_SIZE).has_point(where):
			return gift
	return null

func seal_open(gift: Round.Gift) -> void:
	flights.append({"gift": gift, "start": gift.last_hit_ms, "duration": 420 + 38 * (gift.required_hits - 1)})

func strike(point: Vector2, gift: Round.Gift, combo: int) -> void:
	var opened := gift.hits == gift.required_hits
	if impacts.size() >= 16:
		impacts.pop_front()
	impacts.append({"point": point, "start": gift.last_hit_ms, "duration": BURST_MS if opened else IMPACT_MS,
		"opened": opened, "ribbon": RIBBONS[gift.required_hits - 1],
		"rotation": gift.hits * 0.73 + gift.slot * 0.39})
	if combo % 10 == 0:
		streak_at = gift.last_hit_ms
		streak_count = combo
		combo_break_at = -1000

func freeze(gift: Round.Gift, at_ms: int) -> void:
	frost.append({"gift": gift, "start": at_ms})

func mark_miss(point: Vector2, at_ms: int, broken: bool) -> void:
	miss_point = point
	miss_at = at_ms
	if broken:
		combo_break_at = at_ms
		streak_at = -1000

func advance(at_ms: int) -> void:
	now = at_ms
	var landed := 0
	for index in range(flights.size() - 1, -1, -1):
		var flight := flights[index]
		if now >= flight.start + flight.duration:
			var box: Round.Gift = flight.gift
			arrival_count = arrival_count + box.required_hits if now - arrival_at < 140 else box.required_hits
			arrival_at = now
			displayed_gifts += box.required_hits
			landed += box.required_hits
			flights.remove_at(index)
	if landed > 0:
		gifts_landed.emit(landed)
	for index in range(frost.size() - 1, -1, -1):
		if now >= frost[index].start + 280:
			frost.remove_at(index)
	for index in range(impacts.size() - 1, -1, -1):
		if now >= impacts[index].start + impacts[index].duration:
			impacts.remove_at(index)
	queue_redraw()

func settled() -> bool:
	return flights.is_empty() and frost.is_empty()

func _draw() -> void:
	if round_data == null:
		return
	if not reduced_effects:
		for i in range(24):
			var x := fposmod(37.0 + i * 143.0 + sin(now * 0.001 + i) * 21.0, 720.0)
			var y := fposmod(i * 163.0 + now * (0.026 + (i % 3) * 0.007), 960.0) + 228.0
			draw_circle(Vector2(x, y), 1.2 + (i % 3) * 0.7, Color(0.82, 0.91, 1.0, 0.52), true, -1.0, true)
	draw_bag()
	for item in frost:
		var box: Round.Gift = item.gift
		var progress := clampf((now - item.start) / 280.0, 0.0, 1.0)
		if progress < 0.6:
			draw_box(box, true, 1.0 - progress * 0.68)
		if not reduced_effects:
			draw_burst(CENTERS[box.slot], Color("#a8dbf2"), progress, 1.2)
	for flight in flights:
		draw_flight(flight)
	for box in round_data.active:
		draw_box(box)
	for hit in impacts:
		draw_impact(hit)
	var miss_age := now - miss_at
	if not reduced_effects and miss_age >= 0 and miss_age < 180:
		draw_arc(miss_point, 13.0 + miss_age * 0.14, 0.0, TAU, 22,
			Color(1.0, 0.65, 0.63, 0.7 * (1.0 - miss_age / 180.0)), 3.0, true)
	var break_age := now - combo_break_at
	if break_age >= 0 and break_age < 760:
		centered("콤보 끊김", Vector2(360, 1070), 32, Color("#ffbea8"))
	var streak_age := now - streak_at
	if streak_age >= 0 and streak_age < 600:
		var fade := clampf((600.0 - streak_age) / 190.0, 0.0, 1.0)
		centered("%d 콤보!" % streak_count, Vector2(360, 1070 - minf(streak_age, 110.0) * 0.12),
			42, Color(GOLD, fade))

func draw_bag() -> void:
	var since := now - arrival_at
	var pop := 0.0 if reduced_effects else clampf(1.0 - since / 240.0, 0.0, 1.0)
	var fullness := float(displayed_gifts) / (displayed_gifts + 14.0)
	var bounce := sin(PI * pop)
	var anchor := BAG + Vector2(0, -bounce * 15.0 + fullness * 7.0)
	if not reduced_effects and pop > 0.0:
		draw_arc(anchor + Vector2(0, 12), 48.0 + (1.0 - pop) * 48.0, PI, TAU, 28,
			Color(GOLD, pop * 0.77), 2.5 + 2.2 * pop, true)
		draw_burst(anchor + Vector2(0, -12), GOLD, 1.0 - pop, 0.62)
	draw_set_transform(anchor, 0.0, Vector2(1.0 + pop * 0.21 + fullness * 0.86,
		1.0 - pop * 0.13 + bounce * 0.13 + fullness * 0.44))
	draw_circle(Vector2(0, 7), 41, Color("#08122bb4"), true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-24, -31), Vector2(24, -31),
		Vector2(17, -9), Vector2(-17, -9)]), Color("#896636"))
	var visible_gifts := mini(5, ceili(displayed_gifts / 4.0))
	for i in range(visible_gifts):
		var x := (i - (visible_gifts - 1) * 0.5) * 12.0
		var y := -26.0 - fullness * 10.0 - (i % 2) * 8.0
		draw_parcel(Vector2(x, y), COLORS[i % 4], RIBBONS[i % 4], 0.46)
	var sack := PackedVector2Array([Vector2(-15, -15), Vector2(-29, 0), Vector2(-36, 19),
		Vector2(-31, 32), Vector2(-21, 40), Vector2(21, 40), Vector2(31, 32),
		Vector2(36, 19), Vector2(29, 0), Vector2(15, -15)])
	draw_colored_polygon(sack, Color("#a0394b"))
	sack.append(sack[0])
	draw_polyline(sack, Color("#f9cb91"), 2.0, true)
	draw_line(Vector2(-27, 14), Vector2(-23, 25), Color("#d76362"), 3.0, true)
	draw_line(Vector2(-20, -13), Vector2(19, -13), GOLD, 6.0, true)
	draw_line(Vector2(14, -13), Vector2(28, 1), GOLD, 3.0, true)
	draw_line(Vector2(14, -13), Vector2(29, -22), GOLD, 3.0, true)
	draw_set_transform(Vector2.ZERO)
	if since < 470:
		centered("+%d" % arrival_count, BAG + Vector2(80, -20 - since * 0.054), 34,
			Color(GOLD, 1.0 - since / 470.0))

func draw_box(box: Round.Gift, frozen := false, opacity := 1.0) -> void:
	var elapsed := now - box.last_hit_ms
	var impact := clampf(1.0 - elapsed / 145.0, 0.0, 1.0) if not frozen else 0.0
	var spawn := clampf((now - box.spawned_ms) / 120.0, 0.0, 1.0)
	var center: Vector2 = CENTERS[box.slot]
	var index := 4 if frozen else box.required_hits - 1
	var ribbon: Color = RIBBONS[index]
	var compression := 0.0 if reduced_effects else impact * impact
	var spring := sin(PI * impact) * impact if not reduced_effects else 0.0
	var scale_at := (0.82 + 0.18 * spawn) if not reduced_effects else 1.0
	draw_set_transform(center + Vector2(0, compression * 10.0 - spring * 4),
		spring * (0.067 if box.hits % 2 == 0 else -0.067),
		Vector2(scale_at * (1.0 + compression * 0.12 - spring * 0.04),
			scale_at * (1.0 - compression * 0.17 + spring * 0.13)))
	draw_style_box(box_styles[index], Rect2(-91, -57, 182, 143))
	draw_rect(Rect2(-11, -59, 22, 137), Color(ribbon, 0.35))
	draw_style_box(lid_styles[index], Rect2(-96, -76, 192, 35))
	draw_arc(Vector2(-15, -79), 16, 0.1, TAU - 0.3, 17, ribbon, 5, true)
	draw_arc(Vector2(15, -79), 16, -2.9, 3.0, 17, ribbon, 5, true)
	draw_set_transform(center)
	draw_style_box(paper, Rect2(-68, -54, 136, 89))
	Notes.draw_glyph(self, Vector2(0, -21), box.required_hits, 49)
	centered(Notes.NAMES[box.required_hits - 1], Vector2(0, 18), 24, Notes.INK)
	var counter_width := 26.0 * box.required_hits + 14.0
	draw_style_box(counter, Rect2(-counter_width * 0.5, 41, counter_width, 23))
	var offset := -13.0 * (box.required_hits - 1)
	for i in range(box.required_hits):
		var x := offset + 26.0 * i
		var tick_color := GOLD if i < box.hits else Color("#9ba7c0")
		draw_polyline(PackedVector2Array([Vector2(x - 8, 48), Vector2(x, 58), Vector2(x + 8, 47)]),
			tick_color, 4.0, true)
	var remaining := clampf(float(box.deadline_ms - now) / (box.deadline_ms - box.spawned_ms), 0.0, 1.0)
	draw_line(Vector2(-79, 74), Vector2(79, 74), Color("#10172e"), 6.0, true)
	if not frozen and remaining > 0:
		draw_line(Vector2(-79, 74), Vector2(-79 + 158.0 * remaining, 74),
			GOLD if remaining < 0.25 else ribbon, 6.0, true)
	if opacity < 1.0:
		draw_rect(Rect2(-96, -96, 192, 182), Color(0.20, 0.30, 0.42, (1.0 - opacity) * 0.94))
	draw_set_transform(Vector2.ZERO)

func draw_impact(hit: Dictionary) -> void:
	var age := clampf((now - hit.start) / float(hit.duration), 0.0, 1.0)
	var fade := 1.0 - age
	var travel := 1.0 - pow(1.0 - age, 3)
	var point: Vector2 = hit.point
	var opened: bool = hit.opened
	if reduced_effects:
		draw_arc(point, 14.0 + 15.0 * travel, 0.0, TAU, 16, Color(GOLD, fade * 0.65), 2.0, true)
		return
	var tint: Color = GOLD if opened else hit.ribbon
	var radius := (17.0 + 86.0 * travel) if opened else (9.0 + 39.0 * travel)
	draw_arc(point, radius, 0.0, TAU, 32, Color(tint, fade * 0.92), 1.5 + 4.8 * fade, true)
	if opened:
		draw_arc(point, radius * 0.73, 0.0, TAU, 24, Color(CREAM, fade * fade * 0.77), 3.5, true)
	var rays := 10 if opened else 5
	for i in range(rays):
		var ray := Vector2.from_angle(hit.rotation + TAU * i / rays)
		var reach := radius * (0.86 + (i % 3) * 0.17)
		var start := point + ray * reach
		var tail := (9.0 + 13.0 * fade) if opened else (5.0 + 6.0 * fade)
		draw_line(start, start + ray * tail, Color(tint, fade * 0.92), 2.0 + fade * 2.0, true)
		if opened and i % 2 == 0:
			draw_circle(start + ray * (tail + 8.0), fade * 3.0, Color(CREAM, fade), true, -1.0, true)

func draw_flight(flight: Dictionary) -> void:
	var box: Round.Gift = flight.gift
	var from: Vector2 = CENTERS[box.slot]
	var since: float = now - flight.start
	var progress := clampf(since / float(flight.duration), 0.0, 1.0)
	if progress < 0.38:
		var lift := progress / 0.38
		draw_set_transform(from + Vector2(42.0 * lift, -57.0 - 72.0 * sin(lift * PI * 0.5)), 0.75 * lift,
			Vector2.ONE * (1.0 - 0.56 * lift))
		draw_style_box(lid_styles[box.required_hits - 1], Rect2(-73, -12, 146, 26))
		draw_set_transform(Vector2.ZERO)
	for i in range(box.required_hits):
		if since < i * 38.0:
			continue
		var phase := clampf((since - i * 38.0) / 420.0, 0.0, 1.0)
		if phase >= 1.0:
			continue
		var sway := (float(i) - (box.required_hits - 1) * 0.5) * 67.0 * sin(phase * PI)
		var point := from.lerp(BAG, phase) + Vector2(sway, -93.0 * sin(phase * PI))
		var scale_at := 0.72 + 0.83 * sin(phase * PI)
		if not reduced_effects and phase > 0.08:
			var streak := point.direction_to(from) * (11.0 + 37.0 * sin(phase * PI))
			draw_line(point, point + streak, Color(GOLD, 0.64 * sin(phase * PI)), 9.0 * scale_at, true)
		draw_set_transform(point, sin(phase * PI) * 0.31, Vector2.ONE * scale_at)
		var tint: Color = RIBBONS[box.required_hits - 1]
		draw_parcel(Vector2.ZERO, COLORS[box.required_hits - 1], tint)
		draw_set_transform(Vector2.ZERO)

func draw_parcel(center: Vector2, wrap: Color, ribbon: Color, factor := 1.0) -> void:
	var body := Rect2(center + Vector2(-21, -14) * factor, Vector2(42, 34) * factor)
	draw_rect(body, wrap)
	draw_rect(body, ribbon, false, 2.0 * factor)
	draw_rect(Rect2(center + Vector2(-24, -20) * factor, Vector2(48, 10) * factor), wrap.lightened(0.24))
	draw_rect(Rect2(center + Vector2(-5, -20) * factor, Vector2(10, 40) * factor), ribbon)

func draw_burst(center: Vector2, tint: Color, progress: float, radius: float) -> void:
	for i in range(10):
		var ray := Vector2.from_angle(TAU * i / 10.0)
		var point := center + ray * (42.0 + 85.0 * progress) * radius
		draw_line(point, point + ray * (12.0 * (1.0 - progress) + 3.0),
			Color(tint, (1.0 - progress) * 0.86), 3.0, true)

func centered(value: String, center: Vector2, px: int, ink: Color) -> void:
	var width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(FONT, center + Vector2(-width * 0.5, px * 0.34), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)

func surface(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	return style
