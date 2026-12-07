extends SceneTree

const Chart = preload("res://scripts/rhythm_chart.gd")
const Judge = preload("res://scripts/rhythm_judge.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func fixture() -> Chart:
	return Chart.load_data({"bpm":120,"intro_beats":4,"title":"fixture","audio":"",
		"spans":[[8,60],[1,64],[1,67],[2,-1],[4,65]]})

func run() -> void:
	test_handover()
	test_windows()
	test_rest_and_rewind()
	test_chart()
	await test_scene()
	if failures == 0:
		print("PASS: rhythm windows, handover, release timeout, rest, replay, and scene.")
	quit(0 if failures == 0 else 1)

func test_handover() -> void:
	var j := Judge.new(fixture())
	var triggers: Array[int] = []
	j.resolved.connect(func(outcome): triggers.append(outcome["id"]))
	check(j.press(0, 3, 0.0), "Left hold should start")
	check(j.press(1, 7, 2.0), "Next lane should start before left release")
	j.advance(2.101)
	j.release(3, 2.2)
	j.release(7, 2.25)
	check(j.results[0]["reason"] == "late_release" and j.results[0]["grade"] == "bad", "Overhold should miss the chimney")
	check(j.results[1]["grade"] == "perfect", "Previous overhold must not block other lane")
	check(triggers == [0,1], "Late finger-up must not resolve or dispatch twice")
	check(j.press(0, 3, 2.25), "The resolved left lane should accept a new press")
	j.release(3, 2.50)
	check(j.results[2]["grade"] == "perfect", "Next short left note should be playable")

func test_windows() -> void:
	var j := Judge.new(fixture())
	check(j.press(0, 1, 0.0), "First note accepted")
	j.advance(2.100)
	j.release(1, 2.100)
	check(j.results[0]["grade"] == "near", "Exact inclusive late boundary must succeed")
	check(j.press(1, 2, 2.100), "Late but associated short note accepted")
	j.release(2, 2.150)
	check(j.results[1]["grade"] == "bad" and j.results[1]["reason"] == "short_hold", "50ms input must not succeed on a 250ms note")
	check(is_equal_approx(j.results[1]["at"], 2.25), "Early failure effect waits for the chart end")
	var missed := Judge.new(fixture())
	missed.advance(0.151)
	check(missed.results[0]["grade"] == "miss" and missed.results[0]["at"] == 2.0, "Untouched note should resolve once and preserve visual timing")

func test_rest_and_rewind() -> void:
	var j := Judge.new(fixture())
	j.press(0, 1, 0.0)
	j.release(1, 2.0)
	j.advance(2.41)
	check(not j.press(1, 3, 2.93), "A press inside the rest cannot be buffered into the next note")
	j.advance(3.0)
	j.release(3, 3.01)
	check(j.press(1, 4, 3.02), "Fresh press after the rest should be accepted")
	j.release(4,4.0)
	check(j.results[4]["grade"] == "perfect", "Rest re-entry should be playable")
	j.rewind(2.0)
	check(j.results.has(0) and not j.results.has(1) and not j.results.has(4), "Replay should preserve earlier results and remove results from replayed bar")
	check(j.contacts.is_empty() and j.active.is_empty(), "Replay should clear old touches")
	check(j.press(1, 3, 2.0), "Replay can reuse the finger id")

func test_chart() -> void:
	for name in ["jingle", "carol"]:
		var song: Chart = Chart.load_song("res://assets/audio/%s.json" % name)
		check(song.duration_seconds >= 30.0 and song.duration_seconds <= 45.0, "Carol excerpt should have planned length")
		var recording := load(song.song_audio) as AudioStream
		check(recording != null and recording.get_length() > song.intro_seconds + song.duration_seconds, "Recording should cover intro and chart")
		for i in range(1,song.entries.size()):
			check(is_equal_approx(song.entries[i - 1].finish, song.entries[i].start), "Every adjacent entry must share its beat boundary")
		for i in range(1, song.notes.size()):
			check(song.notes[i - 1].lane != song.notes[i].lane,"Notes should alternate left and right")
		check(song.rests.size() >= 1, "The carol should include a rest")
	var jingle: Chart = Chart.load_song("res://assets/audio/jingle.json")
	check(jingle.title == "징글벨" and jingle.notes.back().ticks == 8, "Jingle Bells should end with a four-beat hold")

func test_scene() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.start_round("practice")
	await process_frame
	check(game.chart.notes.size() == 4 and game.village.houses.size() == 4,"Playable scene must prepare one house per note")
	var village = game.village
	village.update_time(-2.0,0)
	var far: Vector2 = village.target_point(0,"perfect",Vector2(720,1280))
	var first = game.chart.notes[0]
	village.update_time(first.finish,0)
	var near: Vector2 = village.target_point(0,"perfect",Vector2(720,1280))
	print("Village chimney projects from ", far, " to ", near)
	check(near.y > far.y and near.x < far.x,"Left house should advance toward screen bottom and widen out from center")
	check(near.x > 85 and near.x < 330 and near.y > 915 and near.y < 1150,"Left chimney must land below the hit line within its lane")
	village.update_time(first.finish+0.38,0)
	var landing: Vector2 = village.target_point(0,"perfect",Vector2(720,1280))
	check(landing.x > 25 and landing.y < 1177,"A moving chimney should remain reachable through the gift flight")
	game.pause_game()
	check(not game.music.playing,"Pausing must stop the song clock")
	game.resume_game()
	check(game.judge.contacts.is_empty(),"Resuming must clear canceled touches")
	game.next_button.pressed.emit()
	check(game.round_id == "jingle" and game.chart.title == "징글벨", "Practice continuation should open Jingle Bells")
	game.start_round("practice")
	var deadline := Time.get_ticks_msec() + 10500
	while game.state != game.Run.COMPLETE and Time.get_ticks_msec() < deadline:
		await process_frame
	check(game.state == game.Run.COMPLETE,"A complete song must reach the result screen using the audio clock")
	check(game.judge.results.size() == 4 and game.delivered == 0,"Untouched practice should have four misses and zero deliveries")
	game.queue_free()
	await create_timer(0.20).timeout
