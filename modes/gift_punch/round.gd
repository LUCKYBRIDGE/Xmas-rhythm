extends RefCounted

signal punched(gift: Gift, opened: bool)
signal expired(gift: Gift)

const DURATION_MS := 30_000
const SLOT_COUNT := 6
const LIFETIMES := [3000, 3400, 3800, 4200]
const ORDER := [2, 1, 4, 3, 1, 2, 3, 4]
const SEED := 1203
const POINTS_PER_GIFT := 100

class Gift:
	var id: int
	var slot: int
	var required_hits: int
	var hits := 0
	var spawned_ms: int
	var deadline_ms: int
	var last_hit_ms := -1000

var active: Array[Gift] = []
var gifts := 0
var opened_boxes := 0
var combo := 0
var best_combo := 0
var finished := false
var time_ms := 0

var next_id := 0
var last_slot := -1
var available_at := PackedInt64Array()
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = SEED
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
	if time_ms > DURATION_MS:
		finished = true
		return
	while time_ms < DURATION_MS and active.size() < simultaneous_limit():
		# Finish the fourth introductory box before a pair can appear.
		if next_id == 4 and not active.is_empty():
			return
		var slot := choose_slot()
		if slot < 0:
			return
		var count: int = next_id + 1 if next_id < 4 else ORDER[(next_id - 4) % ORDER.size()]
		var gift := Gift.new()
		gift.id = next_id
		gift.slot = slot
		gift.required_hits = count
		gift.spawned_ms = time_ms
		gift.deadline_ms = mini(time_ms + LIFETIMES[count - 1], DURATION_MS)
		next_id += 1
		last_slot = slot
		active.append(gift)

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
		gifts += gift.required_hits
		opened_boxes += 1
	punched.emit(gift, opened)
	return true

func miss(at_ms: int) -> bool:
	if finished or at_ms > DURATION_MS or combo == 0:
		return false
	combo = 0
	return true

func simultaneous_limit() -> int:
	if next_id >= 8:
		return 3
	return 2 if next_id >= 4 else 1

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
