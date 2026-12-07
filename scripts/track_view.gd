extends Control

const Chart = preload("res://scripts/rhythm_chart.gd")
const Judge = preload("res://scripts/rhythm_judge.gd")
const Village = preload("res://scripts/village.gd")
const Grades = preload("res://scripts/delivery_grade.gd")
const Progress = preload("res://scripts/song_progress.gd")

const HIT := 840.0
const HORIZON := 392.0
const TRACK_LIMIT := 897.0
const TOUCH_TOP := 540.0
const PAD_TOP := 1166.0
const REST_PAD := 2
const PAD_ORDER := [0, REST_PAD, 1]
const PAD_GAP := 12.0
const REST_WIDTH_RATIO := 0.23
const PAD_NAMES := ["왼쪽", "오른쪽", "쉼표"]
const PAD_COLORS := [Color("#44315e"), Color("#303e66"), Color("#244c53")]
const HALF_WIDTH := 302.0
const LOOK_AHEAD := 12.0
const IVORY := Color("#fff4d8")
const GOLD := Color("#ffd299")
const LILAC := Color("#c8b6ed")
const NIGHT := Color("#111632")
const MUSIC_FONT = preload("res://assets/fonts/music.ttf")

var chart: Chart
var judge: Judge
var village: Village
var song_progress: Progress
var font: Font
var time := 0.0
var ambient := 0.0
var gameplay := false
var gifts: Array[Dictionary] = []
var notices: Array[Dictionary] = [{}, {}]
var hit_timers: Array[float] = [0.0, 0.0, 0.0]
var pad_down: Array[int] = [0, 0, 0]
var snow: Array[Vector4] = []
var departure := Vector2(360, 393)
var next_note_id := -1
var pad_styles: Array[StyleBoxFlat] = []
var combo_style := StyleBoxFlat.new()
var fever_style := StyleBoxFlat.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 638
	for i in range(72):
		snow.append(Vector4(rng.randf(), rng.randf(), rng.randf_range(0.35, 1.0), rng.randf_range(0.0, TAU)))
	for i in range(PAD_ORDER.size()):
		var style := StyleBoxFlat.new()
		style.set_border_width_all(2)
		style.set_corner_radius_all(23)
		pad_styles.append(style)
	combo_style.bg_color = Color("#29223eea")
	combo_style.border_color = Color("#b2a4d8")
	combo_style.set_border_width_all(2)
	combo_style.set_corner_radius_all(15)
	fever_style.set_border_width_all(2)
	fever_style.set_corner_radius_all(16)

func clear_effects() -> void:
	gifts.clear()
	notices = [{}, {}]
	hit_timers.fill(0.0)

func touch(pad: int, accepted: bool) -> void:
	hit_timers[pad] = 0.16 if accepted else 0.07

func show_judgment(result: Dictionary) -> void:
	var lane: int = result["lane"]
	if notices[lane].get("id", -1) <= result["id"]:
		notices[lane] = {"id": result["id"], "grade": result["grade"], "start": time, "until": time + 0.70}

func deliver(result: Dictionary, fever := false) -> void:
	var grade: String = result["grade"]
	if grade == "miss":
		show_judgment(result)
		return
	gifts.append({"id": result["id"], "lane": result["lane"], "grade": grade, "start": result["at"],
		"duration": Grades.FEEDBACK[grade]["flight"], "origin": departure,
		"landed_at": INF, "landing": Vector2.ZERO, "fever": fever})

func update_effects(delta: float) -> void:
	for pad in PAD_ORDER:
		hit_timers[pad] = maxf(0.0, hit_timers[pad] - delta)

func advance_gifts() -> Array[Dictionary]:
	var landings: Array[Dictionary] = []
	for i in range(gifts.size() - 1, -1, -1):
		var gift := gifts[i]
		var at: float = gift["start"] + gift["duration"]
		if time >= at and is_inf(gift["landed_at"]):
			gift["landed_at"] = time
			gift["landing"] = village.target_point(gift["id"], gift["grade"], size)
			landings.append(gift)
		if time >= gift["landed_at"] + Grades.FEEDBACK[gift["grade"]]["settle"]:
			gifts.remove_at(i)
	return landings

func _draw() -> void:
	draw_snow()
	if not gameplay or chart == null:
		return
	draw_deliveries()
	draw_track()
	draw_combo_hud()
	draw_control_hints()

func draw_snow() -> void:
	for point in snow:
		var depth := point.z
		var y := fposmod(point.y * size.y + ambient * (15.0 + depth*72.0), size.y)
		var x := fposmod(point.x * size.x + sin(ambient*0.52 + point.w) * (8.0+15.0*depth), size.x)
		var tint := Color(0.89, 0.93, 1.0, 0.13+depth*0.38)
		draw_circle(Vector2(x,y), 0.55 + 1.8*depth, tint, true, -1.0, true)
	for i in range(11):
		var age := fposmod(ambient * 0.62 + i * 0.138, 1.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var where := departure + Vector2(side*(18+i*5+27*age), -17+age*61)
		draw_circle(where, 2.2*(1.0-age)+0.4, Color(1.0,0.77,0.44,(1.0-age)*0.63), true, -1.0, true)
	if gameplay and song_progress != null:
		draw_sleigh_trail()

func draw_sleigh_trail() -> void:
	var tier := song_progress.sleigh_tier
	var fever := song_progress.fever_active(time)
	var color := GOLD if tier == 2 or fever else Color("#a8daf6")
	var extra := 8 if fever else 0
	for i in range(tier * 6 + extra):
		var age := fposmod(ambient * 1.19 + i * 0.17, 1.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var point := departure + Vector2(side * (18.0 + age * (64.0 + tier * 11.0)), age * (78.0 + tier * 19.0) - 8.0)
		draw_sparkle(point, (3.0 + tier * 1.4) * (1.0 - age), Color(color, (1.0 - age) * 0.82))

func draw_combo_hud() -> void:
	if song_progress == null:
		return
	var bonus := song_progress.combo_bonus_percent()
	var rank_rect := Rect2(19.0, 415.0, 169.0, 70.0)
	var tint := GOLD if bonus > 0 else IVORY
	draw_style_box(combo_style, rank_rect)
	centered(font, rank_rect.get_center() + Vector2(0, 9.0 if bonus == 0 else -1.0),
		"%d 콤보" % song_progress.combo, 27, tint)
	if bonus > 0:
		centered(font, rank_rect.get_center() + Vector2(0, 23.0), "점수 +%d%%" % bonus, 18, GOLD)
	draw_fever_gauge()

func draw_fever_gauge() -> void:
	var fever := song_progress.fever_active(time)
	var fraction := song_progress.gauge(time)
	var spent := song_progress.fever_trigger_note >= 0 and time >= song_progress.fever_end
	var frame := Rect2(size.x * 0.5 - 142.0, 417.0, 284.0, 76.0)
	var tint := GOLD if fever or fraction >= 0.80 else Color("#9de1ec")
	if spent:
		tint = Color("#c1b8d0")
	fever_style.bg_color = Color("#3c2b34f4") if fever else Color("#202a46f0")
	fever_style.border_color = tint if fever else tint.darkened(0.30)
	draw_style_box(fever_style, frame)
	var caption := "피버 ×2" if fever else "피버"
	var amount := "%d%%" % roundi(fraction * 100.0)
	if fever:
		var remaining_beats := ceili(fraction * song_progress.fever_play_time / chart.beat_seconds - 0.00001)
		amount = "%d박" % maxi(1, remaining_beats)
	elif spent:
		amount = "완료"
	var text_y := frame.position.y + 32.0
	draw_string(font, Vector2(frame.position.x + 16.0, text_y), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, tint)
	var amount_width := font.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(frame.end.x - 16.0 - amount_width, text_y), amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, IVORY)
	var bar := Rect2(frame.position.x + 16.0, frame.position.y + 47.0, frame.size.x - 32.0, 14.0)
	draw_rect(bar, Color("#121b30"))
	var fill := Rect2(bar.position, Vector2(bar.size.x * fraction, bar.size.y))
	if fill.size.x > 0.0:
		draw_rect(fill, tint.darkened(0.12))
		draw_line(fill.position + Vector2(0, 2.0), fill.position + Vector2(fill.size.x, 2.0),
			Color(tint.lightened(0.46), 0.72), 2.0, true)
	var count := Progress.FEVER_BEATS if fever else 5
	for segment in range(1, count):
		var x := bar.position.x + bar.size.x * segment / count
		draw_line(Vector2(x, bar.position.y), Vector2(x, bar.end.y), Color(0.08, 0.12, 0.21, 0.58), 2.0, true)

func draw_track() -> void:
	var distant := project_y(LOOK_AHEAD)
	var side_top := outer_at(distant)
	var side_bottom := outer_at(HIT)
	var middle := size.x * 0.5
	draw_colored_polygon(PackedVector2Array([Vector2(middle-side_top,distant), Vector2(middle+side_top,distant), Vector2(middle+side_bottom,HIT), Vector2(middle-side_bottom,HIT)]),
		Color(0.15, 0.12, 0.27, 0.61))

	for note in chart.entries:
		if note.finish < time - chart.beat_seconds * 0.28:
			continue
		if note.start > time + LOOK_AHEAD * chart.beat_seconds:
			break
		if note.lane < 0:
			draw_span(note)
		elif not judge.results.has(note.id):
			draw_span(note)

	var current_beat := time / chart.beat_seconds
	var first_tick := maxi(0, ceili(current_beat * 2.0))
	for tick in range(first_tick, floori((current_beat + LOOK_AHEAD) * 2.0) + 1):
		var relative := tick * 0.5 - current_beat
		var y := project_y(relative)
		var alpha := lerpf(0.12, 0.57, clampf((y-distant) / (HIT-distant), 0.0, 1.0))
		var span := outer_at(y)
		var tint := Color(0.82, 0.74, 0.95, alpha)
		if tick % 2 == 0:
			draw_line(Vector2(middle-span,y), Vector2(middle+span,y), tint, 1.7, true)
		elif y < HIT - 2.0:
			draw_dashes(y,middle-span,middle+span,tint)

	for column in [-1, 0, 1]:
		var color := Color(0.86, 0.74, 0.95, 0.52) if column != 0 else Color(1, 0.84, 0.64, 0.60)
		draw_line(Vector2(middle+side_top*column,distant), Vector2(middle+side_bottom*column,HIT), color, 2.0, true)

	for note in chart.entries:
		if note.finish < time - chart.beat_seconds * 0.28:
			continue
		if note.start > time + LOOK_AHEAD * chart.beat_seconds:
			break
		if note.lane < 0 or not judge.results.has(note.id):
			draw_caption(note)

	var beat_distance := absf(current_beat - roundf(current_beat))
	var pulse := clampf(1.0 - beat_distance*5.0,0.0,1.0)
	draw_line(Vector2(middle-side_bottom,HIT),Vector2(middle+side_bottom,HIT),Color(1.0,0.62,0.25,0.18+pulse*0.11),12.0,true)
	draw_line(Vector2(middle-side_bottom,HIT),Vector2(middle+side_bottom,HIT),GOLD.lerp(IVORY,pulse),4.0,true)
	for lane in range(2):
		if hit_timers[lane] > 0.0:
			var x := middle + (-side_bottom if lane == 0 else 0.0)
			draw_line(Vector2(x,HIT+5.0), Vector2(x+side_bottom,HIT+5.0),Color(1,0.82,0.58,hit_timers[lane]*2),5.0,true)

func draw_span(note: Chart.Entry) -> void:
	var bounds := span_bounds(note)
	var top := bounds.x
	var bottom := bounds.y
	if bottom-top < 0.7:
		return
	var hold := note.lane != -1 and judge.is_holding(note)
	var near := note.id == next_note_id
	var fill := Color("#695680") if note.lane == 0 else Color("#4c598b")
	if note.lane < 0:
		fill = Color("#405370")
	fill.a = 0.83 if near else 0.68
	var outline := Color(0.84,0.73,0.98,0.70) if note.lane >= 0 else Color(0.68,0.76,0.91,0.56)
	if hold:
		fill = Color("#77604f")
		outline = GOLD
	elif near:
		outline = Color("#e0c3f4")
	var left_edge := -1 if note.lane <= 0 else 0
	var right_edge := 1 if note.lane != 0 else 0
	var points := corners(top, bottom, left_edge, right_edge)
	draw_colored_polygon(points, fill)
	if hold:
		var fraction := clampf((time-note.start) / note.duration(), 0.0, 1.0)
		if fraction > 0.0:
			draw_colored_polygon(corners(lerpf(bottom,top,fraction), bottom, left_edge, right_edge),Color(0.98,0.66,0.34,0.67))
	draw_line(points[0],points[3],outline,2.1,true)
	draw_line(points[1],points[2],outline,2.1,true)
	if note.tick % 2 == 0 and bottom < TRACK_LIMIT - 0.6:
		draw_line(points[3],points[2],outline,1.7,true)
	if (note.tick + note.ticks) % 2 == 0 and note.finish <= time + LOOK_AHEAD*chart.beat_seconds:
		draw_line(points[0],points[1],outline,1.7,true)

func draw_caption(note: Chart.Entry) -> void:
	var bounds := span_bounds(note)
	if bounds.y-bounds.x < 14.0:
		return
	var y := (bounds.x+bounds.y) * 0.5
	if y >= HIT - 3.0:
		return
	var depth := clampf((y-HORIZON)/(HIT-HORIZON),0.0,1.0)
	var center := size.x*0.5
	if note.lane >= 0:
		center += outer_at(y) * (-0.5 if note.lane == 0 else 0.5)
	var text_size := int(lerpf(9.0, 28.0, depth))
	var glyph_size := int(text_size * 1.03)
	var x := center - text_size * (2.1 if note.lane < 0 else 1.45)
	var codepoint := note_symbol(note.ticks, note.lane < 0)
	draw_string(MUSIC_FONT, Vector2(x,y+glyph_size*0.32),String.chr(codepoint),HORIZONTAL_ALIGNMENT_LEFT,-1,glyph_size,IVORY)
	var label := "%d박자" % (note.ticks / 2)
	if note.lane < 0:
		label += " 쉼"
	if note.ticks in [3,6]:
		draw_circle(Vector2(x+text_size*0.83,y), maxf(1.0,text_size*0.06), IVORY, true, -1, true)
	x += text_size * 1.14
	if note.ticks % 2 == 1:
		if note.ticks > 1:
			draw_string(font, Vector2(x,y+text_size*0.36),str(note.ticks/2),HORIZONTAL_ALIGNMENT_LEFT,-1,text_size,IVORY)
			x += text_size * 0.68
		draw_fraction(x,y,text_size)
		x += text_size * 0.72
		label = "박자" if note.lane >= 0 else "박자 쉼"
	draw_string(font, Vector2(x,y+text_size*0.36),label,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size,IVORY)

func draw_fraction(x: float, y: float, size_px: int) -> void:
	var small := maxi(7, roundi(size_px*0.60))
	draw_string(font,Vector2(x,y-2.0),"1",HORIZONTAL_ALIGNMENT_LEFT,-1,small,IVORY)
	draw_line(Vector2(x-1.0,y+1.0),Vector2(x+size_px*0.50,y+1.0),IVORY,1.0,true)
	draw_string(font,Vector2(x,y+small*0.93),"2",HORIZONTAL_ALIGNMENT_LEFT,-1,small,IVORY)

func note_symbol(ticks: int, rest: bool) -> int:
	if rest:
		match ticks:
			1: return 0x1D13E
			2,3: return 0x1D13D
			4,6: return 0x1D13C
			_: return 0x1D13B
	match ticks:
		1: return 0x1D160
		2,3: return 0x1D15F
		4,6: return 0x1D15E
		_: return 0x1D15D

func pad_rect(pad: int) -> Rect2:
	var rest_width := size.x * REST_WIDTH_RATIO
	var rest_x := (size.x - rest_width) * 0.5
	var height := size.y - PAD_TOP - PAD_GAP
	if pad == REST_PAD:
		return Rect2(rest_x, PAD_TOP, rest_width, height)
	var side_width := rest_x - PAD_GAP * 2.0
	var left := PAD_GAP if pad == 0 else size.x - PAD_GAP - side_width
	return Rect2(left, PAD_TOP, side_width, height)

func pad_at(where: Vector2) -> int:
	if where.x < 0.0 or where.x >= size.x or where.y < TOUCH_TOP or where.y >= size.y:
		return -1
	if where.y < PAD_TOP:
		return 0 if where.x < size.x * 0.5 else 1
	for pad in PAD_ORDER:
		if pad_rect(pad).has_point(where):
			return pad
	return -1

func draw_control_hints() -> void:
	var resting := chart.rest_at(time)
	for pad in PAD_ORDER:
		var rect := pad_rect(pad)
		var is_rest: bool = pad == REST_PAD
		var holding := not is_rest and judge.active.has(pad)
		var upcoming: bool = resting if is_rest else not resting and next_note_id >= 0 and chart.entries[next_note_id].lane == pad
		var pressed := maxf(hit_timers[pad] / 0.16, 0.34 if pad_down[pad] > 0 else 0.0)
		var style := pad_styles[pad]
		var base: Color = PAD_COLORS[pad]
		var notice: Dictionary = {} if is_rest else notices[pad]
		var has_notice: bool = notice.get("until", 0.0) > time and not notice.is_empty()
		style.bg_color = base.lerp(Color(0.50,0.32,0.23,0.98), 0.65 if holding else pressed * 0.55)
		style.border_color = GOLD if holding else LILAC.lerp(GOLD, 0.65 if upcoming else pressed * 0.65)
		style.set_border_width_all(4 if upcoming or holding else 2)
		if has_notice and not holding:
			var accent: Color = Grades.FEEDBACK[notice["grade"]]["accent"]
			style.bg_color = base.darkened(0.19).lerp(accent, 0.13)
			style.border_color = accent.lerp(style.border_color, 0.25)
		draw_style_box(style, rect)
		if has_notice:
			centered(font, Vector2(rect.get_center().x, rect.position.y + 27.0), PAD_NAMES[pad], 19, LILAC)
			draw_judgment(rect, notice)
		else:
			centered(font, rect.get_center() + Vector2(0, 8.0),
				PAD_NAMES[pad], 30, IVORY if holding or upcoming else LILAC)
		if holding:
			var id: int = judge.active[pad]["id"]
			var note: Chart.Entry = chart.entries[id]
			var progress := clampf((time-note.start)/note.duration(),0.0,1.0)
			var from := Vector2(rect.position.x + 17.0, rect.end.y - 11.0)
			draw_line(from, from + Vector2((rect.size.x - 34.0) * progress, 0.0), GOLD, 4.0, true)

func draw_judgment(rect: Rect2, notice: Dictionary) -> void:
	var feedback: Dictionary = Grades.FEEDBACK[notice["grade"]]
	var rank: int = feedback["rank"]
	var tint: Color = feedback["accent"]
	var fade := clampf((notice["until"] - time) / 0.19, 0.0, 1.0)
	var pop := 1.0 - smoothstep(0.0, 0.19, time - float(notice["start"]))
	var font_size := 29 + maxi(rank, 0) + roundi(pop * (2.0 + maxi(rank, 0)))
	var baseline := Vector2(rect.get_center().x, rect.position.y + 69.0)
	tint.a = fade
	centered(font, baseline + Vector2(1.0, 2.0), feedback["label"], font_size, Color(0.08, 0.06, 0.16, 0.77 * fade))
	centered(font, baseline, feedback["label"], font_size, tint)
	if rank >= 3:
		for side in [-1.0, 1.0]:
			draw_sparkle(baseline + Vector2(side * 86.0, -13.0), 5.0 + rank * pop, tint)

func draw_deliveries() -> void:
	for gift in gifts:
		var age := time - float(gift["start"])
		if age < 0.0:
			continue
		var target: Vector2 = gift["landing"]
		if village.houses.has(gift["id"]):
			target = village.target_point(gift["id"], gift["grade"], size)
		var fraction := clampf(age/float(gift["duration"]),0.0,1.0)
		var feedback: Dictionary = Grades.FEEDBACK[gift["grade"]]
		if is_inf(gift["landed_at"]):
			draw_falling_gift(gift, target, fraction, feedback)
		else:
			draw_landing(gift, target, time - float(gift["landed_at"]), feedback)

func draw_falling_gift(gift: Dictionary, target: Vector2, fraction: float, feedback: Dictionary) -> void:
	var origin: Vector2 = gift["origin"]
	var rank: int = feedback["rank"]
	var accent: Color = feedback["accent"]
	var wrapping: Color = feedback["wrap"]
	var fever: bool = gift["fever"]
	if fever:
		accent = Color("#fff1a6")
		wrapping = Color("#dfa83f")
	var drift := (1.0 if gift["lane"] == 1 else -1.0) * lerpf(42.0, 10.0, rank / 4.0)
	if rank > 0 and fraction > 0.30:
		draw_arc(target, 7.0 + rank, 0.0, TAU, 18, Color(accent, 0.26 + rank * 0.04), 2.0, true)
	for i in range(rank, 0, -1):
		var past := maxf(0.0, fraction - i * 0.038)
		var spark := gift_position(origin, target, drift, past)
		if spark.y > HIT - 8.0:
			draw_circle(spark, 4.0 - i * 0.6, Color(accent, 0.53 - i * 0.08), true, -1, true)
	var pos := gift_position(origin, target, drift, fraction)
	var width := lerpf(18.0 + rank, 23.0 + rank * 2.2, fraction)
	if rank >= 2:
		width *= lerpf(1.0, 0.55, smoothstep(0.79, 1.0, fraction))
	if fever:
		width *= 1.44
	draw_gift(pos, width, sin(fraction * TAU) * (0.65 - rank * 0.10), wrapping, accent,
		0.96 if pos.y > HIT else 0.76)

func draw_landing(gift: Dictionary, target: Vector2, age: float, feedback: Dictionary) -> void:
	var rank: int = feedback["rank"]
	var fade := clampf(1.0 - age / float(feedback["settle"]), 0.0, 1.0)
	var accent: Color = feedback["accent"]
	var fever: bool = gift["fever"]
	if fever:
		draw_circle(target, 13.0 + age * 44.0, Color(1.0, 0.83, 0.32, fade * fade * 0.32), true, -1, true)
	if rank == 0:
		var bounce := sin(clampf(age / 0.14, 0.0, 1.0) * PI) * 6.0
		draw_gift(target + Vector2(0.0, -bounce), 20.0, 0.65, feedback["wrap"], accent, fade)
		accent = Color("#d6e1e9")
	elif rank == 1 and age < 0.19 and village.houses.has(gift["id"]):
		var chimney := village.target_point(gift["id"], "good", size)
		var hop := age / 0.19
		draw_gift(target.lerp(chimney, hop) - Vector2(0.0, sin(hop * PI) * 11.0),
			lerpf(20.0, 12.0, hop) * (1.44 if fever else 1.0), 0.45 * (1.0 - hop),
			Color("#dfa83f") if fever else feedback["wrap"], accent, fade)
	if rank >= 2:
		if rank == 4:
			draw_circle(target, 13.0 + age * 37.0, Color(accent, fade * fade * 0.24), true, -1, true)
		for ring in range(rank - 1):
			var ring_age := age - ring * 0.056
			if ring_age >= 0.0:
				draw_arc(target, 7.0 + ring_age * (35.0 + rank * 6.0), 0.0, TAU, 24,
					Color(accent, fade * (0.76 - ring * 0.16)), 1.6 + rank * 0.25, true)
	for i in range(3 + rank * 2):
		var angle := i * 2.399
		var distance := 5.0 + age * (38.0 + rank * 10.0)
		var bit := target + Vector2(cos(angle) * distance, sin(angle) * distance * 0.56 - age * 23.0)
		var tint := Color(accent, fade * 0.82)
		if rank >= 3 and i % 3 == 0:
			draw_sparkle(bit, (3.5 + rank) * fade, tint)
		else:
			draw_circle(bit, 1.3 + fade * 2.0, tint, true, -1, true)

func draw_sparkle(where: Vector2, radius: float, tint: Color) -> void:
	if radius < 0.9 or tint.a < 0.025:
		return
	var short := radius * 0.26
	draw_colored_polygon(PackedVector2Array([
		where + Vector2(0, -radius), where + Vector2(short, -short),
		where + Vector2(radius, 0), where + Vector2(short, short),
		where + Vector2(0, radius), where + Vector2(-short, short),
		where + Vector2(-radius, 0), where + Vector2(-short, -short),
	]), tint)

func gift_position(origin: Vector2, target: Vector2, drift: float, fraction: float) -> Vector2:
	return Vector2(lerpf(origin.x,target.x,fraction) + sin(fraction * PI) * drift,
		lerpf(origin.y,target.y,pow(fraction,1.34)))

func draw_gift(where: Vector2, width: float, angle: float, tint: Color, ribbon: Color, alpha: float) -> void:
	draw_set_transform(where,angle)
	var half := width*0.5
	tint.a = alpha
	ribbon.a = alpha
	draw_rect(Rect2(-half,-half,width,width),tint)
	draw_rect(Rect2(-half-2,-half-1,width+4,width*0.26),tint.lightened(0.16))
	draw_rect(Rect2(-width*.10,-half-1,width*.20,width+1),ribbon)
	draw_arc(Vector2(-width*.14,-half-2), width*.16,1.0,4.9,10,ribbon,1.5,true)
	draw_arc(Vector2(width*.14,-half-2), width*.16,4.3,8.2,10,ribbon,1.5,true)
	draw_set_transform(Vector2.ZERO)

func span_bounds(note: Chart.Entry) -> Vector2:
	var far := minf(LOOK_AHEAD,(note.finish-time)/chart.beat_seconds)
	var near := maxf(-0.2,(note.start-time)/chart.beat_seconds)
	return Vector2(project_y(far), minf(TRACK_LIMIT,project_y(near)))

func project_y(depth: float) -> float:
	return HORIZON + (HIT-HORIZON) / maxf(0.88,1.0+depth*0.18)

func outer_at(y: float) -> float:
	return HALF_WIDTH * (y - HORIZON) / (HIT - HORIZON)

func corners(top: float, bottom: float, left: int, right: int) -> PackedVector2Array:
	var center := size.x*0.5
	return PackedVector2Array([Vector2(center+left*outer_at(top),top),Vector2(center+right*outer_at(top),top),
		Vector2(center+right*outer_at(bottom),bottom),Vector2(center+left*outer_at(bottom),bottom)])

func draw_dashes(y: float, from: float, to: float, tint: Color) -> void:
	var x := from
	var gap := maxf(6.0,(to-from)/45.0)
	while x < to:
		draw_line(Vector2(x,y),Vector2(minf(x+gap,to),y),tint,1.3,true)
		x += gap * 1.75

func centered(face: Font, where: Vector2, value: String, size_px: int, tint: Color) -> void:
	var width := face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x
	draw_string(face,where-Vector2(width*0.5,0),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,tint)
