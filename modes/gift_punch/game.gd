extends Control

const Round = preload("res://modes/gift_punch/round.gd")
const Board = preload("res://modes/gift_punch/board.gd")
const Records = preload("res://modes/gift_punch/records.gd")
const UI_FONT = preload("res://assets/fonts/village-ui.otf")
const TAP_SOUND = preload("res://assets/audio/punch-hit.ogg")
const OPEN_SOUND = preload("res://assets/audio/punch-open.ogg")
const LAND_SOUND = preload("res://assets/audio/punch-land.ogg")
const FROST_SOUND = preload("res://assets/audio/snow.ogg")
const MenuNavigation = preload("res://modes/menu_navigation.gd")
const SETTINGS := "user://settings.cfg"
const CREAM := Color("#fff1d2")
const GOLD := Color("#ffd299")
const MUTED := Color("#c7d8ef")
const RED := Color("#ac3d56")
const CLOCK_WIDTH := 620.0
const OPEN_VIBRATION_MS := 93

enum State { PLAYING, PAUSED, CLEARING, RESULTS }

@onready var board: Board = $Board
var data: Round
var records: Records
var state := State.PLAYING
var started_ms := 0
var paused_at_ms := 0
var contacts: Dictionary = {}
var audio: Array[AudioStreamPlayer] = []
var sound_cursor := 0
var vibration_enabled := true
var vibration_until := 0
var web_navigator: JavaScriptObject
var web_activation: JavaScriptObject
var web_open_pattern: JavaScriptObject
var pending_vibration: Dictionary = {}
var web_document: JavaScriptObject
var web_visibility_callback: JavaScriptObject
var pause_button: Button
var timer: Label
var tally: Label
var combo_label: Label
var clock_fill: ColorRect
var hint: Label
var veil: ColorRect
var panel: PanelContainer
var popup_title: Label
var summary: Label
var detail: Label
var hall_record: Label
var primary: Button
var vibration_controls: HBoxContainer
var vibration_switch: Button
var vibration_test: Button

func _ready() -> void:
	var ui_theme := Theme.new()
	ui_theme.default_font = UI_FONT
	theme = ui_theme
	var settings := ConfigFile.new()
	if settings.load(SETTINGS) == OK:
		vibration_enabled = settings.get_value("accessibility", "vibration", true)
		board.reduced_effects = settings.get_value("accessibility", "reduced_effects", false)
	if OS.has_feature("web"):
		if str(JavaScriptBridge.eval("typeof navigator.vibrate")) == "function":
			web_navigator = JavaScriptBridge.get_interface("navigator")
			web_activation = web_navigator.userActivation
			web_open_pattern = JavaScriptBridge.create_object("Array", 43, 19, 31)
		web_document = JavaScriptBridge.get_interface("document")
		if web_document != null:
			web_visibility_callback = JavaScriptBridge.create_callback(on_web_visibility)
			web_document.addEventListener("visibilitychange", web_visibility_callback)
	for i in range(7):
		var player := AudioStreamPlayer.new()
		add_child(player)
		audio.append(player)
	board.gifts_landed.connect(on_gifts_landed)
	records = Records.new()
	build_ui()
	start_round()

func _exit_tree() -> void:
	if web_document != null and web_visibility_callback != null:
		web_document.removeEventListener("visibilitychange", web_visibility_callback)
	if data != null:
		vibrate(0)
	for player in audio:
		player.stop()

func start_round() -> void:
	data = Round.new()
	data.punched.connect(on_punched)
	data.expired.connect(on_expired)
	board.reset(data)
	contacts.clear()
	pending_vibration.clear()
	for player in audio:
		player.stop()
	started_ms = Time.get_ticks_msec()
	paused_at_ms = 0
	state = State.PLAYING
	veil.hide()
	panel.hide()
	pause_button.show()
	hint.show()
	if get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_get_focus_owner().release_focus()
	update_hud(0)

func elapsed() -> int:
	return Time.get_ticks_msec() - started_ms

func _process(_delta: float) -> void:
	if state not in [State.PLAYING, State.CLEARING]:
		return
	var at := elapsed()
	if state == State.PLAYING:
		data.advance(at)
		if data.finished:
			state = State.CLEARING
			contacts.clear()
			pause_button.hide()
			hint.hide()
	board.advance(at)
	update_hud(at)
	if state == State.CLEARING and board.settled():
		show_results()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (not event.pressed or event.canceled):
		contacts.erase(event.index)
		if event.canceled:
			pending_vibration.clear()
		else:
			flush_vibration()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		contacts.erase("mouse")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if state in [State.PLAYING, State.PAUSED]:
			get_viewport().set_input_as_handled()
			pause_or_continue()
		return
	if state != State.PLAYING:
		return
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		punch_at(event.position, event.index)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		punch_at(event.position, "mouse")

func punch_at(where: Vector2, contact: Variant) -> void:
	if contacts.has(contact):
		return
	contacts[contact] = true
	var point := board.get_global_transform_with_canvas().affine_inverse() * where
	var at := elapsed()
	if point.y < 182 or at > Round.DURATION_MS:
		return
	var gift := board.target_at(point)
	if data.tap(gift, at):
		board.strike(point, gift, data.combo)
		hint.hide()
	else:
		var broken := data.miss(at)
		board.mark_miss(point, at, broken)
		if broken:
			play_sound(TAP_SOUND, -21.0, 0.58)
	update_combo()
	board.queue_redraw()
	get_viewport().set_input_as_handled()

func on_punched(gift: Round.Gift, opened: bool) -> void:
	if opened:
		board.seal_open(gift)
		play_sound(OPEN_SOUND, -5.5, 0.96 + 0.045 * gift.required_hits)
		hit_vibration(OPEN_VIBRATION_MS, 0.86, web_open_pattern)
	else:
		play_sound(TAP_SOUND, -4.5, 0.95 + 0.12 * gift.hits)
		hit_vibration(24 + 3 * gift.hits, 0.38 + 0.08 * gift.hits)

func on_gifts_landed(count: int) -> void:
	play_sound(LAND_SOUND, -16.0, 1.0 + minf(count, 5) * 0.07)

func on_expired(gift: Round.Gift) -> void:
	board.freeze(gift, data.time_ms)
	if data.time_ms <= Round.DURATION_MS:
		play_sound(FROST_SOUND, -23.0, 1.07)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_node_ready():
		pause_round()

func on_web_visibility(_arguments: Array) -> void:
	if bool(web_document.hidden):
		pause_round()

func pause_or_continue() -> void:
	if state == State.PAUSED:
		started_ms = Time.get_ticks_msec() - paused_at_ms
		state = State.PLAYING
		veil.hide()
		panel.hide()
		pause_button.show()
		return
	pause_round()

func pause_round() -> void:
	if state != State.PLAYING or data == null:
		return
	paused_at_ms = elapsed()
	data.advance(paused_at_ms)
	board.advance(paused_at_ms)
	update_hud(paused_at_ms)
	if data.finished:
		state = State.CLEARING
		pause_button.hide()
		hint.hide()
		return
	state = State.PAUSED
	contacts.clear()
	pending_vibration.clear()
	for player in audio:
		player.stop()
	vibrate(0)
	pause_button.hide()
	show_panel("잠깐 쉬기", "", "상자는 지금 모습 그대로 기다려요.", "", "이어서 하기")

func show_results() -> void:
	state = State.RESULTS
	var improved := data.gifts > records.best_gifts
	var saved := records.submit(data.gifts) == OK
	var headline := "새 최고기록!" if improved and saved else "시간 종료!"
	var points := "%d점 · 연 상자 %d개 · 최대 %d콤보" % [
		data.gifts * Round.POINTS_PER_GIFT, data.opened_boxes, data.best_combo]
	var best := "최고기록  선물 %d개" % records.best_gifts if saved else "기록을 저장하지 못했어요."
	show_panel(headline, "선물 %d개" % data.gifts, points, best, "다시 도전")

func show_panel(title: String, result: String, body: String, best: String, action: String) -> void:
	popup_title.text = title
	summary.text = result
	summary.visible = not result.is_empty()
	detail.text = body
	hall_record.text = best
	hall_record.visible = not best.is_empty()
	vibration_controls.visible = state == State.PAUSED
	primary.text = action
	veil.show()
	panel.show()
	primary.grab_focus()

func select_primary() -> void:
	if state == State.PAUSED:
		pause_or_continue()
	elif state == State.RESULTS:
		start_round()

func update_hud(at: int) -> void:
	var remaining := maxi(0, Round.DURATION_MS - at)
	timer.text = "%02d초" % ceili(remaining / 1000.0)
	timer.add_theme_color_override("font_color", GOLD if remaining > 5000 else Color("#ffb59e"))
	tally.text = "선물 %d개 · %d점" % [board.displayed_gifts, board.displayed_gifts * Round.POINTS_PER_GIFT]
	clock_fill.size.x = CLOCK_WIDTH * remaining / Round.DURATION_MS
	clock_fill.color = GOLD if remaining > 5000 else RED
	update_combo()

func update_combo() -> void:
	combo_label.text = "%d 콤보" % data.combo
	combo_label.add_theme_color_override("font_color", GOLD if data.combo > 0 else MUTED)

func play_sound(stream: AudioStream, db: float, pitch: float) -> void:
	var player := audio[sound_cursor]
	sound_cursor = (sound_cursor + 1) % audio.size()
	player.stream = stream
	player.volume_db = db
	player.pitch_scale = pitch
	player.play()

func supports_vibration() -> bool:
	return web_navigator != null or OS.get_name() in ["Android", "iOS"]

func hit_vibration(duration: int, strength: float, pattern: JavaScriptObject = null) -> void:
	if not vibration_enabled:
		return
	# A fresh browser page can unlock vibration only after the first finger lifts.
	if web_activation != null and not bool(web_activation.hasBeenActive):
		if duration >= pending_vibration.get("duration", 0):
			pending_vibration = {"duration": duration, "strength": strength, "pattern": pattern,
				"deadline": Time.get_ticks_msec() + 300}
		return
	vibrate(duration, strength, pattern)

func flush_vibration() -> void:
	if pending_vibration.is_empty():
		return
	var pending := pending_vibration
	pending_vibration = {}
	if state == State.PLAYING and Time.get_ticks_msec() <= pending.deadline:
		vibrate(pending.duration, pending.strength, pending.pattern)

func vibrate(duration: int, strength := 1.0, pattern: JavaScriptObject = null) -> bool:
	if (duration > 0 and not vibration_enabled) or (duration == 0 and vibration_until == 0):
		return false
	var end := Time.get_ticks_msec() + duration
	if duration > 0 and end < vibration_until:
		return false
	if web_navigator != null:
		if not bool(web_navigator.vibrate(pattern if pattern != null else duration)):
			return false
	elif OS.get_name() in ["Android", "iOS"]:
		Input.vibrate_handheld(duration, strength)
	else:
		return false
	vibration_until = end if duration > 0 else 0
	return true

func update_vibration_controls() -> void:
	vibration_switch.disabled = not supports_vibration()
	vibration_switch.text = "진동 미지원" if vibration_switch.disabled else ("진동 켬" if vibration_enabled else "진동 끔")
	vibration_test.disabled = vibration_switch.disabled or not vibration_enabled

func toggle_vibration() -> void:
	vibration_enabled = not vibration_enabled
	if not vibration_enabled:
		pending_vibration.clear()
		vibrate(0)
	var settings := ConfigFile.new()
	settings.load(SETTINGS)
	settings.set_value("accessibility", "vibration", vibration_enabled)
	settings.save(SETTINGS)
	update_vibration_controls()

func try_vibration() -> void:
	detail.text = "진동 요청을 보냈어요." if vibrate(OPEN_VIBRATION_MS, 0.86, web_open_pattern) else "진동을 시작하지 못했어요."

func build_ui() -> void:
	var hud := Panel.new()
	hud.position = Vector2(26, 28)
	hud.size = Vector2(668, 143)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_theme_stylebox_override("panel", style(Color("#131a34f6"), Color("#7386ac"), 24))
	add_child(hud)
	var nameplate := text_label("선물펀치", 36, CREAM)
	nameplate.position = Vector2(24, 12)
	hud.add_child(nameplate)
	timer = text_label("", 43, GOLD, true)
	timer.position = Vector2(244, 13)
	timer.size.x = 184
	hud.add_child(timer)
	tally = text_label("", 27, MUTED)
	tally.position = Vector2(25, 66)
	hud.add_child(tally)
	combo_label = text_label("", 31, MUTED, true)
	combo_label.position = Vector2(339, 65)
	combo_label.size.x = 176
	hud.add_child(combo_label)
	pause_button = menu_button("쉬기", false)
	pause_button.position = Vector2(523, 17)
	pause_button.size = Vector2(122, 75)
	pause_button.pressed.connect(pause_or_continue)
	hud.add_child(pause_button)
	var clock_bar := ColorRect.new()
	clock_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_bar.position = Vector2(24, 116)
	clock_bar.size = Vector2(CLOCK_WIDTH, 8)
	clock_bar.color = Color("#364466")
	hud.add_child(clock_bar)
	clock_fill = ColorRect.new()
	clock_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_fill.size = clock_bar.size
	clock_bar.add_child(clock_fill)
	hint = text_label("상자를 두드려 선물을 모아요.", 27, CREAM, true)
	hint.position = Vector2(40, 1120)
	hint.size = Vector2(640, 60)
	hint.add_theme_color_override("font_outline_color", Color("#101731"))
	hint.add_theme_constant_override("outline_size", 12)
	add_child(hint)

	veil = ColorRect.new()
	veil.color = Color("#10152bd6")
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	panel = PanelContainer.new()
	panel.position = Vector2(48, 395)
	panel.size = Vector2(624, 410)
	var panel_style := style(Color("#1a2342"), Color("#97a6c8"), 29)
	panel_style.content_margin_left = 24.0
	panel_style.content_margin_right = 24.0
	panel_style.content_margin_top = 29.0
	panel_style.content_margin_bottom = 26.0
	panel.add_theme_stylebox_override("panel", panel_style)
	add_child(panel)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	popup_title = text_label("", 51, CREAM, true)
	content.add_child(popup_title)
	summary = text_label("", 58, GOLD, true)
	content.add_child(summary)
	detail = text_label("", 28, CREAM, true)
	content.add_child(detail)
	hall_record = text_label("", 27, MUTED, true)
	content.add_child(hall_record)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	content.add_child(actions)
	var back := menu_button("게임 선택", false)
	back.pressed.connect(func(): MenuNavigation.show_picker(get_tree()))
	actions.add_child(back)
	primary = menu_button("", true)
	primary.pressed.connect(select_primary)
	actions.add_child(primary)
	vibration_controls = HBoxContainer.new()
	vibration_controls.add_theme_constant_override("separation", 12)
	content.add_child(vibration_controls)
	vibration_switch = menu_button("", false)
	vibration_switch.pressed.connect(toggle_vibration)
	vibration_controls.add_child(vibration_switch)
	vibration_test = menu_button("진동 테스트", false)
	vibration_test.pressed.connect(try_vibration)
	vibration_controls.add_child(vibration_test)
	update_vibration_controls()

func text_label(value: String, px: int, ink: Color, centered := false) -> Label:
	var element := Label.new()
	element.text = value
	element.add_theme_font_size_override("font_size", px)
	element.add_theme_color_override("font_color", ink)
	element.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		element.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return element

func menu_button(value: String, main: bool) -> Button:
	var element := Button.new()
	element.text = value
	element.custom_minimum_size = Vector2(0, 74)
	element.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	element.add_theme_font_size_override("font_size", 28)
	element.add_theme_stylebox_override("normal", style(RED if main else Color("#2c3b5e"), Color("#8da8cc"), 15))
	element.add_theme_stylebox_override("hover", style(Color("#b44760") if main else Color("#3d5175"), CREAM, 15))
	element.add_theme_stylebox_override("pressed", style(Color("#81223a") if main else Color("#22304f"), GOLD, 15))
	element.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, GOLD, 15))
	for kind in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		element.add_theme_color_override(kind, CREAM)
	return element

func style(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = edge
	result.set_border_width_all(2)
	result.set_corner_radius_all(radius)
	return result
