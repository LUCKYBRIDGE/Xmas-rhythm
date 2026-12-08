extends VBoxContainer

const Chart = preload("res://scripts/rhythm_chart.gd")
const Review = preload("res://scripts/round_review.gd")
const Records = preload("res://scripts/delivery_records.gd")
const COLUMNS := 5
const CELL_HEIGHT := 88.0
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
var instruction := Label.new()
var scroll := ScrollContainer.new()
var grid := GridContainer.new()
var detail := Label.new()
var selected_button: Button
var anchor := -1
var playable_bars := PackedInt32Array()
var scroll_contact := -1
var scroll_touch_y := 0.0
var scroll_before_touch := 0
var touch_scrolling := false

func _ready() -> void:
	add_theme_constant_override("separation", 12)
	add_line(overview, 24, GOLD)
	var legend := Label.new()
	legend.text = "90% 이상 불빛 · 95% 이상 별"
	add_line(legend, 21, ICE)
	add_line(instruction, 24, ICE)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	grid.columns = COLUMNS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	scroll.add_child(grid)
	add_line(detail, 24, GOLD)

func add_line(label: Label, font_size: int, ink: Color) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	add_child(label)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled and scroll_contact < 0 and scroll.get_global_rect().has_point(event.position):
			scroll_contact = event.index
			scroll_touch_y = event.position.y
			scroll_before_touch = scroll.scroll_vertical
			touch_scrolling = false
		elif event.index == scroll_contact and (not event.pressed or event.canceled):
			scroll_contact = -1
			if touch_scrolling:
				get_viewport().set_input_as_handled()
			touch_scrolling = false
	elif event is InputEventScreenDrag and event.index == scroll_contact:
		var distance: float = event.position.y - scroll_touch_y
		if touch_scrolling or absf(distance) >= 14.0:
			touch_scrolling = true
			scroll.scroll_vertical = scroll_before_touch - roundi(distance)
			get_viewport().set_input_as_handled()

func configure(song: Chart, scores: Dictionary, preferred: Dictionary = {}) -> void:
	chart = song
	best = scores
	selected_button = null
	selection.clear()
	anchor = -1
	playable_bars.clear()
	scroll_contact = -1
	touch_scrolling = false
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var stats := Review.measure_stats(chart)
	var lights := 0
	var stars := 0
	for bar in range(stats.size()):
		var accuracy: float = best.get(bar, -1.0)
		var state := Records.milestone(accuracy)
		var playable: bool = stats[bar]["notes"] > 0
		if playable:
			lights += int(state >= 1)
			stars += int(state == 2)
			playable_bars.append(bar)
		add_cell(bar, accuracy, state, playable)
	var rows := ceili(stats.size() / float(COLUMNS))
	scroll.custom_minimum_size.y = minf(448.0, rows * CELL_HEIGHT + maxi(0, rows - 1) * GAP)
	overview.text = "%s  ·  불빛 %d/%d  ·  별 %d" % [chart.title, lights, playable_bars.size(), stars]
	scroll.scroll_vertical = 0
	if playable_bars.is_empty():
		instruction.text = ""
		detail.text = "연주할 마디가 없어요."
		route_selected.emit(selection)
		return
	var first := int(preferred.get("from", -1))
	var last := int(preferred.get("until", 0)) - 1
	if first < 0 or first > last or last >= stats.size():
		first = playable_bars[0]
		for bar in playable_bars:
			if Records.milestone(best.get(bar, -1.0)) < 2:
				first = bar
				break
		last = first
	selected_button = grid.get_child(first)
	show_range(first, last)

func add_cell(bar: int, accuracy: float, state: int, playable: bool) -> void:
	var cell := Button.new()
	var mark := "—" if accuracy < 0.0 else "%d%%" % floori(accuracy)
	if state == 2:
		mark = "★ " + mark
	var summary := mark if playable else "쉼"
	cell.set_meta("summary", summary)
	cell.text = "%d\n%s" % [bar + 1, summary]
	cell.toggle_mode = true
	cell.custom_minimum_size.y = CELL_HEIGHT
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_font_size_override("font_size", 24)
	var fill: Color = BACKS[state]
	var edge := GOLD if state > 0 else Color("#7e719d")
	var ink := DARK if state == 2 else GOLD if state == 1 else ICE
	cell.add_theme_color_override("font_color", ink)
	cell.add_theme_color_override("font_pressed_color", DARK)
	cell.add_theme_color_override("font_hover_pressed_color", DARK)
	cell.add_theme_color_override("font_hover_color", ink)
	cell.add_theme_color_override("font_focus_color", ink)
	cell.add_theme_stylebox_override("normal", window_style(fill, edge))
	cell.add_theme_stylebox_override("hover", window_style(fill.lightened(0.10), edge))
	cell.add_theme_stylebox_override("focus", window_style(Color.TRANSPARENT, ICE, 3))
	cell.pressed.connect(select_bar.bind(cell, bar))
	grid.add_child(cell)

func select_bar(cell: Button, bar: int) -> void:
	selected_button = cell
	cell.grab_focus()
	if anchor < 0:
		anchor = bar
		show_range(bar, bar)
	else:
		var first := mini(anchor, bar)
		var last := maxi(anchor, bar)
		anchor = -1
		show_range(first, last)

func show_range(first: int, last: int) -> void:
	var section := Review.section_for_range(chart, first, last)
	var from: int = section["from"]
	var until: int = section["until"]
	var has_notes := false
	for bar in playable_bars:
		if bar >= from and bar < until:
			has_notes = true
			break
	selection = section if has_notes else {}
	for bar in range(grid.get_child_count()):
		var cell: Button = grid.get_child(bar)
		var selected := bar >= from and bar < until
		var at_edge := selected and (bar == from or bar == until - 1)
		cell.set_pressed_no_signal(selected)
		var caption: String = cell.get_meta("summary")
		if at_edge and until - from > 1:
			caption = "시작" if bar == from else "끝"
		cell.text = "%d\n%s" % [bar + 1, caption]
		if selected:
			var fill := GOLD if at_edge else Color("#cbd9f7")
			var style := window_style(fill, ICE, 2)
			cell.add_theme_stylebox_override("pressed", style)
			cell.add_theme_stylebox_override("hover_pressed", style)
			cell.add_theme_color_override("font_focus_color", DARK)
		else:
			cell.remove_theme_color_override("font_focus_color")
	if anchor >= 0:
		instruction.text = "끝 마디를 누르면 구간이 정해져요."
	elif first != last:
		instruction.text = "다른 마디를 눌러 새 구간을 고르세요."
	else:
		instruction.text = "연습할 첫 마디를 눌러 주세요."
	detail.text = "%s 선택" % Review.section_name(section) if has_notes else "음표가 있는 마디를 포함해 주세요."
	if has_notes and (from != first or until != last + 1):
		detail.text += " · 긴 음표 포함"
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
