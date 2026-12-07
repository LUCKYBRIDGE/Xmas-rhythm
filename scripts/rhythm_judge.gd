extends RefCounted

const Chart = preload("res://scripts/rhythm_chart.gd")
const Grades = preload("res://scripts/delivery_grade.gd")
const EPSILON := 0.000001

signal resolved(result: Dictionary)

var chart: Chart
var results: Dictionary = {}
var contacts: Dictionary = {}
var active: Dictionary = {}
var candidates: Array[int] = [0, 0]

func _init(song: Chart) -> void:
	chart = song

func press(lane: int, contact: int, time: float) -> bool:
	if lane < 0 or lane > 1 or contacts.has(contact):
		return false
	# A touch beginning during a rest cannot be carried forward to the next note.
	contacts[contact] = -1
	if chart.rest_at(time) or active.has(lane):
		return false

	var chosen: Chart.Entry = null
	var distance := INF
	var track: Array = chart.lanes[lane]
	for i in range(candidates[lane], track.size()):
		var note: Chart.Entry = track[i]
		var offset := time - note.start
		if offset < -0.150 - EPSILON:
			break
		if not results.has(note.id) and in_press_window(note, time) and absf(offset) < distance - EPSILON:
			chosen = note
			distance = absf(offset)

	if chosen == null:
		return false

	contacts[contact] = chosen.id
	active[lane] = {"id": chosen.id, "pressed": time,
		"release_at": minf(chosen.silence_at, maxf(chosen.finish, time + chosen.rescue_hold()))}
	return true

func in_press_window(note: Chart.Entry, time: float) -> bool:
	var offset := time - note.start
	return offset >= -note.press_window - EPSILON and offset <= note.late_press_window + EPSILON

func awaits_input(note: Chart.Entry, time: float) -> bool:
	return note.lane >= 0 and not results.has(note.id) and not active.has(note.lane) \
		and in_press_window(note, time) and not chart.rest_at(time)

func lane_focus(lane: int, time: float) -> Chart.Entry:
	if active.has(lane):
		return chart.entries[active[lane]["id"]]
	var track: Array = chart.lanes[lane]
	for i in range(candidates[lane], track.size()):
		var note: Chart.Entry = track[i]
		if note.start > time + chart.beat_seconds * 1.1:
			break
		if not results.has(note.id) and time <= note.start + note.late_press_window + EPSILON:
			return note
	return null

func release(contact: int, time: float) -> void:
	if not contacts.has(contact):
		return

	var id: int = contacts[contact]
	contacts.erase(contact)
	if id < 0 or results.has(id):
		return

	var note: Chart.Entry = chart.entries[id]
	var pressed: float = active[note.lane]["pressed"]
	var release_at: float = active[note.lane]["release_at"]
	if time > note.release_deadline(release_at) + EPSILON:
		late(note, pressed, release_at)
		return

	var start_error := pressed - note.start
	var end_error := time - note.finish
	var held_error := time - pressed - note.duration()
	var accuracy := timing_accuracy(note, maxf(absf(start_error),
		maxf(absf(end_error), absf(held_error) * 0.78)))
	var needed_hold := clampf((note.finish - pressed) * 0.60, 0.035, 0.095)
	if start_error > note.delivery_window + EPSILON and time - pressed >= needed_hold:
		var recovery_accuracy := timing_accuracy(note, absf(time - release_at))
		accuracy = maxf(accuracy, minf(79.0, recovery_accuracy))
	elif time - pressed < minf(note.rescue_hold() * 0.50, needed_hold):
		accuracy = minf(accuracy, 59.0)
	var grade := Grades.for_accuracy(accuracy)

	var reason := "aligned"
	if grade != "perfect":
		if absf(held_error) > maxf(absf(start_error), absf(end_error)) + EPSILON:
			reason = "short_hold" if held_error < 0.0 else "long_hold"
		elif absf(end_error) >= absf(start_error):
			reason = "early_release" if end_error < 0.0 else "late_release"
		else:
			reason = "early_press" if start_error < 0.0 else "late_press"

	var effect_at := maxf(time, note.finish) if grade == "bad" else time
	finish(note, grade, reason, effect_at, accuracy, {"start": start_error, "end": end_error, "hold": held_error})

func timing_accuracy(note: Chart.Entry, error: float) -> float:
	var dead_zone := minf(0.016, note.delivery_window * 0.20)
	var scale := maxf(0.24, note.duration() * 0.70)
	scale = minf(scale, 0.460)
	# Round down to tenths so the displayed score and the threshold always agree.
	return floorf(clampf(100.0 - maxf(0.0, error - dead_zone) / scale * 100.0, 0.0, 100.0) * 10.0 + EPSILON) / 10.0

func cancel(contact: int, time: float) -> void:
	var id: int = contacts.get(contact, -1)
	contacts.erase(contact)
	if id >= 0 and not results.has(id):
		var note: Chart.Entry = chart.entries[id]
		finish(note, "miss", "canceled", maxf(note.finish, time))

func advance(time: float) -> void:
	for lane in range(2):
		if active.has(lane):
			var holding: Dictionary = active[lane]
			var note: Chart.Entry = chart.entries[holding["id"]]
			var release_at: float = holding["release_at"]
			if time > note.release_deadline(release_at) + EPSILON:
				late(note, holding["pressed"], release_at)

		var track: Array = chart.lanes[lane]
		while candidates[lane] < track.size():
			var note: Chart.Entry = track[candidates[lane]]
			if results.has(note.id):
				candidates[lane] += 1
			elif time > note.start + note.late_press_window + EPSILON and not is_holding(note):
				finish(note, "miss", "no_input", note.finish)
				candidates[lane] += 1
			else:
				break

func rewind(time: float) -> void:
	contacts.clear()
	active.clear()
	candidates = [0, 0]
	for note in chart.notes:
		if note.start >= time - EPSILON:
			results.erase(note.id)
	for lane in range(2):
		var track: Array = chart.lanes[lane]
		while candidates[lane] < track.size() and results.has(track[candidates[lane]].id):
			candidates[lane] += 1

func is_holding(note: Chart.Entry) -> bool:
	return active.has(note.lane) and active[note.lane]["id"] == note.id

func song_accuracy() -> float:
	var total := 0.0
	for result in results.values():
		total += float(result["accuracy"])
	return floorf(total * 10.0 / maxi(1, chart.notes.size()) + EPSILON) / 10.0

func late(note: Chart.Entry, pressed: float, release_at: float) -> void:
	var deadline := note.release_deadline(release_at)
	var error := maxf(absf(pressed - note.start), maxf(0.0, deadline - note.finish))
	var accuracy := minf(59.0, timing_accuracy(note, error))
	finish(note, "bad", "late_release", deadline, accuracy, {"start": pressed - note.start})

func finish(note: Chart.Entry, grade: String, reason: String, at: float, accuracy := 0.0, errors: Dictionary = {}) -> void:
	if results.has(note.id):
		return
	if is_holding(note):
		active.erase(note.lane)
	var result := {"id": note.id, "lane": note.lane, "grade": grade, "reason": reason,
		"at": at, "accuracy": accuracy, "errors": errors}
	results[note.id] = result
	resolved.emit(result)
