extends Control

const Chart = preload("res://scripts/rhythm_chart.gd")
const UI_FONT = preload("res://assets/fonts/village-ui.otf")
const MUSIC_FONT = preload("res://assets/fonts/music.ttf")
const LINE_STEP := 10.0
const BOTTOM_LINE := 92.0
const NATURAL_STEPS := [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6]
const BLACK_KEYS := [1, 3, 6, 8, 10]
const E4_STEP := 37
const PAPER := Color("#17203b")
const INK := Color("#e9e4fc")
const GOLD := Color("#ffd385")

var chart: Chart
var time := 0.0
var panel := StyleBoxFlat.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.bg_color = PAPER
	panel.border_color = Color("#706393")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(19)

func _draw() -> void:
	if chart == null:
		return

	draw_style_box(panel, Rect2(Vector2.ZERO, size))
	var left := 82.0
	var bar_width := (size.x - left - 19.0) * 0.5
	var bar_ticks := chart.beats_per_measure * 2
	var total_ticks := roundi(chart.duration_seconds * 2.0 / chart.beat_seconds)
	var current_tick := clampf(time * 2.0 / chart.beat_seconds, 0.0, total_ticks)
	var last_bar := maxi(0, ceili(total_ticks / float(bar_ticks)) - 1)
	var first_bar := mini(floori(current_tick / bar_ticks), maxi(0, last_bar - 1))
	for i in range(5):
		var y := BOTTOM_LINE - i * LINE_STEP
		draw_line(Vector2(18.0, y), Vector2(size.x - 19.0, y), Color(0.83, 0.78, 0.91, 0.43), 1.2, true)
	draw_string(MUSIC_FONT, Vector2(23.0, BOTTOM_LINE + 7.0), String.chr(0x1D11E), HORIZONTAL_ALIGNMENT_LEFT, -1, 37, INK)
	draw_string(UI_FONT, Vector2(57.0, BOTTOM_LINE - 23.0), str(chart.beats_per_measure), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
	draw_string(UI_FONT, Vector2(57.0, BOTTOM_LINE - 3.0), str(chart.beat_unit), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
	for offset in range(2):
		var bar := first_bar + offset
		var x := left + offset * bar_width
		if bar <= last_bar:
			draw_bar(bar, current_tick, x, bar_width)
		var edge := x + bar_width
		draw_line(Vector2(edge, BOTTOM_LINE - 4.0 * LINE_STEP), Vector2(edge, BOTTOM_LINE), INK, 1.1, true)

func draw_bar(bar: int, current_tick: float, x: float, width: float) -> void:
	var bar_ticks := chart.beats_per_measure * 2
	var start_tick := bar * bar_ticks
	var end_tick := start_tick + bar_ticks
	var local_tick := current_tick - start_tick
	var usable := width - 30.0
	draw_string(UI_FONT, Vector2(x + 8.0, 24.0), "%d마디" % (chart.first_measure + bar + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 17,
		GOLD if local_tick >= 0.0 and local_tick < bar_ticks else INK)
	if local_tick >= 0.0 and local_tick < bar_ticks:
		var position := x + 17.0 + local_tick / bar_ticks * usable
		draw_line(Vector2(position, 33.0), Vector2(position, 118.0), Color(1.0, 0.78, 0.38, 0.36), 2.5, true)

	var accidentals: Dictionary = {}
	for entry in chart.entries:
		if entry.tick < start_tick:
			continue
		if entry.tick >= end_tick:
			break
		var note_x := x + 17.0 + (entry.tick - start_tick) / float(bar_ticks) * usable
		var playing := time >= entry.start and time < entry.finish
		var color := GOLD if playing else INK
		if entry.pitch < 0:
			draw_rest(entry.ticks, note_x, color)
		else:
			var key := entry.pitch % 12
			var step: int = floori(entry.pitch / 12.0) * 7 + NATURAL_STEPS[key] - E4_STEP
			var sharp := key in BLACK_KEYS
			draw_note(entry.ticks, step, note_x, color)
			if sharp != accidentals.get(step, false):
				var center := Vector2(note_x - 15.0, BOTTOM_LINE - step * LINE_STEP * 0.5)
				var symbol := String.chr(0x266F if sharp else 0x266E)
				draw_string(MUSIC_FONT, center + Vector2(-5.5, 3.5), symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, color)
			accidentals[step] = sharp

func draw_note(ticks: int, step: int, x: float, color: Color) -> void:
	var center := Vector2(x, BOTTOM_LINE - step * LINE_STEP * 0.5)
	for ledger in range(-2, step - 1, -2):
		var y := BOTTOM_LINE - ledger * LINE_STEP * 0.5
		draw_line(Vector2(x - 11.0, y), Vector2(x + 11.0, y), color, 1.35, true)
	for ledger in range(10, step + 1, 2):
		var y := BOTTOM_LINE - ledger * LINE_STEP * 0.5
		draw_line(Vector2(x - 11.0, y), Vector2(x + 11.0, y), color, 1.35, true)
	draw_set_transform(center, -0.20, Vector2(1.44 if ticks == 8 else 1.25, 0.80))
	draw_circle(Vector2.ZERO, 6.4, color, true, -1, true)
	if ticks >= 4:
		draw_circle(Vector2.ZERO, 3.8, PAPER, true, -1, true)
	draw_set_transform(Vector2.ZERO)
	if ticks < 8:
		var direction := 1.0 if step >= 4 else -1.0
		var stem := center + Vector2(-direction * 6.0, 0.0)
		var tip := stem + Vector2(0.0, direction * 27.0)
		draw_line(stem, tip, color, 1.7, true)
		if ticks == 1:
			draw_polyline(PackedVector2Array([tip, tip + Vector2(8.0, -direction * 6.0),
				tip + Vector2(9.0, -direction * 13.0)]), color, 2.0, true)
	if ticks in [3, 6]:
		draw_circle(center + Vector2(12.0, -2.0), 2.0, color, true, -1, true)

func draw_rest(ticks: int, x: float, color: Color) -> void:
	var y := BOTTOM_LINE - 2.0 * LINE_STEP
	match ticks:
		1: draw_string(MUSIC_FONT, Vector2(x - 4.5, y + 13.0), String.chr(0x1D13E), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, color)
		2, 3: draw_string(MUSIC_FONT, Vector2(x - 4.5, y + 13.0), String.chr(0x1D13D), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, color)
		4, 6: draw_rect(Rect2(x - 6.0, y - 4.5, 12.0, 4.5), color)
		_: draw_rect(Rect2(x - 6.0, y - LINE_STEP, 12.0, 4.5), color)
	if ticks in [3, 6]:
		draw_circle(Vector2(x + 10.0, y - 3.0), 2.0, color, true, -1, true)
