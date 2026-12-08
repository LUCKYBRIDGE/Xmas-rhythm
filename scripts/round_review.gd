extends RefCounted

const Chart = preload("res://scripts/rhythm_chart.gd")
const Judge = preload("res://scripts/rhythm_judge.gd")
const EPSILON := 0.000001

static func suggested_section(chart: Chart, results: Dictionary) -> Dictionary:
	var bars := chart.measure_count()
	if bars <= 2:
		return {}
	var stats := measure_stats(chart, results)
	var chosen: Dictionary = {}
	var lowest := 95.0
	for bar in range(bars - 1):
		var count: int = stats[bar]["notes"] + stats[bar + 1]["notes"]
		if count == 0:
			continue
		var accuracy: float = (stats[bar]["sum"] + stats[bar + 1]["sum"]) / count
		if accuracy < lowest - EPSILON and chart.has_clear_barline(bar) and chart.has_clear_barline(bar + 2):
			lowest = accuracy
			chosen = {"from": bar, "until": bar + 2, "baseline": floorf(accuracy * 10.0 + EPSILON) / 10.0}
	return chosen

static func measure_stats(chart: Chart, results: Dictionary = {}) -> Array[Dictionary]:
	var stats: Array[Dictionary] = []
	for bar in range(chart.measure_count()):
		stats.append({"sum": 0.0, "notes": 0, "judged": 0})
	for note in chart.notes:
		var bar := floori(float(note.tick) / (chart.beats_per_measure * 2))
		stats[bar]["notes"] += 1
		if results.has(note.id):
			stats[bar]["sum"] += float(results[note.id]["accuracy"])
			stats[bar]["judged"] += 1
	return stats

static func measure_accuracy(chart: Chart, results: Dictionary) -> Dictionary:
	var scores: Dictionary = {}
	var stats := measure_stats(chart, results)
	for bar in range(stats.size()):
		var count: int = stats[bar]["notes"]
		if count > 0 and count == stats[bar]["judged"]:
			scores[chart.first_measure + bar] = floorf(float(stats[bar]["sum"]) * 10.0 / count + EPSILON) / 10.0
	return scores

static func section_for_bar(chart: Chart, bar: int) -> Dictionary:
	return section_for_range(chart, bar, bar)

static func section_for_range(chart: Chart, first: int, last: int) -> Dictionary:
	var from := mini(first, last)
	var until := maxi(first, last) + 1
	while not chart.has_clear_barline(from):
		from -= 1
	while not chart.has_clear_barline(until):
		until += 1
	return {"from": from, "until": until}

static func section_name(section: Dictionary) -> String:
	var first := int(section["from"]) + 1
	var last: int = section["until"]
	return "%d마디" % first if first == last else "%d~%d마디" % [first, last]

static func timing_counts(chart: Chart, results: Dictionary) -> Dictionary:
	var counts := {"start": [0, 0, 0], "end": [0, 0, 0]}
	for note in chart.notes:
		var outcome: Dictionary = results.get(note.id, {})
		var errors: Dictionary = outcome.get("errors", {})
		for point in counts:
			if errors.has(point):
				var error: float = errors[point]
				var aligned := Judge.timing_accuracy(note, absf(error)) >= 95.0
				counts[point][1 if aligned else (0 if error < 0.0 else 2)] += 1
		# An expired hold still shows that the release was late.
		if not errors.has("end") and outcome.get("reason") == "late_release":
			counts["end"][2] += 1
	return counts

static func main_issue(chart: Chart, results: Dictionary, section: Dictionary = {}) -> Dictionary:
	var weight: Dictionary = {}
	var hardest: Dictionary = {}
	for note in chart.notes:
		var bar := note.tick / float(chart.beats_per_measure * 2)
		if not section.is_empty() and (bar < int(section["from"]) or bar >= int(section["until"])):
			continue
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
