extends RefCounted

class Entry:
	var id: int
	var tick: int
	var ticks: int
	var pitch: int
	var lane: int
	var start: float
	var finish: float
	var delivery_window: float
	var press_window: float
	var late_press_window: float
	var silence_at := INF
	var next_press_at := INF

	func duration() -> float:
		return finish - start

	func rescue_hold() -> float:
		return minf(0.085, duration() * 0.45)

	func release_deadline(release_at: float) -> float:
		var grace := minf(0.250, duration() * 0.72)
		return maxf(release_at, minf(next_press_at, release_at + grace))

var entries: Array[Entry] = []
var notes: Array[Entry] = []
var lanes: Array = [[], []]
var rests: Array[Entry] = []
var beat_seconds: float
var beats_per_measure: int
var beat_unit: int
var duration_seconds: float
var intro_seconds: float
var backing_at: float
var first_measure := 0
var title: String
var song_audio: String
var melody_sample: String

static func load_song(path: String):
	var source := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(source)
	assert(data is Dictionary, "Invalid song at " + path)
	return load_data(data)

static func load_data(data: Dictionary):
	var chart = new()
	chart.title = data["title"]
	chart.song_audio = data["audio"]
	chart.melody_sample = data.get("melody_sample", "")
	chart.beat_seconds = 60.0 / float(data["bpm"])
	var meter: Array = data.get("meter", [4, 4])
	chart.beats_per_measure = int(meter[0])
	chart.beat_unit = int(meter[1])
	chart.intro_seconds = float(data["intro_beats"]) * chart.beat_seconds
	chart.backing_at = chart.intro_seconds
	var tick := 0
	var lane := int(data.get("first_lane", 0))

	for span in data["spans"]:
		var entry := Entry.new()
		entry.id = chart.entries.size()
		entry.tick = tick
		entry.ticks = int(span[0])
		entry.pitch = int(span[1])
		entry.lane = -1 if entry.pitch < 0 else lane
		assert(entry.ticks > 0)
		tick += entry.ticks
		entry.start = chart.seconds_at_tick(entry.tick)
		entry.finish = chart.seconds_at_tick(tick)
		entry.delivery_window = minf(0.100, entry.duration() * 0.4)
		entry.press_window = minf(0.150, entry.duration() * 0.6)
		entry.late_press_window = clampf(entry.duration() * 0.64, 0.360, 0.460)
		chart.entries.append(entry)
		if entry.lane == -1:
			chart.rests.append(entry)
		else:
			chart.notes.append(entry)
			chart.lanes[lane].append(entry)
			lane = 1 - lane

	for track in chart.lanes:
		for i in range(track.size() - 1):
			var preceding: Entry = track[i]
			var following: Entry = track[i + 1]
			var separation := (following.start - preceding.start) * 0.5
			preceding.press_window = minf(preceding.press_window, separation)
			following.press_window = minf(following.press_window, separation)
		for i in range(track.size() - 1):
			var preceding: Entry = track[i]
			var following: Entry = track[i + 1]
			var gap := following.start - preceding.start
			preceding.next_press_at = following.start - following.press_window
			var recovery_room := gap - preceding.rescue_hold() - preceding.delivery_window - 0.008
			preceding.late_press_window = minf(preceding.late_press_window,
				maxf(0.0, minf(recovery_room, gap - following.press_window)))

	var next_rest := INF
	for i in range(chart.entries.size() - 1, -1, -1):
		var entry: Entry = chart.entries[i]
		if entry.lane == -1:
			next_rest = entry.start
		else:
			entry.silence_at = next_rest
			var rest_room := maxf(0.0, next_rest - entry.start - minf(0.040, entry.rescue_hold()))
			entry.late_press_window = minf(entry.late_press_window, rest_room)

	chart.duration_seconds = chart.seconds_at_tick(tick)
	return chart

func seconds_at_tick(tick: int) -> float:
	return tick * beat_seconds * 0.5

func measure_seconds() -> float:
	return beats_per_measure * beat_seconds

func measure_count() -> int:
	return ceili(duration_seconds / measure_seconds() - 0.000001)

func has_clear_barline(bar: int) -> bool:
	var boundary := bar * beats_per_measure * 2
	for note in notes:
		if note.tick >= boundary:
			break
		if note.tick + note.ticks > boundary:
			return false
	return true

func excerpt(from_bar: int, until_bar: int):
	var from_tick := from_bar * beats_per_measure * 2
	var until_tick := until_bar * beats_per_measure * 2
	var spans: Array = []
	var first_lane := -1
	for entry in entries:
		var start := maxi(from_tick, entry.tick)
		var end := mini(until_tick, entry.tick + entry.ticks)
		if end <= start:
			continue
		spans.append([end - start, entry.pitch])
		if first_lane < 0 and entry.lane >= 0:
			first_lane = entry.lane
	var clip = load_data({"title": title, "audio": song_audio, "melody_sample": melody_sample,
		"meter": [beats_per_measure, beat_unit], "bpm": 60.0 / beat_seconds, "intro_beats": beats_per_measure,
		"spans": spans, "first_lane": maxi(0, first_lane)})
	clip.backing_at = backing_at + seconds_at_tick(from_tick)
	clip.first_measure = first_measure + from_bar
	return clip

func rest_at(time: float) -> bool:
	return rest_entry_at(time) != null

func rest_entry_at(time: float) -> Entry:
	for rest in rests:
		if rest.start > time:
			break
		if time < rest.finish:
			return rest
	return null
