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
		if name == "jingle":
			check(song.duration_seconds > 60.0, "Jingle Bells should have more than a minute of playable notes and rests")
		else:
			check(song.duration_seconds >= 30.0 and song.duration_seconds <= 45.0, "Deck the Halls should retain its planned length")
			check(song.melody_sample.is_empty(), "Existing songs should retain their recorded melody")
		var recording := load(song.song_audio) as AudioStream
		check(recording != null and recording.get_length() > song.intro_seconds + song.duration_seconds, "Recording should cover intro and chart")
		for i in range(1,song.entries.size()):
			check(is_equal_approx(song.entries[i - 1].finish, song.entries[i].start), "Every adjacent entry must share its beat boundary")
		for i in range(1, song.notes.size()):
			check(song.notes[i - 1].lane != song.notes[i].lane,"Notes should alternate left and right")
		check(song.rests.size() >= 1, "The carol should include a rest")
	var jingle: Chart = Chart.load_song("res://assets/audio/jingle.json")
	check(jingle.title == "징글벨" and jingle.notes.back().ticks == 8, "Jingle Bells should end with a four-beat hold")
	var tone := load(jingle.melody_sample) as AudioStream
	check(tone != null, "Jingle Bells needs a playable instrument sample")
	if tone != null:
		for note in jingle.notes:
			var ratio := pow(2.0, (note.pitch - 60) / 12.0)
			check(tone.get_length() / ratio > note.duration() + note.press_window, "The instrument sample should cover the full note")

func test_player_melody(game) -> void:
	game.music.stop()
	var first: Chart.Entry = game.chart.notes[0]
	var second: Chart.Entry = game.chart.notes[1]
	var third: Chart.Entry = game.chart.notes[2]
	var melody = game.melody
	game.elapsed = first.start
	game.press_lane(1, 21)
	check(melody.held == [null, null], "A wrong-lane press must be silent")
	game.press_lane(0, 20)
	check(melody.held[0] == first and melody.voices[0].playing, "A right-lane press should play the first note")
	check(is_equal_approx(melody.voices[0].pitch_scale, pow(2.0, 4.0 / 12.0)), "The first note should sound at the chart's E pitch")
	var full_volume: float = melody.voices[0].volume_db
	game.judge.release(20, first.start + 0.1)
	check(melody.held[0] == null and melody.releases[0] != null, "An early lift should end the note immediately with a short fade")

	game.elapsed = second.start
	game.press_lane(1, 22)
	game.elapsed = third.start - 0.09
	game.press_lane(0, 23)
	check(melody.held == [third, second], "A new input should work while the previous lane is held")
	check(melody.voices[0].volume_db < full_volume, "An early press should sound softer than a well-timed press")
	melody.advance(second.finish)
	check(melody.held == [third, null], "A prolonged hold must stop sounding at the note's boundary")
	game.judge.advance(second.finish + second.delivery_window + 0.01)
	game.judge.release(22, second.finish + second.delivery_window + 0.02)
	check(melody.held[0] == third, "An expired contact must not silence an overlapping melody note")

	game.pause_game()
	check(melody.held == [null, null] and not melody.voices[0].playing and not melody.voices[1].playing, "Pausing must stop all melody voices")
	game.start_round("jingle")
	game.music.stop()
	var rest: Chart.Entry = game.chart.rests[0]
	game.elapsed = rest.start + rest.duration() * 0.5
	game.judge.advance(game.elapsed)
	game.press_lane(0, 24)
	game.press_lane(1, 25)
	check(game.melody.held == [null, null], "Rests and missed notes should never trigger the melody")

func test_long_village(game) -> void:
	var village = game.village
	var first: Chart.Entry = game.chart.notes[0]
	var last: Chart.Entry = game.chart.notes.back()
	check(village.houses.has(first.id) and not village.houses.has(last.id), "A long song should build only the approaching houses")
	village.mark_landing(first.id, "perfect")
	village.update_time(last.finish, last.id)
	check(village.houses.has(last.id) and not village.houses.has(first.id), "The distant houses should become available when the song reaches them")
	village.update_time(first.finish, first.id)
	var window: StandardMaterial3D = village.houses[first.id]["window"]
	check(is_equal_approx(window.emission_energy_multiplier, 0.95), "A re-created house should remember its delivery grade")
	village.reset_lights({})
	check(window.emission_energy_multiplier < 0.95, "Rewinding should clear the delivery grades being replayed")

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
	test_long_village(game)
	test_player_melody(game)
	game.start_round("practice")
	var deadline := Time.get_ticks_msec() + 10500
	while game.state != game.Run.COMPLETE and Time.get_ticks_msec() < deadline:
		await process_frame
	check(game.state == game.Run.COMPLETE,"A complete song must reach the result screen using the audio clock")
	check(game.judge.results.size() == 4 and game.delivered == 0,"Untouched practice should have four misses and zero deliveries")
	game.queue_free()
	await create_timer(0.20).timeout
