extends RefCounted

signal punched(gift: Gift, opened: bool)
signal expired(gift: Gift)
signal extended(gift: Gift, added_ms: int)

const BASE_DURATION_MS := 30_000
const DURATION_MS := BASE_DURATION_MS
# Rest boxes add time, but one round never runs past this ceiling.
const MAX_DURATION_MS := 90_000
const SLOT_COUNT := 6
const LIFETIMES := [3000, 3400, 3800, 4200]
const ORDER := [2, 1, 4, 3, 1, 2, 3, 4]
# Pressure rises so some boxes are always lost: more boxes at once and shorter lives as the round goes on.
# [from ms, boxes at once, lifetime scale]. The first two rows are the introduction (by note count, see below).
const PRESSURE := [[0, 3, 1.0], [12_000, 4, 0.95], [22_000, 4, 0.85], [34_000, 5, 0.8], [50_000, 5, 0.72]]
# Rest boxes: quarter, half, dotted half and whole rests, drawn at random. Bigger rests are rarer.
const REST_WEIGHTS := [48, 28, 16, 8]
const REST_BONUS_MS := [2000, 4000, 8000, 16000]
const FIRST_REST_MS := 5000
# Each new box has this chance to be a rest once the last rest is at least REST_MIN_GAP_MS old.
const REST_CHANCE := 0.08
const REST_MIN_GAP_MS := 5000
# After this long without a rest the next box is one, so a round never goes dry.
const REST_MAX_GAP_MS := 18_000
const SEED := 1203
const POINTS_PER_GIFT := 100

class Gift:
	var id: int
	var slot: int
	var required_hits: int
	var rest := false
	var hits := 0
	var spawned_ms: int
	var natural_deadline_ms: int
	var deadline_ms: int
	var last_hit_ms := -1000

	func bonus_ms() -> int:
		return REST_BONUS_MS[required_hits - 1] if rest else 0

var active: Array[Gift] = []
var gifts := 0
var opened_boxes := 0
var missed_boxes := 0
var rests_opened := 0
var bonus_ms := 0
var combo := 0
var best_combo := 0
var finished := false
var time_ms := 0
var duration_ms := BASE_DURATION_MS

var next_id := 0
var note_index := 0
var last_rest_ms := FIRST_REST_MS - REST_MIN_GAP_MS
var last_slot := -1
var available_at := PackedInt64Array()
var rng := RandomNumberGenerator.new()
var rest_rng := RandomNumberGenerator.new()

# A negative seed (the game) shuffles every round; tests and tools pass a fixed seed to replay one round.
func _init(seed := -1) -> void:
	if seed < 0:
		rng.randomize()
		rest_rng.randomize()
	else:
		rng.seed = seed
		rest_rng.seed = seed * 7 + 1
	available_at.resize(SLOT_COUNT)
	advance(0)

func advance(at_ms: int) -> void:
	if finished:
		return
	time_ms = maxi(time_ms, at_ms)
	for index in range(active.size() - 1, -1, -1):
		var gift := active[index]
		if time_ms > gift.deadline_ms:
			active.remove_at(index)
			available_at[gift.slot] = time_ms + 280
			if not gift.rest:
				missed_boxes += 1
			expired.emit(gift)
	if time_ms > duration_ms:
		finished = true
		return
	while time_ms < duration_ms and active.size() < simultaneous_limit():
		# Finish the fourth introductory box before a pair can appear.
		if next_id == 4 and not active.is_empty():
			return
		var slot := choose_slot()
		if slot < 0:
			return
		var gift := Gift.new()
		gift.id = next_id
		gift.slot = slot
		if rest_due():
			gift.rest = true
			gift.required_hits = rest_beats()
			last_rest_ms = time_ms
		else:
			gift.required_hits = note_index + 1 if note_index < 4 else ORDER[(note_index - 4) % ORDER.size()]
			note_index += 1
		gift.spawned_ms = time_ms
		gift.natural_deadline_ms = time_ms + roundi(LIFETIMES[gift.required_hits - 1] * lifetime_scale())
		gift.deadline_ms = mini(gift.natural_deadline_ms, duration_ms)
		next_id += 1
		last_slot = slot
		active.append(gift)

func rest_due() -> bool:
	if note_index < 4 or time_ms < FIRST_REST_MS or duration_ms >= MAX_DURATION_MS:
		return false
	for gift in active:
		if gift.rest:
			return false
	var since := time_ms - last_rest_ms
	if since >= REST_MAX_GAP_MS:
		return true
	return since >= REST_MIN_GAP_MS and rest_rng.randf() < REST_CHANCE

func rest_beats() -> int:
	var total := 0
	for weight in REST_WEIGHTS:
		total += weight
	var roll := rest_rng.randi_range(1, total)
	for index in range(REST_WEIGHTS.size()):
		roll -= REST_WEIGHTS[index]
		if roll <= 0:
			return index + 1
	return 1

func tap(gift: Gift, at_ms: int) -> bool:
	if gift == null or finished or not active.has(gift) or at_ms < gift.spawned_ms or at_ms > gift.deadline_ms:
		return false
	gift.hits += 1
	gift.last_hit_ms = at_ms
	combo += 1
	best_combo = maxi(best_combo, combo)
	var opened := gift.hits == gift.required_hits
	if opened:
		active.erase(gift)
		available_at[gift.slot] = at_ms + 180
		if gift.rest:
			rests_opened += 1
			extend(gift)
		else:
			gifts += gift.required_hits
			opened_boxes += 1
	punched.emit(gift, opened)
	return true

func extend(gift: Gift) -> void:
	var added := mini(gift.bonus_ms(), MAX_DURATION_MS - duration_ms)
	if added <= 0:
		return
	duration_ms += added
	bonus_ms += added
	# Boxes that were clipped by the old ending get their own lifetime back.
	for box in active:
		box.deadline_ms = mini(box.natural_deadline_ms, duration_ms)
	extended.emit(gift, added)

func miss(at_ms: int) -> bool:
	if finished or at_ms > duration_ms or combo == 0:
		return false
	combo = 0
	return true

func remaining_ms() -> int:
	return maxi(0, duration_ms - time_ms)

func pressure() -> Array:
	var row: Array = PRESSURE[0]
	for step in PRESSURE:
		if time_ms >= step[0]:
			row = step
	return row

func simultaneous_limit() -> int:
	if note_index >= 8:
		return pressure()[1]
	return 2 if note_index >= 4 else 1

func lifetime_scale() -> float:
	return pressure()[2] if note_index >= 4 else 1.0

func choose_slot() -> int:
	var candidates := PackedInt32Array()
	for slot in range(SLOT_COUNT):
		if time_ms < available_at[slot]:
			continue
		var occupied := false
		for gift in active:
			if gift.slot == slot:
				occupied = true
				break
		if not occupied:
			candidates.append(slot)
	if candidates.size() > 1 and candidates.has(last_slot):
		candidates.remove_at(candidates.find(last_slot))
	return -1 if candidates.is_empty() else candidates[rng.randi_range(0, candidates.size() - 1)]
