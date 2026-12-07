extends VBoxContainer

const Chart = preload("res://scripts/rhythm_chart.gd")
const Review = preload("res://scripts/round_review.gd")
const Records = preload("res://scripts/delivery_records.gd")
const COLUMNS := 6
const CELL_HEIGHT := 62.0
const GAP := 8
const GOLD := Color("#ffdd9e")
const ICE := Color("#e4dffb")
const DARK := Color("#241b36")
const BACKS := [Color("#292342"), Color("#684e39"), Color("#b48143")]

signal route_selected(section: Dictionary)

var chart: Chart
var selection: Dictionary = {}
var best: Dictionary = {}
var overview := Label.new()
var scroll := ScrollContainer.new()
var grid := GridContainer.new()
var detail := Label.new()
var selected_button: Button

func _ready() -> void:
	add_theme_constant_override("separation", 12)
	add_line(overview, 23, GOLD)
	var legend := Label.new()
	legend.text = "90% 이상 불빛 · 95% 이상 별"
	add_line(legend, 18, ICE)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	grid.columns = COLUMNS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	scroll.add_child(grid)
	add_line(detail, 22, ICE)

func add_line(label: Label, font_size: int, ink: Color) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	add_child(label)

func configure(song: Chart, scores: Dictionary, preferred: int) -> void:
	chart = song
	best = scores
	selected_button = null
	selection.clear()
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var stats := Review.measure_stats(chart)
	var lights := 0
	var stars := 0
	var eligible := 0
	var available := PackedInt32Array()
	var group := ButtonGroup.new()
	for bar in range(stats.size()):
		var accuracy: float = best.get(bar, -1.0)
		var state := Records.milestone(accuracy)
		var playable: bool = stats[bar]["notes"] > 0
		if playable:
			eligible += 1
			lights += int(state >= 1)
			stars += int(state == 2)
			available.append(bar)
		add_cell(bar, accuracy, state, playable, group)
	var rows := ceili(stats.size() / float(COLUMNS))
	scroll.custom_minimum_size.y = minf(485.0, rows * CELL_HEIGHT + maxi(0, rows - 1) * GAP)
	overview.text = "%s  ·  불빛 %d/%d  ·  별 %d" % [chart.title, lights, eligible, stars]
	scroll.scroll_vertical = 0
	if available.is_empty():
		detail.text = "연주할 마디가 없어요."
		route_selected.emit(selection)
		return
	if not available.has(preferred):
		preferred = available[0]
		for bar in available:
			if Records.milestone(best.get(bar, -1.0)) < 2:
				preferred = bar
				break
	select_bar(grid.get_child(preferred), preferred)

func add_cell(bar: int, accuracy: float, state: int, playable: bool, group: ButtonGroup) -> void:
	var cell := Button.new()
	var mark := "—" if accuracy < 0.0 else "%d%%" % floori(accuracy)
	if state == 2:
		mark = "★ " + mark
	cell.text = "%d\n%s" % [bar + 1, mark if playable else "쉼"]
	cell.disabled = not playable
	cell.toggle_mode = true
	cell.button_group = group
	cell.custom_minimum_size.y = CELL_HEIGHT
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_font_size_override("font_size", 20)
	var fill: Color = BACKS[state]
	var edge := GOLD if state > 0 else Color("#7e719d")
	var ink := DARK if state == 2 else GOLD if state == 1 else ICE
	cell.add_theme_color_override("font_color", ink)
	cell.add_theme_color_override("font_pressed_color", DARK)
	cell.add_theme_color_override("font_hover_color", ink)
	cell.add_theme_color_override("font_focus_color", ink)
	cell.add_theme_stylebox_override("normal", window_style(fill, edge))
	cell.add_theme_stylebox_override("hover", window_style(fill.lightened(0.10), edge))
	cell.add_theme_stylebox_override("pressed", window_style(Color("#e1d8fb"), Color("#fff1d3"), 3))
	cell.add_theme_stylebox_override("focus", window_style(Color.TRANSPARENT, ICE, 3))
	cell.add_theme_stylebox_override("disabled", window_style(Color("#232338"), Color("#403850")))
	cell.pressed.connect(select_bar.bind(cell, bar))
	grid.add_child(cell)

func select_bar(cell: Button, bar: int) -> void:
	if selected_button != null and selected_button != cell:
		selected_button.set_pressed_no_signal(false)
	cell.set_pressed_no_signal(true)
	selected_button = cell
	selection = Review.section_for_bar(chart, bar)
	var accuracy: float = best.get(bar, -1.0)
	var status := "첫 연습" if accuracy < 0.0 else "최고 %.1f%%" % accuracy
	match Records.milestone(accuracy):
		0:
			if accuracy >= 0.0:
				status += "  ·  불빛까지 %.1f%%p" % (Records.LIGHT_ACCURACY - accuracy)
		1:
			status += "  ·  별까지 %.1f%%p" % (Records.STAR_ACCURACY - accuracy)
		2:
			status += "  ·  별을 받았어요"
	detail.text = "%d마디  ·  %s" % [bar + 1, status]
	route_selected.emit(selection)

func focus_selection() -> void:
	if selected_button != null:
		selected_button.grab_focus()

func window_style(fill: Color, edge: Color, border := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border)
	style.corner_radius_top_left = 17
	style.corner_radius_top_right = 17
	style.corner_radius_bottom_left = 7
	style.corner_radius_bottom_right = 7
	return style
