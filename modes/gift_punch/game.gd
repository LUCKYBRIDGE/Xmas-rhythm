extends Control

const Round = preload("res://modes/gift_punch/round.gd")
const Board = preload("res://modes/gift_punch/board.gd")
const Records = preload("res://modes/gift_punch/records.gd")
const Feel = preload("res://modes/shared/feel.gd")
const GiftWallet = preload("res://modes/shared/gift_wallet.gd")
const UI_FONT = preload("res://assets/fonts/village-ui.otf")
const TAP_SOUND = preload("res://assets/audio/punch-hit.ogg")
const OPEN_SOUND = preload("res://assets/audio/punch-open.ogg")
const LAND_SOUND = preload("res://assets/audio/punch-land.ogg")
const FROST_SOUND = preload("res://assets/audio/snow.ogg")
const COUNT_SOUND = preload("res://assets/audio/count.ogg")
const EXTEND_SOUND = preload("res://assets/audio/great.ogg")
const FANFARE_SOUND = preload("res://assets/audio/perfect.ogg")
const MenuNavigation = preload("res://modes/menu_navigation.gd")
const CREAM := Color("#fff1d2")
const GOLD := Color("#ffd299")
const MUTED := Color("#c7d8ef")
const RED := Color("#ac3d56")
const TIME_BLUE := Color("#9fe8ff")
const CLOCK_WIDTH := 620.0
const READY_STEP_MS := 520
const READY_LEAD_MS := 300
# Medal goals for one round, in gifts. Tuned so a first round reaches bronze.
const MEDALS := [["동메달", 20, Color("#e0a27a")], ["은메달", 45, Color("#dfe7f3")], ["금메달", 75, Color("#ffd76a")]]

enum State { READY, PLAYING, PAUSED, CLEARING, RESULTS }

@onready var board: Board = $Board
var data: Round
var records: Records
var wallet: GiftWallet
var haptics: Feel.Haptics
var shake := Feel.Shake.new()
var state := State.READY
var started_ms := 0
var ready_started_ms := 0
var ready_step := -1
var paused_at_ms := 0
var paused_in_ready := false
var last_second := -1
var run_id := ""
var run_pending := false
var run_token := 0
var settle_when_ready := false
var contacts: Dictionary = {}
var audio: Array[AudioStreamPlayer] = []
var sound_cursor := 0
var web_document: JavaScriptObject
var web_visibility_callback: JavaScriptObject
var pause_button: Button
var timer: Label
var bonus_label: Label
var tally: Label
var combo_label: Label
var clock_fill: ColorRect
var hint: Label
var veil: ColorRect
var panel: PanelContainer
var popup_title: Label
var medal_label: Label
var summary: Label
var detail: Label
var goal_label: Label
var wallet_label: Label
var hall_record: Label
var primary: Button
var world_button: Button
var vibration_controls: HBoxContainer
var vibration_switch: Button
var vibration_test: Button
var bonus_at := -100000

func _ready() -> void:
	preload("res://modes/shared/fonts.gd").install()
	var ui_theme := Theme.new()
	ui_theme.default_font = UI_FONT
	theme = ui_theme
	board.reduced_effects = Feel.load_reduced_effects()
	shake.reduced = board.reduced_effects
	haptics = Feel.Haptics.new()
	wallet = GiftWallet.new()
	if OS.has_feature("web"):
		web_document = JavaScriptBridge.get_interface("document")
		if web_document != null:
			web_visibility_callback = JavaScriptBridge.create_callback(on_web_visibility)
			web_document.addEventListener("visibilitychange", web_visibility_callback)
	for i in range(8):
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
	if state in [State.READY, State.PLAYING, State.PAUSED]:
		wallet.cancel_run(run_id)
	haptics.stop()
	for player in audio:
		player.stop()
		player.stream = null

func start_round() -> void:
	if state in [State.READY, State.PLAYING, State.PAUSED] and not run_id.is_empty():
		wallet.cancel_run(run_id)
	run_id = ""
	run_pending = true
	settle_when_ready = false
	data = Round.new()
	data.punched.connect(on_punched)
	data.expired.connect(on_expired)
	data.extended.connect(on_extended)
	board.reset(data)
	shake.clear()
	contacts.clear()
	for player in audio:
		player.stop()
	started_ms = Time.get_ticks_msec()
	ready_started_ms = started_ms
	ready_step = -1
	paused_at_ms = 0
	last_second = -1
	state = State.READY
	veil.hide()
	panel.hide()
	pause_button.show()
	hint.show()
	hint.text = "상자를 두드려 선물을 모아요. 쉼표는 시간을 늘려요!"
	if get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_get_focus_owner().release_focus()
	run_token += 1
	wallet.start_run("punch", "", on_run_started.bind(run_token))
	update_hud(0)

## Skips the 3-2-1 intro. Tests and quick restarts use it.
func on_run_started(result: Dictionary, token: int) -> void:
	if token != run_token:
		# A reply for a round that was already restarted: release that run.
		if result.get("ok", false):
			wallet.cancel_run(str(result["receipt"]["runId"]))
		return
	run_pending = false
	if result.get("ok", false):
		run_id = str(result["receipt"]["runId"])
	if settle_when_ready:
		settle_when_ready = false
		settle()

func leave_to_picker() -> void:
	if state in [State.READY, State.PLAYING, State.PAUSED]:
		wallet.cancel_run(run_id)
	MenuNavigation.show_picker(get_tree())

func skip_ready() -> void:
	if state == State.READY:
		begin_play()

func begin_play() -> void:
	state = State.PLAYING
	started_ms = Time.get_ticks_msec()
	board.show_countdown("시작!", 0)
	haptics.play("go")

func elapsed() -> int:
	return Time.get_ticks_msec() - started_ms

func _process(delta: float) -> void:
	shake.update(delta)
	board.position = shake.offset()
	board.rotation = shake.rotation()
	if state == State.READY:
		update_ready()
		return
	if state not in [State.PLAYING, State.CLEARING]:
		return
	var at := elapsed()
	if state == State.PLAYING:
		data.advance(at)
		if data.finished:
			finish_play()
		else:
			tick_final_seconds()
	board.advance(at)
	update_hud(at)
	if state == State.CLEARING and board.settled():
		show_results()

func update_ready() -> void:
	# A short lead-in lets the stage settle before "3".
	var since := Time.get_ticks_msec() - ready_started_ms - READY_LEAD_MS
	if since < 0:
		board.advance(since - 3 * READY_STEP_MS)
		return
	var step := since / READY_STEP_MS
	if step != ready_step and step < 3:
		ready_step = step
		board.show_countdown(str(3 - step), since - 3 * READY_STEP_MS)
		play_sound(COUNT_SOUND, -4.0, 1.0)
		haptics.play("count")
	board.advance(since - 3 * READY_STEP_MS)
	if step >= 3:
		begin_play()
		play_sound(COUNT_SOUND, -2.0, 1.5)

func tick_final_seconds() -> void:
	var remaining := data.remaining_ms()
	var second := ceili(remaining / 1000.0)
	if remaining <= 5000 and second != last_second and second > 0:
		last_second = second
		board.mark_final_second()
		play_sound(COUNT_SOUND, -8.0, 1.25 + (5 - second) * 0.06)
		haptics.play("final_second")
	elif remaining > 5000:
		last_second = -1

func finish_play() -> void:
	state = State.CLEARING
	contacts.clear()
	pause_button.hide()
	hint.hide()
	board.show_countdown("끝!", data.time_ms)
	shake.add(0.45)
	haptics.play("time_up")

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (not event.pressed or event.canceled):
		contacts.erase(event.index)
		if not event.canceled:
			haptics.flush()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		contacts.erase("mouse")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if state in [State.READY, State.PLAYING, State.PAUSED]:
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
	# Map through the stage itself, not the shaking board, so hit areas never move.
	var point := get_global_transform_with_canvas().affine_inverse() * where
	var at := elapsed()
	if point.y < 182 or at > data.duration_ms:
		return
	var gift := board.target_at(point)
	if data.tap(gift, at):
		board.strike(point, gift, data.combo)
		hint.hide()
	else:
		var broken := data.miss(at)
		board.mark_miss(point, at, broken)
		if broken:
			play_sound(TAP_SOUND, -18.0, 0.5)
			haptics.play("combo_break")
			shake.add(0.16)
		else:
			haptics.play("miss")
	update_combo()
	board.queue_redraw()
	get_viewport().set_input_as_handled()

func on_punched(gift: Round.Gift, opened: bool) -> void:
	var lift := minf(data.combo, 40) * 0.005
	if opened:
		if gift.rest:
			play_sound(OPEN_SOUND, -5.0, 1.25 + lift)
			haptics.play("rest_open")
			shake.add(0.32)
		else:
			board.seal_open(gift)
			play_sound(OPEN_SOUND, -5.5, 0.96 + 0.045 * gift.required_hits + lift)
			haptics.play("open_%d" % gift.required_hits)
			shake.add(0.16 + 0.07 * gift.required_hits)
	else:
		play_sound(TAP_SOUND, -4.5, 0.95 + 0.12 * gift.hits + lift)
		haptics.play("hit_%d" % gift.hits if gift.hits > 1 else "hit")
		shake.add(0.07)
	if data.combo > 0 and data.combo % 10 == 0:
		haptics.play("combo_tier")
		play_sound(EXTEND_SOUND, -12.0, 1.0 + minf(data.combo, 50) * 0.006)

func on_extended(_gift: Round.Gift, added_ms: int) -> void:
	board.mark_extended()
	bonus_at = data.time_ms
	bonus_label.text = "+%d초" % (added_ms / 1000)
	play_sound(EXTEND_SOUND, -6.0, 1.2)
	last_second = -1

func on_gifts_landed(count: int) -> void:
	play_sound(LAND_SOUND, -16.0, 1.0 + minf(count, 5) * 0.07)

func on_expired(gift: Round.Gift) -> void:
	board.freeze(gift, data.time_ms)
	if data.time_ms <= data.duration_ms:
		play_sound(FROST_SOUND, -23.0, 1.07)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_node_ready():
		pause_round()

func on_web_visibility(_arguments: Array) -> void:
	if bool(web_document.hidden):
		pause_round()

func pause_or_continue() -> void:
	if state == State.PAUSED:
		veil.hide()
		panel.hide()
		pause_button.show()
		if paused_in_ready:
			state = State.READY
			ready_started_ms = Time.get_ticks_msec()
			ready_step = -1
		else:
			started_ms = Time.get_ticks_msec() - paused_at_ms
			state = State.PLAYING
		return
	pause_round()

func pause_round() -> void:
	if state not in [State.PLAYING, State.READY] or data == null:
		return
	paused_in_ready = state == State.READY
	if not paused_in_ready:
		paused_at_ms = elapsed()
		data.advance(paused_at_ms)
		board.advance(paused_at_ms)
		update_hud(paused_at_ms)
		if data.finished:
			finish_play()
			return
	state = State.PAUSED
	contacts.clear()
	for player in audio:
		player.stop()
	haptics.stop()
	pause_button.hide()
	show_panel("잠깐 쉬기", "", "상자는 지금 모습 그대로 기다려요.", "", "이어서 하기")

func show_results() -> void:
	state = State.RESULTS
	var improved := data.gifts > records.best_gifts and data.gifts > 0
	var previous_best := records.best_gifts
	var saved := records.submit(data.gifts) == OK
	var headline := "새 최고기록!" if improved and saved else "시간 종료!"
	var points := "%d점 · 연 상자 %d개 · 최대 %d콤보" % [
		data.gifts * Round.POINTS_PER_GIFT, data.opened_boxes, data.best_combo]
	if data.rests_opened > 0:
		points += "\n쉼표 %d개로 %d초 연장" % [data.rests_opened, data.bonus_ms / 1000]
	var best := "최고기록  선물 %d개" % records.best_gifts if saved else "기록을 저장하지 못했어요."
	show_panel(headline, "선물 %d개" % data.gifts, points, best, "다시 도전")
	var medal := medal_for(data.gifts)
	medal_label.visible = medal >= 0
	if medal >= 0:
		medal_label.text = MEDALS[medal][0]
		medal_label.add_theme_color_override("font_color", Color("#201530"))
		medal_label.add_theme_stylebox_override("normal", pill(MEDALS[medal][2]))
	goal_label.text = next_goal(data.gifts, previous_best, improved)
	goal_label.visible = not goal_label.text.is_empty()
	wallet_label.text = "선물을 주머니에 담는 중…"
	wallet_label.add_theme_color_override("font_color", MUTED)
	wallet_label.show()
	world_button.visible = wallet.can_open_world()
	var reveal := create_tween()
	summary.pivot_offset = Vector2(summary.size.x * 0.5, 40)
	summary.scale = Vector2.ONE * (1.0 if board.reduced_effects else 1.5)
	reveal.tween_property(summary, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if improved and saved:
		play_sound(FANFARE_SOUND, -4.0, 1.0)
		haptics.play("record")
		board.burst_confetti(Vector2(360, 420), 60, 4)
	else:
		haptics.play("reward")
	if run_pending:
		settle_when_ready = true
	else:
		settle()

# The start reply can arrive after a very short round, so settlement waits for it.
func settle() -> void:
	if run_id.is_empty():
		show_wallet_result({"ok": false, "code": "SAVE_UNAVAILABLE"})
	else:
		wallet.finish_run(run_id, data.gifts, show_wallet_result)

func show_wallet_result(result: Dictionary) -> void:
	if state != State.RESULTS:
		return
	if not result.get("ok", false):
		wallet_label.text = "이 기기에 선물을 기록하지 못했어요."
		wallet_label.add_theme_color_override("font_color", Color("#ffb59e"))
		return
	var balances: Dictionary = result["receipt"].get("balances", wallet.summary)
	var owned := int(balances.get("owned", 0))
	wallet_label.text = "+%s개 적립  →  보유 선물 %s개" % [GiftWallet.short(data.gifts * GiftWallet.BUNDLE), GiftWallet.short(owned)]
	wallet_label.add_theme_color_override("font_color", GOLD)

static func medal_for(gifts: int) -> int:
	var earned := -1
	for i in range(MEDALS.size()):
		if gifts >= MEDALS[i][1]:
			earned = i
	return earned

# One concrete next target keeps the "one more round" pull.
static func next_goal(gifts: int, previous_best: int, improved: bool) -> String:
	if not improved and previous_best > gifts and previous_best - gifts <= 15:
		return "최고기록까지 선물 %d개!" % (previous_best - gifts + 1)
	for medal in MEDALS:
		if gifts < medal[1]:
			return "%s까지 선물 %d개 · 쉼표 상자로 시간을 늘려봐요" % [medal[0], medal[1] - gifts]
	return "금메달! 최대 콤보를 늘려 더 많은 상자를 열어봐요"

func show_panel(title: String, result: String, body: String, best: String, action: String) -> void:
	popup_title.text = title
	summary.text = result
	summary.visible = not result.is_empty()
	detail.text = body
	hall_record.text = best
	hall_record.visible = not best.is_empty()
	vibration_controls.visible = state == State.PAUSED
	medal_label.hide()
	goal_label.hide()
	wallet_label.hide()
	world_button.hide()
	primary.text = action
	veil.show()
	panel.show()
	panel.reset_size()
	panel.position.y = (1280.0 - panel.size.y) * 0.5
	primary.grab_focus()

func select_primary() -> void:
	if state == State.PAUSED:
		pause_or_continue()
	elif state == State.RESULTS:
		start_round()

func update_hud(at: int) -> void:
	var remaining := maxi(0, data.duration_ms - at)
	timer.text = "%02d초" % ceili(remaining / 1000.0)
	var bonus_age := data.time_ms - bonus_at
	var warning := remaining <= 5000
	timer.add_theme_color_override("font_color", TIME_BLUE if bonus_age < 900 else (Color("#ff8f8f") if warning else GOLD))
	timer.pivot_offset = timer.size * 0.5
	var beat := 0.0
	if warning and not board.reduced_effects:
		beat = maxf(0.0, 1.0 - (1000 - fposmod(remaining, 1000)) / 250.0) * 0.18
	var bonus_pop := maxf(0.0, 1.0 - bonus_age / 400.0) * 0.3 if not board.reduced_effects else 0.0
	timer.scale = Vector2.ONE * (1.0 + beat + bonus_pop)
	bonus_label.visible = bonus_age >= 0 and bonus_age < 1200
	bonus_label.modulate.a = clampf(1.0 - (bonus_age - 800) / 400.0, 0.0, 1.0)
	tally.text = "선물 %d개 · %d점" % [board.displayed_gifts, board.displayed_gifts * Round.POINTS_PER_GIFT]
	clock_fill.size.x = CLOCK_WIDTH * minf(1.0, float(remaining) / Round.BASE_DURATION_MS)
	clock_fill.color = TIME_BLUE if remaining > Round.BASE_DURATION_MS else (GOLD if not warning else RED)
	update_combo()

func update_combo() -> void:
	combo_label.text = "%d 콤보" % data.combo
	combo_label.add_theme_color_override("font_color", board.combo_color(data.combo) if data.combo > 0 else MUTED)

func play_sound(stream: AudioStream, db: float, pitch: float) -> void:
	var player := audio[sound_cursor]
	sound_cursor = (sound_cursor + 1) % audio.size()
	player.stream = stream
	player.volume_db = db
	player.pitch_scale = pitch
	player.play()

func update_vibration_controls() -> void:
	vibration_switch.disabled = not haptics.supported()
	vibration_switch.text = "진동 미지원" if vibration_switch.disabled else ("진동 켬" if haptics.enabled else "진동 끔")
	vibration_test.disabled = vibration_switch.disabled or not haptics.enabled

func toggle_vibration() -> void:
	haptics.set_enabled(not haptics.enabled)
	update_vibration_controls()

func try_vibration() -> void:
	detail.text = "진동 요청을 보냈어요." if haptics.fire("open_4") else "진동을 시작하지 못했어요."

func build_ui() -> void:
	var hud := Panel.new()
	hud.position = Vector2(26, 28)
	hud.size = Vector2(668, 143)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_theme_stylebox_override("panel", style(Color("#131a34f6"), Color("#7386ac"), 24))
	add_child(hud)
	var nameplate := text_label("선물펀치", 32, CREAM)
	nameplate.position = Vector2(24, 14)
	hud.add_child(nameplate)
	timer = text_label("", 52, GOLD, true)
	timer.position = Vector2(226, 6)
	timer.size = Vector2(220, 64)
	timer.add_theme_color_override("font_outline_color", Color("#0d1226"))
	timer.add_theme_constant_override("outline_size", 8)
	hud.add_child(timer)
	bonus_label = text_label("", 34, TIME_BLUE, true)
	bonus_label.position = Vector2(400, 12)
	bonus_label.size = Vector2(120, 50)
	bonus_label.add_theme_color_override("font_outline_color", Color("#0d1226"))
	bonus_label.add_theme_constant_override("outline_size", 8)
	bonus_label.hide()
	hud.add_child(bonus_label)
	tally = text_label("", 27, MUTED)
	tally.position = Vector2(25, 66)
	hud.add_child(tally)
	combo_label = text_label("", 34, MUTED, true)
	combo_label.position = Vector2(330, 62)
	combo_label.size.x = 190
	combo_label.add_theme_color_override("font_outline_color", Color("#0d1226"))
	combo_label.add_theme_constant_override("outline_size", 6)
	hud.add_child(combo_label)
	pause_button = menu_button("쉬기", false)
	pause_button.position = Vector2(523, 17)
	pause_button.size = Vector2(122, 75)
	pause_button.pressed.connect(pause_or_continue)
	hud.add_child(pause_button)
	var clock_bar := ColorRect.new()
	clock_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_bar.position = Vector2(24, 114)
	clock_bar.size = Vector2(CLOCK_WIDTH, 12)
	clock_bar.color = Color("#364466")
	hud.add_child(clock_bar)
	clock_fill = ColorRect.new()
	clock_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_fill.size = clock_bar.size
	clock_bar.add_child(clock_fill)
	hint = text_label("", 27, CREAM, true)
	hint.position = Vector2(30, 1120)
	hint.size = Vector2(660, 90)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	panel.custom_minimum_size.x = 624
	var panel_style := style(Color("#1a2342"), Color("#97a6c8"), 29)
	panel_style.content_margin_left = 24.0
	panel_style.content_margin_right = 24.0
	panel_style.content_margin_top = 26.0
	panel_style.content_margin_bottom = 24.0
	panel.add_theme_stylebox_override("panel", panel_style)
	add_child(panel)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)
	popup_title = text_label("", 48, CREAM, true)
	content.add_child(popup_title)
	medal_label = text_label("", 30, CREAM, true)
	medal_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	medal_label.custom_minimum_size = Vector2(190, 0)
	content.add_child(medal_label)
	summary = text_label("", 66, GOLD, true)
	summary.add_theme_color_override("font_outline_color", Color("#2a1631"))
	summary.add_theme_constant_override("outline_size", 10)
	content.add_child(summary)
	detail = text_label("", 26, CREAM, true)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size.x = 576
	content.add_child(detail)
	goal_label = text_label("", 27, Color("#ffe6b0"), true)
	goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_label.custom_minimum_size.x = 576
	content.add_child(goal_label)
	hall_record = text_label("", 25, MUTED, true)
	content.add_child(hall_record)
	wallet_label = text_label("", 27, GOLD, true)
	wallet_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wallet_label.custom_minimum_size.x = 576
	wallet_label.add_theme_stylebox_override("normal", pill(Color("#26304f")))
	content.add_child(wallet_label)
	world_button = menu_button("세계지도에서 선물 보내기", false)
	world_button.add_theme_stylebox_override("normal", style(Color("#1d5a6b"), TIME_BLUE, 15))
	world_button.pressed.connect(wallet.open_world)
	content.add_child(world_button)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	content.add_child(actions)
	var back := menu_button("게임 선택", false)
	back.pressed.connect(leave_to_picker)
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

func pill(fill: Color) -> StyleBoxFlat:
	var result := style(fill, fill.lightened(0.3), 20)
	result.content_margin_left = 16.0
	result.content_margin_right = 16.0
	result.content_margin_top = 6.0
	result.content_margin_bottom = 6.0
	return result

func style(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = edge
	result.set_border_width_all(2)
	result.set_corner_radius_all(radius)
	return result
