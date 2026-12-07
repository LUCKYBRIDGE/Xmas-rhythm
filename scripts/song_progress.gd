extends RefCounted

const Chart = preload("res://scripts/rhythm_chart.gd")
const Grades = preload("res://scripts/delivery_grade.gd")
const FEVER_COMBO := 24
const FEVER_BEATS := 4
const POINTS := {"okay":40, "good":70, "great":90, "perfect":100}
const EPSILON := 0.000001

var chart: Chart
var score := 0
var combo := 0
var best_combo := 0
var sleigh_tier := 0
var next_note := 0
var fever_start := INF
var fever_end := INF

func _init(song: Chart) -> void:
	chart = song

func update(results: Dictionary) -> void:
	while next_note < chart.notes.size():
		var note := chart.notes[next_note]
		if not results.has(note.id):
			return
		var grade: String = results[note.id]["grade"]
		var multiplier := 2 if fever_note(note) else 1
		score += int(POINTS.get(grade, 0)) * multiplier
		combo = combo + multiplier if Grades.keeps_combo(grade) else 0
		best_combo = maxi(best_combo, combo)
		sleigh_tier = maxi(sleigh_tier, mini(2, floori(combo / 8.0)))
		if combo == FEVER_COMBO and is_inf(fever_start):
			schedule_fever(note.finish)
		next_note += 1

func schedule_fever(after: float) -> void:
	var measure := chart.beat_seconds * FEVER_BEATS
	var start := ceilf(after / measure - EPSILON) * measure
	while start + measure <= chart.duration_seconds + EPSILON:
		var playable := 0
		for note in chart.notes:
			if note.finish > start + measure + EPSILON:
				break
			if note.finish > start + EPSILON:
				playable += 1
		if playable >= 3:
			fever_start = start
			fever_end = start + measure
			return
		start += measure

func fever_active(at: float) -> bool:
	return at >= fever_start and at < fever_end

func fever_note(note: Chart.Entry) -> bool:
	return note.finish > fever_start + EPSILON and note.finish <= fever_end + EPSILON
