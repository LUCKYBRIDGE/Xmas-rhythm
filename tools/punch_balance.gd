extends SceneTree
# Measures how many gift bundles one 선물펀치 round yields for simulated players of different skill.
# The round rules come straight from modes/gift_punch/round.gd, so the numbers follow any rule change.
# Usage: Godot --headless --path . --script res://tools/punch_balance.gd
#        ROUNDS=200 Godot --headless --path . --script res://tools/punch_balance.gd

const Round = preload("res://modes/gift_punch/round.gd")
const MEDALS := [20, 45, 75]
const SONG_LIMITS := {"carol": 69, "jingle": 125}

# taps per second on one box, reaction after a box appears (ms), finger travel to another box (ms),
# share of taps that land on empty space, and whether the player goes for rests first.
const PLAYERS := [
	{"name": "처음 하는 사람", "rate": 3.5, "reaction": 650, "travel": 260, "slip": 0.12, "rests_first": false},
	{"name": "보통", "rate": 5.0, "reaction": 450, "travel": 180, "slip": 0.07, "rests_first": false},
	{"name": "익숙한 사람", "rate": 6.5, "reaction": 320, "travel": 120, "slip": 0.04, "rests_first": true},
	{"name": "아주 빠름", "rate": 8.5, "reaction": 220, "travel": 80, "slip": 0.02, "rests_first": true},
]

func _init() -> void:
	var rounds := int(OS.get_environment("ROUNDS")) if OS.get_environment("ROUNDS") != "" else 100
	print("선물펀치 밸런스 측정 · 플레이어별 %d판 · 1묶음 = 선물 1만 개" % rounds)
	print("| 플레이어 | 묶음 평균 (최소~최대) | 놓친 상자 | 판 길이 평균 (최소~최대) | 쉼표 연 수 | 메달 동·은·금·없음 | 캐럴(69) | 징글벨(125) |")
	print("| --- | --- | --- | --- | --- | --- | --- | --- |")
	for player in PLAYERS:
		var bundles := PackedInt32Array()
		var total_ms := 0
		var shortest := 1 << 30
		var longest := 0
		var rests := 0
		var opened := 0
		var missed := 0
		var medal_counts := [0, 0, 0, 0]
		for index in range(rounds):
			var result := play(player, 9000 + index)
			bundles.append(result.gifts)
			total_ms += result.duration_ms
			shortest = mini(shortest, result.duration_ms)
			longest = maxi(longest, result.duration_ms)
			rests += result.rests
			opened += result.opened
			missed += result.missed
			medal_counts[medal_index(result.gifts)] += 1
		var mean := 0.0
		for value in bundles:
			mean += value
		mean /= rounds
		var sorted := bundles.duplicate()
		sorted.sort()
		print("| %s | %.1f (%d~%d) | %d%% | %.1f초 (%d~%d) | %.1f | %d·%d·%d·%d | 펀치 %.1f판 | 펀치 %.1f판 |" % [
			player.name, mean, sorted[0], sorted[sorted.size() - 1], roundi(100.0 * missed / maxi(1, missed + opened)),
			total_ms / 1000.0 / rounds, shortest / 1000, longest / 1000, float(rests) / rounds, medal_counts[0], medal_counts[1], medal_counts[2], medal_counts[3],
			SONG_LIMITS.carol / maxf(mean, 0.1), SONG_LIMITS.jingle / maxf(mean, 0.1)])
	print("곡 열(펀치 판 수)은 곡을 만점으로 연주해 입장 재고를 모두 실었을 때 다시 채우는 데 드는 판 수다.")
	quit()

func medal_index(gifts: int) -> int:
	for index in range(MEDALS.size() - 1, -1, -1):
		if gifts >= MEDALS[index]:
			return index
	return 3

func play(player: Dictionary, seed: int) -> Dictionary:
	var round = Round.new(seed)
	var hands := RandomNumberGenerator.new()
	hands.seed = seed
	var t := 0
	var interval := 1000.0 / float(player.rate)
	var last_target = null
	while not round.finished:
		round.advance(t)
		if round.finished:
			break
		var target = pick(round, t, player)
		if target == null:
			t += 16
			continue
		if target != last_target:
			t += roundi(float(player.travel) * hands.randf_range(0.7, 1.3))
			last_target = target
			round.advance(t)
			if round.finished or not round.active.has(target):
				continue
		if hands.randf() < player.slip:
			round.miss(t)
		else:
			round.tap(target, t)
		t += maxi(40, roundi(interval * hands.randf_range(0.8, 1.25)))
	return {"gifts": round.gifts, "duration_ms": round.duration_ms, "rests": round.rests_opened,
		"opened": round.opened_boxes, "missed": round.missed_boxes}

# Tap the box that will vanish first among those the player has noticed; rests first for players who know the trick.
func pick(round, t: int, player: Dictionary):
	var best = null
	for gift in round.active:
		if t < gift.spawned_ms + int(player.reaction) and gift.hits == 0:
			continue
		if best == null:
			best = gift
			continue
		if player.rests_first and gift.rest != best.rest:
			if gift.rest:
				best = gift
			continue
		if gift.deadline_ms < best.deadline_ms:
			best = gift
	return best
