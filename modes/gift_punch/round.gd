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
# Rest boxes: quarter, half, dotted half and whole rests. Bigger rests are rarer.
const REST_ORDER := [1, 2, 1, 3, 2, 1, 4]
const REST_BONUS_MS := [2000, 4000, 8000, 16000]
const FIRST_REST_MS := 7000
const REST_GAP_MS := Vector2i(8000, 11000)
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
var rests_opened := 0
var bonus_ms := 0
var combo := 0
var best_combo := 0
var finished := false
var time_ms := 0
var duration_ms := BASE_DURATION_MS

var next_id := 0
var note_index := 0
var rest_index := 0
var next_rest_ms := FIRST_REST_MS
var last_slot := -1
var available_at := PackedInt64Array()
var rng := RandomNumberGenerator.new()
var rest_rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = SEED
	rest_rng.seed = SEED * 7 + 1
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
			gift.required_hits = REST_ORDER[rest_index % REST_ORDER.size()]
			rest_index += 1
			next_rest_ms = time_ms + rest_rng.randi_range(REST_GAP_MS.x, REST_GAP_MS.y)
		else:
			gift.required_hits = note_index + 1 if note_index < 4 else ORDER[(note_index - 4) % ORDER.size()]
			note_index += 1
		gift.spawned_ms = time_ms
		gift.natural_deadline_ms = time_ms + LIFETIMES[gift.required_hits - 1]
		gift.deadline_ms = mini(gift.natural_deadline_ms, duration_ms)
		next_id += 1
		last_slot = slot
		active.append(gift)

func rest_due() -> bool:
	if note_index < 4 or time_ms < next_rest_ms or duration_ms >= MAX_DURATION_MS:
		return false
	for gift in active:
		if gift.rest:
			return false
	return true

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

func simultaneous_limit() -> int:
	if note_index >= 8:
		return 3
	return 2 if note_index >= 4 else 1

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
