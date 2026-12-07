extends RefCounted

const Chart = preload("res://scripts/rhythm_chart.gd")
const EPSILON := 0.000001

static func suggested_section(chart: Chart, results: Dictionary) -> Dictionary:
	var bars := chart.measure_count()
	if bars <= 2:
		return {}
	var accuracies := PackedFloat64Array()
	var counts := PackedInt32Array()
	accuracies.resize(bars)
	counts.resize(bars)
	for note in chart.notes:
		var bar := floori(float(note.tick) / (chart.beats_per_measure * 2))
		accuracies[bar] += results.get(note.id, {}).get("accuracy", 0.0)
		counts[bar] += 1
	var chosen: Dictionary = {}
	var lowest := 95.0
	for bar in range(bars - 1):
		var count := counts[bar] + counts[bar + 1]
		if count == 0:
			continue
		var accuracy := (accuracies[bar] + accuracies[bar + 1]) / count
		if accuracy < lowest - EPSILON and chart.has_clear_barline(bar) and chart.has_clear_barline(bar + 2):
			lowest = accuracy
			chosen = {"from": bar, "until": bar + 2, "baseline": floorf(accuracy * 10.0 + EPSILON) / 10.0}
	return chosen

static func main_issue(chart: Chart, results: Dictionary) -> Dictionary:
	var weight: Dictionary = {}
	var hardest: Dictionary = {}
	for note in chart.notes:
		if not results.has(note.id):
			continue
		var outcome: Dictionary = results[note.id]
		var reason: String = outcome["reason"]
		if reason in ["aligned", "canceled"]:
			continue
		var error := 100.0 - float(outcome["accuracy"])
		weight[reason] = float(weight.get(reason, 0.0)) + error
		if not hardest.has(reason) or outcome["accuracy"] < hardest[reason]["accuracy"]:
			hardest[reason] = outcome
	var chosen: Dictionary = {}
	var largest := 0.0
	for reason in weight:
		if weight[reason] > largest:
			largest = weight[reason]
			chosen = hardest[reason]
	return chosen
