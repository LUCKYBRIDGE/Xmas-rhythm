extends SceneTree

const Round = preload("res://modes/gift_punch/round.gd")
const Board = preload("res://modes/gift_punch/board.gd")
const Records = preload("res://modes/gift_punch/records.gd")
const PICKER := "res://modes/mode_select.tscn"

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func run() -> void:
	test_deadlines_and_rewards()
	await test_game()
	if failures == 0:
		print("PASS: Gift Punch input, independent deadlines, closing gifts, replay, and local score.")
	quit(0 if failures == 0 else 1)

func test_deadlines_and_rewards() -> void:
	var round := Round.new()
	var first := round.active[0]
	check(first.deadline_ms == 3000, "Quarter note should live for 3 seconds")
	check(round.tap(first, 3000) and not round.tap(first, 3000), "A hit at the deadline opens exactly once")
	check(round.gifts == 1, "One box with one required hit yields one gift")
	round.advance(3001)
	var half := round.active[0]
	check(round.tap(half, 3200), "Half note should accept its first punch")
	check(not round.tap(half, half.deadline_ms + 1), "A punch after a target deadline must be rejected")
	round.advance(half.deadline_ms + 1)
	check(not round.active.has(half) and round.gifts == 1, "Expired partial progress must not award anything")
	var dotted := round.active[0]
	for i in range(3):
		check(round.tap(dotted, round.time_ms), "Rapid distinct punches do not need separate time windows")
	check(round.gifts == 4, "A dotted half note awards three gifts")
	round.advance(round.time_ms + 1)
	check(round.active.size() == 1 and round.active[0].required_hits == 4, "The fourth intro box still appears alone")
	var whole := round.active[0]
	for i in range(4):
		check(round.tap(whole, round.time_ms), "Whole note should accept its four touches")
	round.advance(28000)
	check(round.active.size() == 2 and round.active[0].slot != round.active[1].slot,
		"After the introduction two targets should appear on distinct slots")
	var last := round.active[0]
	round.advance(30000)
	check(not round.finished and last.deadline_ms == 30000 and round.next_id == 6,
		"The round deadline clips lifetimes and prevents new spawns")
	for i in range(last.required_hits):
		check(round.tap(last, 30000), "The exact round deadline still accepts the last punch")
	round.advance(30001)
	check(round.finished and round.active.is_empty() and round.gifts == 10,
		"Only completed gifts count when the round ends")

func test_game() -> void:
	change_scene_to_file(PICKER)
	await scene_changed
	var picker = current_scene
	check(picker.punch_button.text == "선물펀치", "Picker must use the new mode name")
	picker.punch_button.pressed.emit()
	check(picker.preview.visible and picker.start_button.visible, "Picker must offer a playable start")
	picker.start_button.pressed.emit()
	await scene_changed
	var game = current_scene
	var save_path := "user://test-gift-punch-%d.cfg" % Time.get_ticks_usec()
	game.records = Records.new(save_path)
	var first: Round.Gift = game.data.active[0]
	var first_point: Vector2 = Board.CENTERS[first.slot]
	touch(11, first_point, true)
	touch(11, first_point, true)
	touch(11, first_point, false)
	check(game.data.gifts == 1 and game.board.displayed_gifts == 0,
		"Count the hit once and show it in the HUD only after arrival")
	game._process(0.0)
	var half: Round.Gift = game.data.active[0]
	var half_point: Vector2 = Board.CENTERS[half.slot]
	touch(12, half_point, true)
	touch(12, half_point, true)
	check(half.hits == 1 and game.data.gifts == 1, "Holding or repeating a contact must not add hits")
	touch(13, half_point, true)
	check(game.data.gifts == 3, "A second finger can hit that same box")
	touch(12, half_point, false)
	touch(13, half_point, false)
	for count in [3, 4]:
		game._process(0.0)
		var target: Round.Gift = game.data.active[0]
		for index in range(count):
			touch(20 + index, Board.CENTERS[target.slot], true)
			touch(20 + index, Board.CENTERS[target.slot], false)
	game._process(0.0)
	var a: Round.Gift = game.data.active[0]
	var b: Round.Gift = game.data.active[1]
	touch(31, Board.CENTERS[a.slot], true)
	touch(32, Board.CENTERS[b.slot], true)
	check(a.hits == 1 and b.hits == 1, "Simultaneous fingers must target distinct boxes")
	game.pause_button.pressed.emit()
	var paused_frame: int = game.board.now
	game._process(0.0)
	check(game.panel.visible and game.board.now == paused_frame and a.hits == 1,
		"Pause must preserve the clock and current progress")
	game.primary.pressed.emit()
	check(not game.panel.visible and game.elapsed() >= paused_frame, "Resume returns to the current board")
	game.started_ms = Time.get_ticks_msec() - 29900
	game._process(0.0)
	check(game.data.gifts == 11, "The first four boxes and the extra quarter note award eleven gifts")
	var last: Round.Gift = game.data.active[0]
	for i in range(last.required_hits):
		check(game.data.tap(last, game.data.time_ms), "A late box can be opened before the end")
	var total: int = game.data.gifts
	game.started_ms = Time.get_ticks_msec() - 30005
	game._process(0.0)
	check(not game.panel.visible and game.board.displayed_gifts < total, "Wait for the last gift before results")
	game.started_ms -= 650
	game._process(0.0)
	check(game.panel.visible and game.summary.text == "선물 %d개" % total, "Final popup must include all opened gifts")
	check(Records.new(save_path).best_gifts == total, "The 30-second best score must reload locally")
	game.primary.pressed.emit()
	check(game.data.gifts == 0 and game.data.active.size() == 1, "Retry starts a fresh round")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Board.CENTERS[game.data.active[0].slot]
	click.pressed = true
	root.push_input(click, true)
	check(game.data.gifts == 1, "A PC mouse press also hits the active target")
	change_scene_to_file(PICKER)
	await scene_changed
	await create_timer(0.2).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

func touch(index: int, point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	root.push_input(event, true)
