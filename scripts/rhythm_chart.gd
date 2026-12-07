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

	func duration() -> float:
		return finish - start

var entries: Array[Entry] = []
var notes: Array[Entry] = []
var lanes: Array = [[], []]
var rests: Array[Entry] = []
var beat_seconds: float
var duration_seconds: float
var intro_seconds: float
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
	chart.intro_seconds = float(data["intro_beats"]) * chart.beat_seconds
	var tick := 0
	var lane := 0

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
		entry.late_press_window = minf(0.230, entry.duration() * 0.78)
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
			preceding.late_press_window = minf(preceding.late_press_window, separation)
			following.press_window = minf(following.press_window, separation)

	chart.duration_seconds = chart.seconds_at_tick(tick)
	return chart

func seconds_at_tick(tick: int) -> float:
	return tick * beat_seconds * 0.5

func rest_at(time: float) -> bool:
	for rest in rests:
		if rest.start <= time and time < rest.finish:
			return true
	return false
